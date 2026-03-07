"""Data models for traffic logging."""

from __future__ import annotations

import time
import uuid
from dataclasses import dataclass, field
from enum import StrEnum
from typing import Any


class Severity(StrEnum):
    """Detection severity levels."""

    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


class TrafficDirection(StrEnum):
    """Traffic direction."""

    INBOUND = "inbound"
    OUTBOUND = "outbound"


class DetectionCategory(StrEnum):
    """What category of detection triggered."""

    EXFILTRATION = "exfiltration"
    PII_LEAK = "pii_leak"
    ATTACK_VECTOR = "attack_vector"
    BEHAVIORAL = "behavioral"
    BEACON = "beacon"
    TELEMETRY = "telemetry"
    PATTERN_MATCH = "pattern_match"
    UNKNOWN = "unknown"


@dataclass(frozen=True, slots=True)
class TrafficEntry:
    """A single logged traffic event.

    Immutable, timestamped, and attributed to a service when possible.
    Lives in the in-memory ring buffer and optionally forwarded to remote.
    """

    id: str = field(default_factory=lambda: uuid.uuid4().hex[:12])
    timestamp: float = field(default_factory=time.time)

    # Connection metadata
    src_host: str = ""
    src_port: int = 0
    dst_host: str = ""
    dst_port: int = 0
    proto: str = "tcp"
    direction: TrafficDirection = TrafficDirection.OUTBOUND

    # HTTP metadata (if applicable)
    method: str = ""
    url: str = ""
    status_code: int = 0
    content_type: str = ""
    request_size: int = 0
    response_size: int = 0

    # Attribution
    service_name: str = ""
    process_name: str = ""
    process_pid: int = 0

    # Detection results
    detections: tuple[Detection, ...] = ()
    blocked: bool = False
    inspected: bool = False

    def to_dict(self) -> dict[str, Any]:
        """Serialize for JSON-RPC transport and remote logging."""
        return {
            "id": self.id,
            "timestamp": self.timestamp,
            "src_host": self.src_host,
            "src_port": self.src_port,
            "dst_host": self.dst_host,
            "dst_port": self.dst_port,
            "proto": self.proto,
            "direction": self.direction.value,
            "method": self.method,
            "url": self.url,
            "status_code": self.status_code,
            "content_type": self.content_type,
            "request_size": self.request_size,
            "response_size": self.response_size,
            "service_name": self.service_name,
            "process_name": self.process_name,
            "process_pid": self.process_pid,
            "detections": [d.to_dict() for d in self.detections],
            "blocked": self.blocked,
            "inspected": self.inspected,
        }

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> TrafficEntry:
        """Deserialize from JSON-RPC transport."""
        detections = tuple(
            Detection.from_dict(d) for d in data.get("detections", [])
        )
        return cls(
            id=data.get("id", ""),
            timestamp=data.get("timestamp", 0.0),
            src_host=data.get("src_host", ""),
            src_port=data.get("src_port", 0),
            dst_host=data.get("dst_host", ""),
            dst_port=data.get("dst_port", 0),
            proto=data.get("proto", "tcp"),
            direction=TrafficDirection(data.get("direction", "outbound")),
            method=data.get("method", ""),
            url=data.get("url", ""),
            status_code=data.get("status_code", 0),
            content_type=data.get("content_type", ""),
            request_size=data.get("request_size", 0),
            response_size=data.get("response_size", 0),
            service_name=data.get("service_name", ""),
            process_name=data.get("process_name", ""),
            process_pid=data.get("process_pid", 0),
            detections=detections,
            blocked=data.get("blocked", False),
            inspected=data.get("inspected", False),
        )


@dataclass(frozen=True, slots=True)
class Detection:
    """A pattern match or anomaly detection result."""

    rule_id: str
    category: DetectionCategory
    severity: Severity
    description: str
    matched_content: str = ""
    metadata: dict[str, Any] = field(default_factory=dict)

    def to_dict(self) -> dict[str, Any]:
        return {
            "rule_id": self.rule_id,
            "category": self.category.value,
            "severity": self.severity.value,
            "description": self.description,
            "matched_content": self.matched_content,
            "metadata": self.metadata,
        }

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> Detection:
        return cls(
            rule_id=data.get("rule_id", ""),
            category=DetectionCategory(data.get("category", "unknown")),
            severity=Severity(data.get("severity", "low")),
            description=data.get("description", ""),
            matched_content=data.get("matched_content", ""),
            metadata=data.get("metadata", {}),
        )
