"""Unix domain socket JSON-RPC server.

The Python proxy daemon runs this server. The Swift app connects as a client.
Communication is bidirectional NDJSON over a Unix socket.

Supported RPC methods (server → exposed to Swift client):
- proxy.status        → proxy state, buffer stats, forwarder stats
- proxy.start         → start the MITM proxy
- proxy.stop          → stop the MITM proxy
- traffic.recent      → recent N traffic entries
- traffic.query       → filtered traffic query
- traffic.stats       → ring buffer statistics
- traffic.detections  → recent detections with entries
- logging.configure   → configure remote log forwarding
- logging.status      → remote forwarder status

Notifications (server → Swift, no response):
- traffic.entry       → new traffic entry (real-time streaming)
- detection.alert     → high/critical detection alert
"""

from __future__ import annotations

import asyncio
import contextlib
import logging
from collections.abc import Callable, Coroutine
from pathlib import Path
from typing import Any

from mfwa.ipc.protocol import ErrorCode, RPCRequest, RPCResponse, parse_message

logger = logging.getLogger(__name__)

# Type alias for RPC handler functions
Handler = Callable[[dict[str, Any] | list[Any] | None], Coroutine[Any, Any, Any]]


class IPCServer:
    """Async Unix domain socket JSON-RPC server.

    Handles multiple concurrent client connections.
    Methods are registered via the `register` decorator.
    """

    def __init__(self, socket_path: str | Path) -> None:
        self._socket_path = Path(socket_path)
        self._handlers: dict[str, Handler] = {}
        self._server: asyncio.Server | None = None
        self._clients: set[asyncio.StreamWriter] = set()

    @property
    def client_count(self) -> int:
        return len(self._clients)

    @property
    def is_running(self) -> bool:
        return self._server is not None and self._server.is_serving()

    def register(self, method: str, handler: Handler) -> None:
        """Register an RPC method handler."""
        self._handlers[method] = handler

    async def start(self) -> None:
        """Start listening on the Unix socket."""
        # Clean up stale socket file
        if self._socket_path.exists():
            self._socket_path.unlink()

        self._socket_path.parent.mkdir(parents=True, exist_ok=True)

        self._server = await asyncio.start_unix_server(
            self._handle_client,
            path=str(self._socket_path),
        )
        # Set socket permissions (owner only)
        self._socket_path.chmod(0o600)
        logger.info("IPC server listening on %s", self._socket_path)

    async def stop(self) -> None:
        """Stop the server and disconnect all clients."""
        if self._server:
            self._server.close()
            await self._server.wait_closed()
            self._server = None

        # Close all client connections
        for writer in list(self._clients):
            writer.close()
            with contextlib.suppress(Exception):
                await writer.wait_closed()
        self._clients.clear()

        # Clean up socket file
        if self._socket_path.exists():
            self._socket_path.unlink()

        logger.info("IPC server stopped")

    async def notify_all(self, method: str, params: Any = None) -> None:
        """Send a notification to all connected clients."""
        notification = RPCRequest(method=method, params=params)
        line = notification.to_json() + "\n"
        data = line.encode("utf-8")

        dead_clients: list[asyncio.StreamWriter] = []
        for writer in self._clients:
            try:
                writer.write(data)
                await writer.drain()
            except (ConnectionError, OSError):
                dead_clients.append(writer)

        for writer in dead_clients:
            self._clients.discard(writer)

    async def _handle_client(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ) -> None:
        """Handle a single client connection."""
        self._clients.add(writer)
        logger.info("Client connected (%d total)", len(self._clients))

        try:
            while True:
                line_bytes = await reader.readline()
                if not line_bytes:
                    break  # Client disconnected

                line = line_bytes.decode("utf-8").strip()
                if not line:
                    continue

                response = await self._dispatch(line)
                if response:
                    writer.write((response.to_json() + "\n").encode("utf-8"))
                    await writer.drain()
        except (ConnectionError, OSError):
            pass
        finally:
            self._clients.discard(writer)
            writer.close()
            with contextlib.suppress(Exception):
                await writer.wait_closed()
            logger.info("Client disconnected (%d remaining)", len(self._clients))

    async def _dispatch(self, line: str) -> RPCResponse | None:
        """Parse and dispatch a single JSON-RPC message."""
        try:
            msg = parse_message(line)
        except Exception as exc:
            return RPCResponse.fail(
                None, ErrorCode.PARSE_ERROR, str(exc)
            )

        if not isinstance(msg, RPCRequest):
            return None  # It's a response — ignore (server doesn't send requests)

        handler = self._handlers.get(msg.method)
        if not handler:
            if msg.id is None:
                return None  # Notification — no response needed
            return RPCResponse.fail(
                msg.id, ErrorCode.METHOD_NOT_FOUND,
                f"Unknown method: {msg.method}"
            )

        try:
            result = await handler(msg.params)
            if msg.id is None:
                return None  # Notification — no response
            return RPCResponse.success(msg.id, result)
        except Exception as exc:
            logger.exception("RPC handler error for %s", msg.method)
            if msg.id is None:
                return None
            return RPCResponse.fail(
                msg.id, ErrorCode.INTERNAL_ERROR, str(exc)
            )
