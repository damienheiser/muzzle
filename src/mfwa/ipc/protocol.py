"""JSON-RPC 2.0 protocol types and framing.

Wire format: newline-delimited JSON (NDJSON) over Unix domain socket.
Each message is a single JSON object terminated by \n.

The Swift app connects as a client, the Python daemon is the server.
Both sides can send notifications (no response expected).
"""

from __future__ import annotations

import json
import uuid
from dataclasses import dataclass
from enum import Enum
from typing import Any


class RPCError(Exception):
    """JSON-RPC error."""

    def __init__(self, code: int, message: str, data: Any = None) -> None:
        super().__init__(message)
        self.code = code
        self.data = data


class ErrorCode(int, Enum):
    """Standard JSON-RPC error codes."""

    PARSE_ERROR = -32700
    INVALID_REQUEST = -32600
    METHOD_NOT_FOUND = -32601
    INVALID_PARAMS = -32602
    INTERNAL_ERROR = -32603


@dataclass
class RPCRequest:
    """A JSON-RPC 2.0 request."""

    method: str
    params: dict[str, Any] | list[Any] | None = None
    id: str | None = None  # None = notification (no response expected)

    def to_json(self) -> str:
        msg: dict[str, Any] = {
            "jsonrpc": "2.0",
            "method": self.method,
        }
        if self.params is not None:
            msg["params"] = self.params
        if self.id is not None:
            msg["id"] = self.id
        return json.dumps(msg, separators=(",", ":"))

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> RPCRequest:
        return cls(
            method=data.get("method", ""),
            params=data.get("params"),
            id=data.get("id"),
        )

    @staticmethod
    def new_id() -> str:
        return uuid.uuid4().hex[:8]


@dataclass
class RPCResponse:
    """A JSON-RPC 2.0 response."""

    id: str | None
    result: Any = None
    error: dict[str, Any] | None = None

    def to_json(self) -> str:
        msg: dict[str, Any] = {
            "jsonrpc": "2.0",
            "id": self.id,
        }
        if self.error is not None:
            msg["error"] = self.error
        else:
            msg["result"] = self.result
        return json.dumps(msg, separators=(",", ":"))

    @classmethod
    def success(cls, id: str | None, result: Any) -> RPCResponse:
        return cls(id=id, result=result)

    @classmethod
    def fail(cls, id: str | None, code: int, message: str, data: Any = None) -> RPCResponse:
        error: dict[str, Any] = {"code": code, "message": message}
        if data is not None:
            error["data"] = data
        return cls(id=id, error=error)


def parse_message(line: str) -> RPCRequest | RPCResponse:
    """Parse a JSON-RPC message from a line of NDJSON."""
    try:
        data = json.loads(line)
    except json.JSONDecodeError as exc:
        raise RPCError(ErrorCode.PARSE_ERROR, f"Invalid JSON: {exc}") from exc

    if not isinstance(data, dict):
        raise RPCError(ErrorCode.INVALID_REQUEST, "Message must be a JSON object")

    if "method" in data:
        return RPCRequest.from_dict(data)
    elif "result" in data or "error" in data:
        return RPCResponse(
            id=data.get("id"),
            result=data.get("result"),
            error=data.get("error"),
        )
    else:
        raise RPCError(ErrorCode.INVALID_REQUEST, "Not a valid JSON-RPC message")
