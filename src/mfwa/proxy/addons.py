"""mitmproxy addon pipeline for traffic inspection.

Addons form a sequential pipeline:
1. ServiceTagger — attribute traffic to known services
2. PatternInspector — run WAF pattern matching
3. TrafficLogger — log entries to ring buffer

Each addon implements mitmproxy's event hooks (request, response, etc.).
The pipeline runs async — inspection does not block traffic flow.
"""

from __future__ import annotations

import logging
import time
from typing import TYPE_CHECKING

from mitmproxy import http

from mfwa.logging.models import Detection, TrafficDirection, TrafficEntry
from mfwa.logging.ring_buffer import TrafficRingBuffer
from mfwa.proxy.pattern_matcher import MatchContext, PatternMatcher

if TYPE_CHECKING:
    from mfwa.proxy.service_tagger import ServiceTaggerDB

logger = logging.getLogger(__name__)


class ServiceTagger:
    """Attribute HTTP flows to known Apple/third-party services.

    Looks up the destination host against the service database
    and tags the flow with service metadata.
    """

    def __init__(self, service_db: ServiceTaggerDB | None = None) -> None:
        self._db = service_db

    def request(self, flow: http.HTTPFlow) -> None:
        """Tag the flow with service attribution on request."""
        if not self._db:
            return

        host = flow.request.pretty_host
        service = self._db.lookup(host)
        if service:
            flow.metadata["mfwa_service"] = service.name
            flow.metadata["mfwa_category"] = service.category
            flow.metadata["mfwa_essential"] = service.essential
        else:
            flow.metadata["mfwa_service"] = ""
            flow.metadata["mfwa_category"] = "unknown"
            flow.metadata["mfwa_essential"] = False


class PatternInspector:
    """Run WAF pattern matching on HTTP flows.

    Inspects request URL, headers, and body against compiled patterns.
    Stores detection results in flow metadata for the logger.
    """

    def __init__(self, matcher: PatternMatcher | None = None) -> None:
        self._matcher = matcher or PatternMatcher()

    def request(self, flow: http.HTTPFlow) -> None:
        """Inspect request for suspicious patterns."""
        ctx = MatchContext(
            url=flow.request.pretty_url,
            request_body=_safe_decode(flow.request.get_content(limit=65536)),
            request_headers={
                k: v for k, v in flow.request.headers.items()
            },
            method=flow.request.method,
            content_type=flow.request.headers.get("content-type", ""),
            request_size=len(flow.request.raw_content or b""),
            dst_host=flow.request.pretty_host,
            dst_port=flow.request.port,
            service_name=flow.metadata.get("mfwa_service", ""),
        )

        detections = self._matcher.match(ctx)
        if detections:
            existing = flow.metadata.get("mfwa_detections", [])
            existing.extend(detections)
            flow.metadata["mfwa_detections"] = existing

    def response(self, flow: http.HTTPFlow) -> None:
        """Inspect response for data in response body (exfil check)."""
        if not flow.response:
            return

        # Only inspect response bodies that might contain leaked data
        content_type = flow.response.headers.get("content-type", "")
        if not any(t in content_type for t in ("json", "text", "xml", "html", "form")):
            return

        ctx = MatchContext(
            url=flow.request.pretty_url,
            response_body=_safe_decode(flow.response.get_content(limit=65536)),
            response_headers={
                k: v for k, v in flow.response.headers.items()
            },
            dst_host=flow.request.pretty_host,
            service_name=flow.metadata.get("mfwa_service", ""),
        )

        # Only check PII rules against response
        detections = self._matcher.match(ctx)
        if detections:
            existing = flow.metadata.get("mfwa_detections", [])
            existing.extend(detections)
            flow.metadata["mfwa_detections"] = existing


class TrafficLogger:
    """Log HTTP flows to the in-memory ring buffer.

    Creates TrafficEntry objects from completed flows and appends
    them to the ring buffer. Entries include all metadata from
    upstream addons (service attribution, detections).
    """

    def __init__(self, buffer: TrafficRingBuffer) -> None:
        self._buffer = buffer

    def response(self, flow: http.HTTPFlow) -> None:
        """Log completed request/response pairs."""
        self._log_flow(flow)

    def error(self, flow: http.HTTPFlow) -> None:
        """Log errored flows."""
        self._log_flow(flow)

    def _log_flow(self, flow: http.HTTPFlow) -> None:
        """Build a TrafficEntry from a flow and append to buffer."""
        detections = tuple(
            d if isinstance(d, Detection) else Detection(
                rule_id="unknown",
                category=d.get("category", "unknown"),  # type: ignore[union-attr]
                severity=d.get("severity", "low"),  # type: ignore[union-attr]
                description=d.get("description", ""),  # type: ignore[union-attr]
            )
            for d in flow.metadata.get("mfwa_detections", [])
        )

        entry = TrafficEntry(
            timestamp=time.time(),
            src_host=flow.client_conn.peername[0] if flow.client_conn.peername else "",
            src_port=flow.client_conn.peername[1] if flow.client_conn.peername else 0,
            dst_host=flow.request.pretty_host,
            dst_port=flow.request.port,
            proto="tcp",
            direction=TrafficDirection.OUTBOUND,
            method=flow.request.method,
            url=flow.request.pretty_url,
            status_code=flow.response.status_code if flow.response else 0,
            content_type=(
                flow.response.headers.get("content-type", "")
                if flow.response else ""
            ),
            request_size=len(flow.request.raw_content or b""),
            response_size=len(flow.response.raw_content or b"") if flow.response else 0,
            service_name=flow.metadata.get("mfwa_service", ""),
            process_name="",  # Populated by IPC layer if available
            process_pid=0,
            detections=detections,
            blocked=False,
            inspected=True,
        )

        self._buffer.append(entry)


def _safe_decode(data: bytes | None, max_len: int = 65536) -> str:
    """Decode bytes to string, truncating and handling errors."""
    if not data:
        return ""
    try:
        return data[:max_len].decode("utf-8", errors="replace")
    except Exception:
        return ""
