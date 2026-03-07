"""mfwa MITM proxy daemon.

Orchestrates mitmproxy, pattern matching, traffic logging, remote forwarding,
and the IPC server. Runs as a background process managed by the Swift app.

Usage:
    mfwa-proxy                      # Start with defaults
    mfwa-proxy --port 8080          # Custom proxy port
    mfwa-proxy --socket /tmp/mfwa   # Custom IPC socket path
    mfwa-proxy --remote-url URL     # Enable remote log forwarding
"""

from __future__ import annotations

import asyncio
import logging
import signal
import sys
from pathlib import Path
from typing import Any

import click

from mfwa.ipc.server import IPCServer
from mfwa.logging.models import Severity, TrafficEntry
from mfwa.logging.remote import RemoteConfig, RemoteForwarder
from mfwa.logging.ring_buffer import TrafficRingBuffer
from mfwa.proxy.pattern_matcher import PatternMatcher
from mfwa.proxy.service_tagger import ServiceTaggerDB

logger = logging.getLogger(__name__)

# Default paths
DEFAULT_SOCKET = "/tmp/mfwa-proxy.sock"
DEFAULT_SERVICES_DIR = Path(__file__).parent.parent.parent.parent / "services"
DEFAULT_PROXY_PORT = 8080
DEFAULT_BUFFER_CAPACITY = 10_000


class ProxyDaemon:
    """Main proxy daemon coordinating all subsystems.

    Components:
    - TrafficRingBuffer: in-memory traffic log
    - RemoteForwarder: optional remote log shipping
    - PatternMatcher: WAF-like detection engine
    - ServiceTaggerDB: hostname → service attribution
    - IPCServer: Unix socket JSON-RPC for Swift app communication
    - mitmproxy: transparent MITM proxy (started via mitmdump subprocess)
    """

    def __init__(
        self,
        socket_path: str = DEFAULT_SOCKET,
        proxy_port: int = DEFAULT_PROXY_PORT,
        services_dir: Path = DEFAULT_SERVICES_DIR,
        buffer_capacity: int = DEFAULT_BUFFER_CAPACITY,
    ) -> None:
        self._proxy_port = proxy_port
        self._services_dir = services_dir

        # Core components
        self._buffer = TrafficRingBuffer(capacity=buffer_capacity)
        self._matcher = PatternMatcher()
        self._service_db = ServiceTaggerDB()
        self._ipc = IPCServer(socket_path)
        self._forwarder: RemoteForwarder | None = None
        self._proxy_process: asyncio.subprocess.Process | None = None
        self._running = False

        # Wire up real-time notifications
        self._buffer.add_listener(self._on_new_entry)

        # Register IPC handlers
        self._register_handlers()

    @property
    def is_running(self) -> bool:
        return self._running

    async def start(self) -> None:
        """Start all daemon components."""
        logger.info("Starting mfwa proxy daemon...")

        # Load service database
        count = self._service_db.load_from_directory(self._services_dir)
        logger.info("Loaded %d services from %s", count, self._services_dir)
        logger.info("Pattern matcher loaded %d rules", self._matcher.rule_count)

        # Start IPC server
        await self._ipc.start()

        self._running = True
        logger.info("Daemon ready. Proxy not started (use proxy.start RPC).")

    async def stop(self) -> None:
        """Stop all daemon components."""
        logger.info("Stopping daemon...")
        self._running = False

        await self._stop_proxy()

        if self._forwarder:
            self._forwarder.stop()

        await self._ipc.stop()
        logger.info("Daemon stopped.")

    async def run_forever(self) -> None:
        """Start and run until interrupted."""
        await self.start()
        try:
            stop_event = asyncio.Event()

            def _signal_handler() -> None:
                stop_event.set()

            loop = asyncio.get_running_loop()
            for sig in (signal.SIGINT, signal.SIGTERM):
                loop.add_signal_handler(sig, _signal_handler)

            await stop_event.wait()
        finally:
            await self.stop()

    # MARK: - Proxy Management

    async def _start_proxy(self) -> dict[str, object]:
        """Start the mitmproxy subprocess."""
        if self._proxy_process and self._proxy_process.returncode is None:
            return {"status": "already_running", "port": self._proxy_port}

        # Write addon script to a temp location that imports our pipeline
        addon_script = self._generate_addon_script()
        addon_path = Path("/tmp/mfwa_addon.py")
        addon_path.write_text(addon_script)

        cmd = [
            sys.executable, "-m", "mitmproxy.tools.main",
            "mitmdump",
            "--mode", "regular",
            "--listen-port", str(self._proxy_port),
            "--set", "flow_detail=0",
            "--scripts", str(addon_path),
            "--quiet",
        ]

        self._proxy_process = await asyncio.create_subprocess_exec(
            *cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
        )

        logger.info("Proxy started on port %d (PID %d)", self._proxy_port, self._proxy_process.pid)
        return {"status": "started", "port": self._proxy_port, "pid": self._proxy_process.pid}

    async def _stop_proxy(self) -> dict[str, object]:
        """Stop the mitmproxy subprocess."""
        if not self._proxy_process or self._proxy_process.returncode is not None:
            return {"status": "not_running"}

        self._proxy_process.terminate()
        try:
            await asyncio.wait_for(self._proxy_process.wait(), timeout=5.0)
        except TimeoutError:
            self._proxy_process.kill()
            await self._proxy_process.wait()

        logger.info("Proxy stopped")
        return {"status": "stopped"}

    def _generate_addon_script(self) -> str:
        """Generate the mitmproxy addon script that bridges to our pipeline."""
        return '''"""Auto-generated mfwa mitmproxy addon."""
import sys
import os
import time
import json
import socket

# Connect to daemon IPC to forward traffic entries
SOCKET_PATH = os.environ.get("MFWA_SOCKET", "/tmp/mfwa-proxy.sock")

def _send_entry(entry_dict):
    """Send a traffic entry to the daemon via IPC notification."""
    try:
        msg = json.dumps({
            "jsonrpc": "2.0",
            "method": "traffic._internal_log",
            "params": entry_dict,
        }) + "\\n"
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(SOCKET_PATH)
        sock.sendall(msg.encode("utf-8"))
        sock.close()
    except Exception:
        pass

class MFWAAddon:
    def response(self, flow):
        entry = {
            "timestamp": time.time(),
            "dst_host": flow.request.pretty_host,
            "dst_port": flow.request.port,
            "method": flow.request.method,
            "url": flow.request.pretty_url,
            "status_code": flow.response.status_code if flow.response else 0,
            "content_type": flow.response.headers.get("content-type", "") if flow.response else "",
            "request_size": len(flow.request.raw_content or b""),
            "response_size": len(flow.response.raw_content or b"") if flow.response else 0,
        }
        _send_entry(entry)

addons = [MFWAAddon()]
'''

    # MARK: - Entry Listener

    def _on_new_entry(self, entry: TrafficEntry) -> None:
        """Called for every new entry in the ring buffer."""
        # Forward high-severity detections as alerts to Swift
        for detection in entry.detections:
            if detection.severity in (Severity.HIGH, Severity.CRITICAL):
                try:
                    loop = asyncio.get_running_loop()
                    loop.create_task(self._ipc.notify_all(
                        "detection.alert",
                        {
                            "entry": entry.to_dict(),
                            "detection": detection.to_dict(),
                        },
                    ))
                except RuntimeError:
                    pass  # No event loop — daemon shutting down

        # Stream all entries to connected Swift clients
        try:
            loop = asyncio.get_running_loop()
            loop.create_task(self._ipc.notify_all(
                "traffic.entry",
                entry.to_dict(),
            ))
        except RuntimeError:
            pass

    # MARK: - IPC Handlers

    def _register_handlers(self) -> None:
        """Register all JSON-RPC method handlers."""
        self._ipc.register("proxy.status", self._handle_status)
        self._ipc.register("proxy.start", self._handle_start_proxy)
        self._ipc.register("proxy.stop", self._handle_stop_proxy)
        self._ipc.register("traffic.recent", self._handle_recent)
        self._ipc.register("traffic.query", self._handle_query)
        self._ipc.register("traffic.stats", self._handle_stats)
        self._ipc.register("traffic.detections", self._handle_detections)
        self._ipc.register("logging.configure", self._handle_configure_logging)
        self._ipc.register("logging.status", self._handle_logging_status)
        self._ipc.register("traffic._internal_log", self._handle_internal_log)

    async def _handle_status(self, params: Any) -> dict[str, object]:
        proxy_running = (
            self._proxy_process is not None
            and self._proxy_process.returncode is None
        )
        return {
            "daemon_running": self._running,
            "proxy_running": proxy_running,
            "proxy_port": self._proxy_port,
            "ipc_clients": self._ipc.client_count,
            "buffer": self._buffer.stats().to_dict(),
            "pattern_rules": self._matcher.rule_count,
            "services_loaded": self._service_db.service_count,
            "forwarder": self._forwarder.stats() if self._forwarder else None,
        }

    async def _handle_start_proxy(self, params: Any) -> dict[str, object]:
        return await self._start_proxy()

    async def _handle_stop_proxy(self, params: Any) -> dict[str, object]:
        return await self._stop_proxy()

    async def _handle_recent(self, params: Any) -> list[dict[str, object]]:
        count = 100
        if isinstance(params, dict):
            count = params.get("count", 100)
        entries = self._buffer.recent(count)
        return [e.to_dict() for e in entries]

    async def _handle_query(self, params: Any) -> list[dict[str, object]]:
        kwargs: dict[str, Any] = {}
        if isinstance(params, dict):
            if "since" in params:
                kwargs["since"] = params["since"]
            if "until" in params:
                kwargs["until"] = params["until"]
            if "service" in params:
                kwargs["service"] = params["service"]
            if "min_severity" in params:
                kwargs["min_severity"] = Severity(params["min_severity"])
            if "blocked_only" in params:
                kwargs["blocked_only"] = params["blocked_only"]
            if "detections_only" in params:
                kwargs["detections_only"] = params["detections_only"]
            if "limit" in params:
                kwargs["limit"] = params["limit"]

        entries = self._buffer.query(**kwargs)
        return [e.to_dict() for e in entries]

    async def _handle_stats(self, params: Any) -> dict[str, object]:
        return self._buffer.stats().to_dict()

    async def _handle_detections(self, params: Any) -> list[dict[str, object]]:
        limit = 200
        if isinstance(params, dict):
            limit = params.get("limit", 200)
        pairs = self._buffer.all_detections(limit=limit)
        return [
            {"entry": e.to_dict(), "detection": d.to_dict()}
            for e, d in pairs
        ]

    async def _handle_configure_logging(self, params: Any) -> dict[str, object]:
        """Configure remote log forwarding."""
        if not isinstance(params, dict):
            return {"error": "params must be a dict with 'endpoint'"}

        endpoint = params.get("endpoint", "")
        if not endpoint:
            # Disable forwarding
            if self._forwarder:
                self._forwarder.stop()
                self._buffer.remove_listener(self._forwarder.enqueue)
                self._forwarder = None
            return {"status": "disabled"}

        config = RemoteConfig(
            endpoint=endpoint,
            auth_token=params.get("auth_token", ""),
            batch_size=params.get("batch_size", 50),
            flush_interval=params.get("flush_interval", 5.0),
            min_severity=Severity(params["min_severity"]) if "min_severity" in params else None,
            verify_tls=params.get("verify_tls", True),
        )

        # Stop existing forwarder if any
        if self._forwarder:
            self._forwarder.stop()
            self._buffer.remove_listener(self._forwarder.enqueue)

        self._forwarder = RemoteForwarder(config)
        self._buffer.add_listener(self._forwarder.enqueue)
        self._forwarder.start()

        return {"status": "enabled", "endpoint": endpoint}

    async def _handle_logging_status(self, params: Any) -> dict[str, object] | None:
        if self._forwarder:
            return self._forwarder.stats()
        return {"running": False, "endpoint": None}

    async def _handle_internal_log(self, params: Any) -> None:
        """Handle internally forwarded traffic entries from mitmproxy addon."""
        if not isinstance(params, dict):
            return

        # Run pattern matching on the entry
        from mfwa.proxy.pattern_matcher import MatchContext

        ctx = MatchContext(
            url=params.get("url", ""),
            dst_host=params.get("dst_host", ""),
            dst_port=params.get("dst_port", 0),
        )
        detections = self._matcher.match(ctx)

        # Attribute to service
        service = self._service_db.lookup(params.get("dst_host", ""))

        entry = TrafficEntry(
            timestamp=params.get("timestamp", 0.0),
            dst_host=params.get("dst_host", ""),
            dst_port=params.get("dst_port", 0),
            method=params.get("method", ""),
            url=params.get("url", ""),
            status_code=params.get("status_code", 0),
            content_type=params.get("content_type", ""),
            request_size=params.get("request_size", 0),
            response_size=params.get("response_size", 0),
            service_name=service.name if service else "",
            detections=tuple(detections),
            inspected=True,
        )

        self._buffer.append(entry)


@click.command()
@click.option("--port", default=DEFAULT_PROXY_PORT, help="Proxy listen port")
@click.option("--socket", "socket_path", default=DEFAULT_SOCKET, help="IPC socket path")
@click.option("--services-dir", default=str(DEFAULT_SERVICES_DIR), help="Services YAML directory")
@click.option("--buffer-size", default=DEFAULT_BUFFER_CAPACITY, help="Ring buffer capacity")
@click.option("--remote-url", default="", help="Remote log endpoint URL")
@click.option("--remote-token", default="", help="Remote log auth token")
@click.option("--verbose", "-v", is_flag=True, help="Verbose logging")
def main(
    port: int,
    socket_path: str,
    services_dir: str,
    buffer_size: int,
    remote_url: str,
    remote_token: str,
    verbose: bool,
) -> None:
    """Start the mfwa MITM proxy daemon."""
    logging.basicConfig(
        level=logging.DEBUG if verbose else logging.INFO,
        format="%(asctime)s [%(name)s] %(levelname)s: %(message)s",
    )

    daemon = ProxyDaemon(
        socket_path=socket_path,
        proxy_port=port,
        services_dir=Path(services_dir),
        buffer_capacity=buffer_size,
    )

    # Configure remote forwarding if requested
    if remote_url:
        config = RemoteConfig(
            endpoint=remote_url,
            auth_token=remote_token,
        )
        daemon._forwarder = RemoteForwarder(config)
        daemon._buffer.add_listener(daemon._forwarder.enqueue)
        daemon._forwarder.start()

    asyncio.run(daemon.run_forever())


if __name__ == "__main__":
    main()
