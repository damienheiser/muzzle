"""Tests for the in-memory traffic ring buffer."""

from mfwa.logging.models import Detection, DetectionCategory, Severity, TrafficEntry
from mfwa.logging.ring_buffer import TrafficRingBuffer


def test_append_and_recent() -> None:
    """Buffer stores entries and returns them newest-first."""
    buf = TrafficRingBuffer(capacity=10)
    for i in range(5):
        buf.append(TrafficEntry(dst_host=f"host-{i}"))

    recent = buf.recent(3)
    assert len(recent) == 3
    assert recent[0].dst_host == "host-4"
    assert recent[2].dst_host == "host-2"


def test_capacity_eviction() -> None:
    """Oldest entries are evicted when capacity is exceeded."""
    buf = TrafficRingBuffer(capacity=3)
    for i in range(5):
        buf.append(TrafficEntry(dst_host=f"host-{i}"))

    recent = buf.recent(10)
    assert len(recent) == 3
    assert recent[0].dst_host == "host-4"
    assert recent[2].dst_host == "host-2"


def test_stats_tracking() -> None:
    """Stats track totals correctly."""
    buf = TrafficRingBuffer(capacity=100)

    detection = Detection(
        rule_id="TEST-001",
        category=DetectionCategory.PII_LEAK,
        severity=Severity.HIGH,
        description="test detection",
    )

    buf.append(TrafficEntry(dst_host="a.com", blocked=True, detections=(detection,)))
    buf.append(TrafficEntry(dst_host="b.com"))
    buf.append(TrafficEntry(dst_host="c.com", detections=(detection, detection)))

    stats = buf.stats()
    assert stats.size == 3
    assert stats.total_logged == 3
    assert stats.total_blocked == 1
    assert stats.total_detections == 3


def test_query_by_service() -> None:
    """Query filters by service name."""
    buf = TrafficRingBuffer(capacity=100)
    buf.append(TrafficEntry(dst_host="a.com", service_name="networkd"))
    buf.append(TrafficEntry(dst_host="b.com", service_name="diagnosticd"))
    buf.append(TrafficEntry(dst_host="c.com", service_name="networkd"))

    results = buf.query(service="networkd")
    assert len(results) == 2
    assert all(e.service_name == "networkd" for e in results)


def test_query_detections_only() -> None:
    """Query filters for entries with detections."""
    buf = TrafficRingBuffer(capacity=100)
    d = Detection(
        rule_id="X", category=DetectionCategory.TELEMETRY,
        severity=Severity.LOW, description="test",
    )
    buf.append(TrafficEntry(dst_host="a.com"))
    buf.append(TrafficEntry(dst_host="b.com", detections=(d,)))
    buf.append(TrafficEntry(dst_host="c.com"))

    results = buf.query(detections_only=True)
    assert len(results) == 1
    assert results[0].dst_host == "b.com"


def test_query_min_severity() -> None:
    """Query filters by minimum detection severity."""
    buf = TrafficRingBuffer(capacity=100)
    low = Detection(
        rule_id="L", category=DetectionCategory.TELEMETRY,
        severity=Severity.LOW, description="low",
    )
    high = Detection(
        rule_id="H", category=DetectionCategory.EXFILTRATION,
        severity=Severity.HIGH, description="high",
    )
    buf.append(TrafficEntry(dst_host="a.com", detections=(low,)))
    buf.append(TrafficEntry(dst_host="b.com", detections=(high,)))
    buf.append(TrafficEntry(dst_host="c.com"))

    results = buf.query(min_severity=Severity.HIGH)
    assert len(results) == 1
    assert results[0].dst_host == "b.com"


def test_listener_callback() -> None:
    """Listeners are called on new entries."""
    buf = TrafficRingBuffer(capacity=100)
    received: list[TrafficEntry] = []
    buf.add_listener(lambda e: received.append(e))

    buf.append(TrafficEntry(dst_host="test.com"))
    assert len(received) == 1
    assert received[0].dst_host == "test.com"


def test_clear() -> None:
    """Clear removes entries but preserves stats."""
    buf = TrafficRingBuffer(capacity=100)
    buf.append(TrafficEntry(dst_host="a.com"))
    buf.append(TrafficEntry(dst_host="b.com"))

    buf.clear()
    assert buf.stats().size == 0
    assert buf.stats().total_logged == 2  # Stats preserved


def test_all_detections() -> None:
    """All detections returns entry+detection pairs."""
    buf = TrafficRingBuffer(capacity=100)
    d1 = Detection(
        rule_id="A", category=DetectionCategory.PII_LEAK,
        severity=Severity.MEDIUM, description="a",
    )
    d2 = Detection(
        rule_id="B", category=DetectionCategory.EXFILTRATION,
        severity=Severity.HIGH, description="b",
    )
    buf.append(TrafficEntry(dst_host="x.com", detections=(d1, d2)))
    buf.append(TrafficEntry(dst_host="y.com"))

    pairs = buf.all_detections()
    assert len(pairs) == 2
    # Entry is newest-first, but detections within an entry are in order
    assert pairs[0][1].rule_id == "A"
    assert pairs[1][1].rule_id == "B"
