"""Tests for the Bloom filter ad blocker."""

from mfwa.adblocker.bloom import BloomFilter


def test_add_and_check() -> None:
    """Items added should be found."""
    bf = BloomFilter(expected_items=100)
    bf.add("ads.example.com")
    assert "ads.example.com" in bf
    assert "clean.example.com" not in bf


def test_count() -> None:
    """Count should track insertions."""
    bf = BloomFilter(expected_items=100)
    bf.add("a.com")
    bf.add("b.com")
    bf.add("c.com")
    assert bf.count == 3


def test_no_false_negatives() -> None:
    """All inserted items must be found (no false negatives)."""
    bf = BloomFilter(expected_items=10000)
    domains = [f"domain-{i}.com" for i in range(1000)]
    for d in domains:
        bf.add(d)

    for d in domains:
        assert d in bf


def test_low_false_positive_rate() -> None:
    """False positive rate should be below configured threshold."""
    bf = BloomFilter(expected_items=10000, fpr=0.01)
    for i in range(10000):
        bf.add(f"blocked-{i}.com")

    # Check 10000 items that were NOT added
    false_positives = sum(
        1 for i in range(10000) if f"clean-{i}.com" in bf
    )
    # Should be well under 1% (100 out of 10000)
    assert false_positives < 200  # Allow 2x margin


def test_add_many() -> None:
    """add_many should bulk insert."""
    bf = BloomFilter(expected_items=1000)
    domains = [f"ad-{i}.com" for i in range(500)]
    count = bf.add_many(domains)
    assert count == 500
    assert bf.count == 500
    assert "ad-0.com" in bf
    assert "ad-499.com" in bf


def test_memory_efficiency() -> None:
    """Bloom filter should use significantly less memory than raw storage."""
    bf = BloomFilter(expected_items=500000, fpr=0.001)
    # ~600KB for 500K domains is efficient
    assert bf.memory_bytes < 1_200_000  # Under 1.2MB
