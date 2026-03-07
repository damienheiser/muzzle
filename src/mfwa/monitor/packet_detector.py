"""One-Off Packet Detector.

Analyzes individual packets or traffic entries on-demand (not continuous).
Used for deep inspection of suspicious traffic, manual analysis, and
generating detailed reports for specific connections.
"""

from __future__ import annotations

import hashlib
import re
import time
from dataclasses import dataclass
from enum import StrEnum

from mfwa.logging.models import Detection, DetectionCategory, Severity
from mfwa.proxy.pattern_matcher import MatchContext, PatternMatcher


class RiskLevel(StrEnum):
    """Risk classification for analyzed packets."""

    SAFE = "safe"
    LOW = "low"
    MODERATE = "moderate"
    ELEVATED = "elevated"
    HIGH = "high"
    CRITICAL = "critical"


@dataclass(frozen=True)
class PacketAnalysis:
    """Complete analysis result for a single packet/request."""

    analysis_id: str
    timestamp: float
    dst_host: str
    url: str
    method: str
    detections: tuple[Detection, ...]
    risk_level: RiskLevel
    risk_score: float  # 0.0 - 1.0
    summary: str
    details: tuple[str, ...]
    fingerprint: str  # Content hash for dedup
    request_size: int = 0
    response_size: int = 0

    def to_dict(self) -> dict[str, object]:
        return {
            "analysis_id": self.analysis_id,
            "timestamp": self.timestamp,
            "dst_host": self.dst_host,
            "url": self.url,
            "method": self.method,
            "detections": [
                {
                    "rule_id": d.rule_id,
                    "category": d.category.value,
                    "severity": d.severity.value,
                    "description": d.description,
                    "matched_content": d.matched_content,
                }
                for d in self.detections
            ],
            "risk_level": self.risk_level.value,
            "risk_score": self.risk_score,
            "summary": self.summary,
            "details": list(self.details),
            "fingerprint": self.fingerprint,
        }


class PacketDetector:
    """On-demand deep packet analysis engine.

    Runs comprehensive pattern matching plus heuristic analysis on
    individual traffic entries. Not attached to any buffer — called
    explicitly when detailed analysis is needed.
    """

    def __init__(self) -> None:
        self._matcher = PatternMatcher()
        self._analysis_count = 0

    def analyze(
        self,
        *,
        url: str = "",
        method: str = "GET",
        request_headers: dict[str, str] | None = None,
        request_body: str = "",
        response_body: str = "",
        dst_host: str = "",
        request_size: int = 0,
        response_size: int = 0,
    ) -> PacketAnalysis:
        """Perform deep analysis on a single packet/request."""
        self._analysis_count += 1
        now = time.time()

        # Run pattern matcher
        ctx = MatchContext(
            url=url,
            request_body=request_body,
            response_body=response_body,
            request_headers=request_headers,
        )
        detections = self._matcher.match(ctx)

        # Run heuristic analysis
        heuristic_detections = self._run_heuristics(
            url=url,
            method=method,
            headers=request_headers or {},
            request_body=request_body,
            response_body=response_body,
            dst_host=dst_host,
            request_size=request_size,
            response_size=response_size,
        )
        all_detections = detections + heuristic_detections

        # Calculate risk
        risk_score = self._calculate_risk(all_detections, request_size, response_size)
        risk_level = self._score_to_level(risk_score)

        # Build details
        details = self._build_details(
            all_detections, url, method, dst_host, request_size, response_size
        )

        # Build summary
        summary = self._build_summary(all_detections, dst_host, risk_level)

        # Content fingerprint for dedup
        fingerprint = hashlib.sha256(
            f"{dst_host}:{url}:{method}:{request_body[:200]}".encode()
        ).hexdigest()[:16]

        return PacketAnalysis(
            analysis_id=f"pkt-{self._analysis_count:06d}",
            timestamp=now,
            dst_host=dst_host or _extract_host(url),
            url=url,
            method=method,
            detections=tuple(all_detections),
            risk_level=risk_level,
            risk_score=risk_score,
            summary=summary,
            details=tuple(details),
            fingerprint=fingerprint,
            request_size=request_size,
            response_size=response_size,
        )

    def batch_analyze(
        self, entries: list[dict[str, object]]
    ) -> list[PacketAnalysis]:
        """Analyze a batch of entries."""
        return [
            self.analyze(
                url=str(e.get("url", "")),
                method=str(e.get("method", "GET")),
                request_headers=e.get("request_headers"),  # type: ignore[arg-type]
                request_body=str(e.get("request_body", "")),
                response_body=str(e.get("response_body", "")),
                dst_host=str(e.get("dst_host", "")),
                request_size=int(e.get("request_size", 0)),
                response_size=int(e.get("response_size", 0)),
            )
            for e in entries
        ]

    @property
    def total_analyses(self) -> int:
        return self._analysis_count

    # MARK: - Heuristics

    def _run_heuristics(
        self,
        *,
        url: str,
        method: str,
        headers: dict[str, str],
        request_body: str,
        response_body: str,
        dst_host: str,
        request_size: int,
        response_size: int,
    ) -> list[Detection]:
        """Run heuristic-based detections beyond regex patterns."""
        detections: list[Detection] = []

        # Large payload heuristic
        if request_size > 50_000:
            detections.append(
                Detection(
                    rule_id="HEUR-001",
                    category=DetectionCategory.EXFILTRATION,
                    severity=Severity.MEDIUM,
                    description=f"Unusually large request payload ({request_size} bytes)",
                )
            )

        # Suspicious method + destination combo
        if method in ("PUT", "DELETE", "PATCH") and not _is_known_api(dst_host):
            detections.append(
                Detection(
                    rule_id="HEUR-002",
                    category=DetectionCategory.ATTACK_VECTOR,
                    severity=Severity.LOW,
                    description=f"Unusual HTTP method {method} to unknown host",
                )
            )

        # Missing or suspicious headers
        if "User-Agent" not in headers:
            detections.append(
                Detection(
                    rule_id="HEUR-003",
                    category=DetectionCategory.BEACON,
                    severity=Severity.LOW,
                    description="Request missing User-Agent header",
                )
            )

        # High entropy in URL parameters (potential encoded exfiltration)
        if "?" in url:
            query = url.split("?", 1)[1]
            if len(query) > 100:
                entropy = _shannon_entropy(query)
                if entropy > 4.5:
                    detections.append(
                        Detection(
                            rule_id="HEUR-004",
                            category=DetectionCategory.EXFILTRATION,
                            severity=Severity.MEDIUM,
                            description=f"High-entropy URL parameters (entropy={entropy:.1f})",
                        )
                    )

        # Response significantly larger than request (data download)
        if response_size > 0 and request_size > 0:
            ratio = response_size / max(request_size, 1)
            if ratio > 100 and response_size > 100_000:
                detections.append(
                    Detection(
                        rule_id="HEUR-005",
                        category=DetectionCategory.EXFILTRATION,
                        severity=Severity.LOW,
                        description=(
                            f"Response {ratio:.0f}x larger than "
                            f"request ({response_size} bytes)"
                        ),
                    )
                )

        return detections

    # MARK: - Scoring

    def _calculate_risk(
        self,
        detections: list[Detection],
        request_size: int,
        response_size: int,
    ) -> float:
        """Calculate composite risk score."""
        if not detections:
            return 0.0

        severity_weights = {
            Severity.LOW: 0.1,
            Severity.MEDIUM: 0.3,
            Severity.HIGH: 0.65,
            Severity.CRITICAL: 0.95,
        }

        # Highest severity drives the base score
        base = max(severity_weights.get(d.severity, 0.1) for d in detections)

        # Category diversity bonus (multiple attack types = worse)
        categories = {d.category for d in detections}
        diversity_bonus = min(0.15, (len(categories) - 1) * 0.05)

        # Volume bonus
        volume_bonus = min(0.1, (len(detections) - 1) * 0.02)

        return min(1.0, base + diversity_bonus + volume_bonus)

    def _score_to_level(self, score: float) -> RiskLevel:
        if score < 0.05:
            return RiskLevel.SAFE
        if score < 0.2:
            return RiskLevel.LOW
        if score < 0.4:
            return RiskLevel.MODERATE
        if score < 0.6:
            return RiskLevel.ELEVATED
        if score < 0.8:
            return RiskLevel.HIGH
        return RiskLevel.CRITICAL

    # MARK: - Reporting

    def _build_details(
        self,
        detections: list[Detection],
        url: str,
        method: str,
        dst_host: str,
        request_size: int,
        response_size: int,
    ) -> list[str]:
        """Build human-readable detail lines."""
        details: list[str] = []
        details.append(f"Target: {method} {dst_host}")
        if url:
            details.append(f"URL: {url[:200]}")
        details.append(f"Payload: {request_size}B request, {response_size}B response")

        if detections:
            details.append(f"Detections: {len(detections)} rule(s) triggered")
            for d in detections:
                details.append(
                    f"  [{d.severity.value.upper()}] {d.rule_id}: {d.description}"
                )
                if d.matched_content:
                    details.append(f"    Matched: {d.matched_content[:80]}")

        return details

    def _build_summary(
        self,
        detections: list[Detection],
        dst_host: str,
        risk_level: RiskLevel,
    ) -> str:
        """Build a one-line summary."""
        if not detections:
            return f"Clean traffic to {dst_host} — no threats detected."

        categories = {d.category.value for d in detections}
        highest = max(d.severity for d in detections)
        return (
            f"{risk_level.value.upper()} risk: {len(detections)} detection(s) "
            f"({', '.join(categories)}) targeting {dst_host}. "
            f"Highest severity: {highest.value}."
        )


def _extract_host(url: str) -> str:
    """Extract hostname from URL."""
    match = re.match(r"https?://([^/:]+)", url)
    return match.group(1) if match else ""


def _is_known_api(host: str) -> bool:
    """Check if host is a known API endpoint."""
    api_patterns = (
        "api.", "gateway.", "graph.", "graphql.",
        ".amazonaws.com", ".googleapis.com", ".azure.com",
    )
    return any(p in host for p in api_patterns)


def _shannon_entropy(data: str) -> float:
    """Calculate Shannon entropy of a string."""
    import math
    from collections import Counter

    if not data:
        return 0.0
    counts = Counter(data)
    length = len(data)
    return -sum(
        (c / length) * math.log2(c / length) for c in counts.values()
    )
