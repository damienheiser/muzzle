"""Tests for the One-Off Packet Detector."""

from mfwa.monitor.packet_detector import PacketDetector, RiskLevel


def _detector() -> PacketDetector:
    return PacketDetector()


class TestBasicDetection:
    def test_clean_packet(self) -> None:
        """Clean traffic should return safe risk level."""
        result = _detector().analyze(
            url="https://www.apple.com/shop/buy-iphone",
            method="GET",
            dst_host="www.apple.com",
            request_headers={"User-Agent": "Safari/537.36"},
        )
        assert result.risk_level in (RiskLevel.SAFE, RiskLevel.LOW)
        assert len(result.detections) == 0

    def test_sql_injection(self) -> None:
        """SQL injection should be detected."""
        result = _detector().analyze(
            url="https://example.com/search?q=1 UNION SELECT * FROM users",
            method="GET",
            dst_host="example.com",
        )
        assert result.risk_level in (RiskLevel.ELEVATED, RiskLevel.HIGH, RiskLevel.CRITICAL)
        assert any(d.rule_id == "ATK-001" for d in result.detections)

    def test_pii_in_body(self) -> None:
        """PII in request body should be detected."""
        result = _detector().analyze(
            request_body='{"ssn": "123-45-6789"}',
            method="POST",
            dst_host="api.example.com",
        )
        assert any(d.rule_id == "PII-003" for d in result.detections)


class TestHeuristics:
    def test_large_payload_heuristic(self) -> None:
        """Large request payloads should trigger heuristic detection."""
        result = _detector().analyze(
            method="POST",
            dst_host="unknown.com",
            request_size=100_000,
        )
        assert any(d.rule_id == "HEUR-001" for d in result.detections)

    def test_missing_user_agent(self) -> None:
        """Missing User-Agent should trigger heuristic."""
        result = _detector().analyze(
            url="https://example.com/api",
            method="GET",
            dst_host="example.com",
            request_headers={},
        )
        assert any(d.rule_id == "HEUR-003" for d in result.detections)

    def test_unusual_method(self) -> None:
        """Unusual HTTP methods to unknown hosts should be flagged."""
        result = _detector().analyze(
            method="DELETE",
            dst_host="unknown-host.xyz",
        )
        assert any(d.rule_id == "HEUR-002" for d in result.detections)


class TestRiskScoring:
    def test_multiple_detections_higher_score(self) -> None:
        """Multiple detections should produce higher risk scores."""
        d = _detector()
        single = d.analyze(
            url="https://example.com/search?q=<script>alert(1)</script>",
            method="GET",
            dst_host="example.com",
        )
        multi = d.analyze(
            url="https://example.com/search?q=<script>alert(1)</script>&path=../../../etc/passwd",
            method="GET",
            dst_host="example.com",
        )
        assert multi.risk_score >= single.risk_score

    def test_fingerprint_dedup(self) -> None:
        """Same content should produce same fingerprint."""
        d = _detector()
        r1 = d.analyze(url="https://a.com/x", method="GET", dst_host="a.com")
        r2 = d.analyze(url="https://a.com/x", method="GET", dst_host="a.com")
        assert r1.fingerprint == r2.fingerprint


class TestReporting:
    def test_to_dict(self) -> None:
        """Analysis result should serialize to dict."""
        result = _detector().analyze(
            url="https://evil.com/exfil?data=" + "A" * 50,
            method="GET",
            dst_host="evil.com",
        )
        d = result.to_dict()
        assert "analysis_id" in d
        assert "risk_level" in d
        assert "detections" in d
        assert isinstance(d["details"], list)

    def test_batch_analyze(self) -> None:
        """Batch analysis should process all entries."""
        entries = [
            {"url": "https://a.com/safe", "method": "GET", "dst_host": "a.com"},
            {"url": "https://b.com/?q=<script>x</script>", "method": "GET", "dst_host": "b.com"},
        ]
        results = _detector().batch_analyze(entries)
        assert len(results) == 2
        assert results[1].risk_score > results[0].risk_score
