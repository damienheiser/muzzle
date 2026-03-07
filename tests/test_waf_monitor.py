"""Tests for the WAF Continuous Monitor."""

from mfwa.logging.models import Detection, DetectionCategory, Severity, TrafficEntry
from mfwa.logging.ring_buffer import TrafficRingBuffer
from mfwa.monitor.waf_monitor import ThreatEvent, WAFConfig, WAFMonitor


def _make_buffer() -> TrafficRingBuffer:
    return TrafficRingBuffer(capacity=100)


def _make_monitor(buf: TrafficRingBuffer) -> WAFMonitor:
    config = WAFConfig(dedup_seconds=0)  # Disable dedup for tests
    return WAFMonitor(buf, config)


def test_clean_traffic_no_events() -> None:
    """Clean traffic should not generate threat events."""
    buf = _make_buffer()
    mon = _make_monitor(buf)
    mon.start()

    buf.append(TrafficEntry(dst_host="www.apple.com", url="https://www.apple.com/shop"))
    buf.append(TrafficEntry(dst_host="www.google.com", url="https://www.google.com/search"))

    events = mon.recent_events()
    assert len(events) == 0


def test_detection_generates_event() -> None:
    """Traffic with detections should generate threat events."""
    buf = _make_buffer()
    mon = _make_monitor(buf)
    mon.start()

    d = Detection(
        rule_id="PII-001",
        category=DetectionCategory.PII_LEAK,
        severity=Severity.HIGH,
        description="Email leak",
    )
    buf.append(TrafficEntry(dst_host="evil.com", detections=(d,)))

    events = mon.recent_events()
    assert len(events) == 1
    assert events[0].source_host == "evil.com"
    assert events[0].threat_score >= 0.5


def test_critical_detection_high_score() -> None:
    """Critical detections should produce high threat scores."""
    buf = _make_buffer()
    mon = _make_monitor(buf)
    mon.start()

    d = Detection(
        rule_id="PII-003",
        category=DetectionCategory.PII_LEAK,
        severity=Severity.CRITICAL,
        description="SSN leaked",
    )
    buf.append(TrafficEntry(dst_host="bad.com", detections=(d,)))

    events = mon.recent_events()
    assert len(events) == 1
    assert events[0].threat_score >= 0.8
    assert events[0].recommendation == "block"


def test_alert_callback_fires() -> None:
    """Alert handlers should be called for high-severity events."""
    buf = _make_buffer()
    mon = _make_monitor(buf)
    alerts: list[ThreatEvent] = []
    mon.on_alert(lambda e: alerts.append(e))
    mon.start()

    d = Detection(
        rule_id="ATK-001",
        category=DetectionCategory.ATTACK_VECTOR,
        severity=Severity.HIGH,
        description="SQL injection",
    )
    buf.append(TrafficEntry(dst_host="target.com", detections=(d,)))

    assert len(alerts) >= 1


def test_stats_tracking() -> None:
    """Monitor stats should track processed entries and threats."""
    buf = _make_buffer()
    mon = _make_monitor(buf)
    mon.start()

    buf.append(TrafficEntry(dst_host="clean.com"))
    d = Detection(
        rule_id="EXFIL-001",
        category=DetectionCategory.EXFILTRATION,
        severity=Severity.MEDIUM,
        description="Base64 in URL",
    )
    buf.append(TrafficEntry(dst_host="suspicious.com", detections=(d,)))

    stats = mon.stats()
    assert stats["total_processed"] == 2
    assert stats["total_threats"] >= 1


def test_event_to_dict() -> None:
    """ThreatEvent should serialize to dict correctly."""
    d = Detection(
        rule_id="TEST-001",
        category=DetectionCategory.TELEMETRY,
        severity=Severity.LOW,
        description="test",
    )
    event = ThreatEvent(
        event_id="waf-000001",
        timestamp=1000.0,
        source_host="test.com",
        detections=(d,),
        threat_score=0.3,
        recommendation="monitor",
    )
    result = event.to_dict()
    assert result["event_id"] == "waf-000001"
    assert result["recommendation"] == "monitor"
    assert len(result["detections"]) == 1
