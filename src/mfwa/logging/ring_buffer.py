"""In-memory ring buffer for traffic logging.

Thread-safe, fixed-capacity circular buffer. When full, oldest entries
are silently dropped. Supports filtering, querying by time range,
and statistics aggregation.
"""

from __future__ import annotations

import contextlib
import threading
import time
from collections import deque
from collections.abc import Callable
from dataclasses import dataclass

from mfwa.logging.models import Detection, Severity, TrafficEntry


@dataclass
class BufferStats:
    """Snapshot of ring buffer statistics."""

    capacity: int
    size: int
    total_logged: int
    total_blocked: int
    total_detections: int
    entries_per_second: float
    oldest_timestamp: float
    newest_timestamp: float

    def to_dict(self) -> dict[str, object]:
        return {
            "capacity": self.capacity,
            "size": self.size,
            "total_logged": self.total_logged,
            "total_blocked": self.total_blocked,
            "total_detections": self.total_detections,
            "entries_per_second": round(self.entries_per_second, 2),
            "oldest_timestamp": self.oldest_timestamp,
            "newest_timestamp": self.newest_timestamp,
        }


class TrafficRingBuffer:
    """Thread-safe in-memory ring buffer for traffic entries.

    Fixed capacity — when full, oldest entries are evicted.
    All public methods are thread-safe.

    Args:
        capacity: Maximum number of entries to retain.
    """

    def __init__(self, capacity: int = 10_000) -> None:
        self._capacity = max(1, capacity)
        self._buffer: deque[TrafficEntry] = deque(maxlen=self._capacity)
        self._lock = threading.Lock()
        self._total_logged = 0
        self._total_blocked = 0
        self._total_detections = 0
        self._listeners: list[Callable[[TrafficEntry], None]] = []
        self._start_time = time.time()

    @property
    def capacity(self) -> int:
        return self._capacity

    def append(self, entry: TrafficEntry) -> None:
        """Add an entry to the buffer. Oldest evicted if full."""
        with self._lock:
            self._buffer.append(entry)
            self._total_logged += 1
            if entry.blocked:
                self._total_blocked += 1
            self._total_detections += len(entry.detections)

        # Notify listeners outside the lock
        for listener in self._listeners:
            with contextlib.suppress(Exception):
                listener(entry)

    def add_listener(self, callback: Callable[[TrafficEntry], None]) -> None:
        """Register a callback invoked on every new entry."""
        self._listeners.append(callback)

    def remove_listener(self, callback: Callable[[TrafficEntry], None]) -> None:
        """Remove a previously registered listener."""
        with contextlib.suppress(ValueError):
            self._listeners.remove(callback)

    def recent(self, count: int = 100) -> list[TrafficEntry]:
        """Return the N most recent entries (newest first)."""
        with self._lock:
            items = list(self._buffer)
        return list(reversed(items[-count:]))

    def query(
        self,
        *,
        since: float | None = None,
        until: float | None = None,
        service: str | None = None,
        min_severity: Severity | None = None,
        blocked_only: bool = False,
        detections_only: bool = False,
        limit: int = 500,
    ) -> list[TrafficEntry]:
        """Query entries with filters. Returns newest first."""
        with self._lock:
            items = list(self._buffer)

        results: list[TrafficEntry] = []
        severity_order = {
            Severity.LOW: 0,
            Severity.MEDIUM: 1,
            Severity.HIGH: 2,
            Severity.CRITICAL: 3,
        }
        min_sev_val = severity_order.get(min_severity, 0) if min_severity else 0

        for entry in reversed(items):
            if since and entry.timestamp < since:
                continue
            if until and entry.timestamp > until:
                continue
            if service and entry.service_name != service:
                continue
            if blocked_only and not entry.blocked:
                continue
            if detections_only and not entry.detections:
                continue
            if min_severity and entry.detections:
                max_sev = max(
                    severity_order.get(d.severity, 0) for d in entry.detections
                )
                if max_sev < min_sev_val:
                    continue
            elif min_severity and not entry.detections:
                continue

            results.append(entry)
            if len(results) >= limit:
                break

        return results

    def stats(self) -> BufferStats:
        """Return current buffer statistics."""
        with self._lock:
            size = len(self._buffer)
            oldest = self._buffer[0].timestamp if self._buffer else 0.0
            newest = self._buffer[-1].timestamp if self._buffer else 0.0

        elapsed = max(1.0, time.time() - self._start_time)
        return BufferStats(
            capacity=self._capacity,
            size=size,
            total_logged=self._total_logged,
            total_blocked=self._total_blocked,
            total_detections=self._total_detections,
            entries_per_second=self._total_logged / elapsed,
            oldest_timestamp=oldest,
            newest_timestamp=newest,
        )

    def clear(self) -> None:
        """Clear all entries (statistics are preserved)."""
        with self._lock:
            self._buffer.clear()

    def all_detections(self, limit: int = 200) -> list[tuple[TrafficEntry, Detection]]:
        """Return all entries with detections, newest first."""
        with self._lock:
            items = list(self._buffer)

        results: list[tuple[TrafficEntry, Detection]] = []
        for entry in reversed(items):
            for detection in entry.detections:
                results.append((entry, detection))
                if len(results) >= limit:
                    return results
        return results
