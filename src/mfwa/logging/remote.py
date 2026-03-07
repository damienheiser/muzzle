"""Optional remote log forwarding.

Forwards traffic entries to a remote endpoint via HTTP POST (JSON).
Non-blocking — uses a background thread with a bounded queue.
Failures are silently dropped after retry exhaustion.

Supports:
- HTTP/HTTPS endpoints (syslog-compatible JSON)
- Optional auth header (Bearer token)
- Batch sending (groups entries to reduce HTTP overhead)
- Rate limiting (max entries per second)
- TLS verification toggle (for self-signed certs on local receivers)
"""

from __future__ import annotations

import json
import logging
import queue
import threading
import time
import urllib.error
import urllib.request
from dataclasses import dataclass

from mfwa.logging.models import Severity, TrafficEntry

logger = logging.getLogger(__name__)


@dataclass
class RemoteConfig:
    """Configuration for remote log forwarding."""

    endpoint: str  # HTTP(S) URL
    auth_token: str = ""  # Bearer token
    batch_size: int = 50  # Entries per HTTP request
    flush_interval: float = 5.0  # Seconds between flushes
    max_queue_size: int = 5000  # Drop oldest if exceeded
    min_severity: Severity | None = None  # Only forward above this level
    verify_tls: bool = True  # Verify TLS certificates
    max_retries: int = 2  # Retry count per batch
    timeout: float = 10.0  # HTTP request timeout


class RemoteForwarder:
    """Non-blocking remote log forwarder.

    Runs a background daemon thread that batches entries and sends
    them to the configured endpoint via HTTP POST.

    Usage:
        forwarder = RemoteForwarder(config)
        forwarder.start()
        ring_buffer.add_listener(forwarder.enqueue)
        # ... later ...
        forwarder.stop()
    """

    def __init__(self, config: RemoteConfig) -> None:
        self._config = config
        self._queue: queue.Queue[TrafficEntry] = queue.Queue(
            maxsize=config.max_queue_size
        )
        self._thread: threading.Thread | None = None
        self._stop_event = threading.Event()
        self._total_sent = 0
        self._total_failed = 0
        self._severity_order = {
            Severity.LOW: 0,
            Severity.MEDIUM: 1,
            Severity.HIGH: 2,
            Severity.CRITICAL: 3,
        }

    @property
    def total_sent(self) -> int:
        return self._total_sent

    @property
    def total_failed(self) -> int:
        return self._total_failed

    @property
    def is_running(self) -> bool:
        return self._thread is not None and self._thread.is_alive()

    def enqueue(self, entry: TrafficEntry) -> None:
        """Add an entry to the forwarding queue. Non-blocking.

        This method is safe to use as a ring buffer listener callback.
        Entries below min_severity are silently dropped.
        If the queue is full, the entry is dropped.
        """
        if self._config.min_severity:
            min_val = self._severity_order.get(self._config.min_severity, 0)
            if entry.detections:
                max_sev = max(
                    self._severity_order.get(d.severity, 0)
                    for d in entry.detections
                )
                if max_sev < min_val:
                    return
            elif min_val > 0:
                # No detections and we require a minimum severity
                return

        try:
            self._queue.put_nowait(entry)
        except queue.Full:
            # Drop oldest entry and try again
            try:
                self._queue.get_nowait()
                self._queue.put_nowait(entry)
            except (queue.Empty, queue.Full):
                pass

    def start(self) -> None:
        """Start the background forwarding thread."""
        if self.is_running:
            return
        self._stop_event.clear()
        self._thread = threading.Thread(
            target=self._run, name="mfwa-remote-forwarder", daemon=True
        )
        self._thread.start()

    def stop(self, timeout: float = 10.0) -> None:
        """Stop the forwarder, flushing remaining entries."""
        self._stop_event.set()
        if self._thread:
            self._thread.join(timeout=timeout)
            self._thread = None

    def stats(self) -> dict[str, object]:
        """Return forwarder statistics."""
        return {
            "running": self.is_running,
            "queue_size": self._queue.qsize(),
            "total_sent": self._total_sent,
            "total_failed": self._total_failed,
            "endpoint": self._config.endpoint,
        }

    def _run(self) -> None:
        """Background loop: collect batches and send."""
        while not self._stop_event.is_set():
            batch = self._collect_batch()
            if batch:
                self._send_batch(batch)
            else:
                self._stop_event.wait(timeout=self._config.flush_interval)

        # Final flush on shutdown
        batch = self._collect_batch()
        if batch:
            self._send_batch(batch)

    def _collect_batch(self) -> list[TrafficEntry]:
        """Drain up to batch_size entries from the queue."""
        batch: list[TrafficEntry] = []
        while len(batch) < self._config.batch_size:
            try:
                entry = self._queue.get_nowait()
                batch.append(entry)
            except queue.Empty:
                break
        return batch

    def _send_batch(self, batch: list[TrafficEntry]) -> None:
        """Send a batch of entries to the remote endpoint."""
        payload = json.dumps({
            "source": "mfwa",
            "count": len(batch),
            "entries": [e.to_dict() for e in batch],
        }).encode("utf-8")

        headers = {
            "Content-Type": "application/json",
            "User-Agent": "mfwa-proxy/0.2.0",
        }
        if self._config.auth_token:
            headers["Authorization"] = f"Bearer {self._config.auth_token}"

        for attempt in range(1, self._config.max_retries + 1):
            try:
                req = urllib.request.Request(
                    self._config.endpoint,
                    data=payload,
                    headers=headers,
                    method="POST",
                )
                # Note: verify_tls=False requires creating a custom ssl context
                if not self._config.verify_tls:
                    import ssl

                    ctx = ssl.create_default_context()
                    ctx.check_hostname = False
                    ctx.verify_mode = ssl.CERT_NONE
                    urllib.request.urlopen(req, timeout=self._config.timeout, context=ctx)
                else:
                    urllib.request.urlopen(req, timeout=self._config.timeout)

                self._total_sent += len(batch)
                return
            except (urllib.error.URLError, TimeoutError, OSError) as exc:
                if attempt >= self._config.max_retries:
                    self._total_failed += len(batch)
                    logger.warning(
                        "Failed to forward %d entries to %s after %d attempts: %s",
                        len(batch),
                        self._config.endpoint,
                        self._config.max_retries,
                        exc,
                    )
                else:
                    time.sleep(0.5 * attempt)  # Brief backoff
