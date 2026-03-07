"""WAF Continuous Monitor.

Watches the traffic ring buffer in real-time, applying pattern matching rules
and escalating detections based on configurable thresholds. Supports:
- Rolling window threat scoring
- Rate-based anomaly detection
- Auto-block recommendations
- Alert aggregation and deduplication
"""

from __future__ import annotations

import contextlib
import threading
import time
from collections import defaultdict
from collections.abc import Callable
from dataclasses import dataclass

from mfwa.logging.models import Detection, Severity, TrafficEntry
from mfwa.logging.ring_buffer import TrafficRingBuffer
from mfwa.proxy.pattern_matcher import MatchContext, PatternMatcher


@dataclass(frozen=True)
class ThreatEvent:
    """An aggregated threat event combining one or more detections."""

    event_id: str
    timestamp: float
    source_host: str
    detections: tuple[Detection, ...]
    threat_score: float  # 0.0 - 1.0
    recommendation: str  # "monitor", "alert", "block"
    entry_count: int = 1

    def to_dict(self) -> dict[str, object]:
        return {
            "event_id": self.event_id,
            "timestamp": self.timestamp,
            "source_host": self.source_host,
            "detections": [
                {
                    "rule_id": d.rule_id,
                    "category": d.category.value,
                    "severity": d.severity.value,
                    "description": d.description,
                }
                for d in self.detections
            ],
            "threat_score": self.threat_score,
            "recommendation": self.recommendation,
            "entry_count": self.entry_count,
        }


@dataclass
class WAFConfig:
    """Configuration for the WAF monitor."""

    window_seconds: int = 300  # 5-minute rolling window
    score_threshold_alert: float = 0.5
    score_threshold_block: float = 0.8
    rate_limit_per_host: int = 100  # requests per window
    dedup_seconds: int = 60
    max_events: int = 1000


class WAFMonitor:
    """Continuous WAF monitor that watches traffic for threats.

    Attaches to a TrafficRingBuffer as a listener and processes each
    new entry through the pattern matcher with rolling-window scoring.
    """

    def __init__(
        self,
        ring_buffer: TrafficRingBuffer,
        config: WAFConfig | None = None,
    ) -> None:
        self._buffer = ring_buffer
        self._config = config or WAFConfig()
        self._matcher = PatternMatcher()
        self._lock = threading.Lock()

        # Rolling window state
        self._host_counts: dict[str, list[float]] = defaultdict(list)
        self._recent_events: list[ThreatEvent] = []
        self._seen_rules: dict[str, float] = {}  # rule_id+host -> last_seen timestamp

        # Alert callbacks
        self._alert_handlers: list[Callable[[ThreatEvent], None]] = []

        # Stats
        self._total_processed = 0
        self._total_threats = 0
        self._total_blocked = 0

    @property
    def is_running(self) -> bool:
        return self._running

    def start(self) -> None:
        """Start monitoring by attaching to the ring buffer."""
        self._running = True
        self._buffer.add_listener(self._on_entry)

    def stop(self) -> None:
        """Stop monitoring."""
        self._running = False

    def on_alert(self, handler: Callable[[ThreatEvent], None]) -> None:
        """Register a callback for threat events."""
        self._alert_handlers.append(handler)

    def recent_events(self, limit: int = 50) -> list[ThreatEvent]:
        """Return recent threat events."""
        with self._lock:
            return list(self._recent_events[:limit])

    def stats(self) -> dict[str, object]:
        """Return monitor statistics."""
        with self._lock:
            return {
                "total_processed": self._total_processed,
                "total_threats": self._total_threats,
                "total_blocked": self._total_blocked,
                "active_events": len(self._recent_events),
                "monitored_hosts": len(self._host_counts),
            }

    def _on_entry(self, entry: TrafficEntry) -> None:
        """Process a new traffic entry."""
        self._total_processed += 1
        now = time.time()

        # Run pattern matching on URL if available
        extra_detections: list[Detection] = []
        if entry.url:
            ctx = MatchContext(url=entry.url)
            extra_detections = self._matcher.match(ctx)

        if not extra_detections and not entry.detections:
            # Track host rate even for clean entries
            self._track_host_rate(entry.dst_host, now)
            return

        # Combine proxy-detected + monitor-detected
        all_detections = list(entry.detections) + extra_detections

        # Calculate threat score
        score = self._calculate_threat_score(all_detections, entry.dst_host, now)

        # Determine recommendation
        if score >= self._config.score_threshold_block:
            recommendation = "block"
            self._total_blocked += 1
        elif score >= self._config.score_threshold_alert:
            recommendation = "alert"
        else:
            recommendation = "monitor"

        # Dedup check
        dedup_key = f"{entry.dst_host}:{','.join(d.rule_id for d in all_detections)}"
        if self._is_duplicate(dedup_key, now):
            return

        # Create threat event
        event = ThreatEvent(
            event_id=f"waf-{self._total_threats:06d}",
            timestamp=now,
            source_host=entry.dst_host,
            detections=tuple(all_detections),
            threat_score=score,
            recommendation=recommendation,
        )

        with self._lock:
            self._recent_events.insert(0, event)
            if len(self._recent_events) > self._config.max_events:
                self._recent_events.pop()
            self._total_threats += 1

        # Fire alert callbacks
        if recommendation in ("alert", "block"):
            for handler in self._alert_handlers:
                with contextlib.suppress(Exception):
                    handler(event)

    def _calculate_threat_score(
        self, detections: list[Detection], host: str, now: float
    ) -> float:
        """Calculate a composite threat score from detections and context."""
        if not detections:
            return 0.0

        # Base score from highest severity
        severity_scores = {
            Severity.LOW: 0.1,
            Severity.MEDIUM: 0.3,
            Severity.HIGH: 0.6,
            Severity.CRITICAL: 0.9,
        }

        max_severity_score = max(severity_scores.get(d.severity, 0.1) for d in detections)

        # Volume bonus: more detections = higher score
        volume_bonus = min(0.2, len(detections) * 0.03)

        # Rate bonus: high request rate from this host
        rate_bonus = 0.0
        host_rate = self._get_host_rate(host, now)
        if host_rate > self._config.rate_limit_per_host:
            rate_bonus = min(0.2, (host_rate - self._config.rate_limit_per_host) * 0.002)

        return min(1.0, max_severity_score + volume_bonus + rate_bonus)

    def _track_host_rate(self, host: str, now: float) -> None:
        """Track request rate for a host."""
        window_start = now - self._config.window_seconds
        with self._lock:
            timestamps = self._host_counts[host]
            timestamps.append(now)
            # Prune old entries
            self._host_counts[host] = [t for t in timestamps if t > window_start]

    def _get_host_rate(self, host: str, now: float) -> int:
        """Get the request count for a host in the current window."""
        self._track_host_rate(host, now)
        with self._lock:
            return len(self._host_counts.get(host, []))

    def _is_duplicate(self, key: str, now: float) -> bool:
        """Check if this detection was recently seen (dedup)."""
        with self._lock:
            last_seen = self._seen_rules.get(key, 0)
            if now - last_seen < self._config.dedup_seconds:
                return True
            self._seen_rules[key] = now
            return False
