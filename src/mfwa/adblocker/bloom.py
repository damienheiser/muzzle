"""Bloom filter for fast domain lookup.

Memory-efficient probabilistic data structure for checking if a domain
is in the blocklist. ~500K domains in ~600KB of memory with <0.1% FPR.
"""

from __future__ import annotations

import hashlib
import math
from array import array


class BloomFilter:
    """A simple Bloom filter for domain blocking.

    Uses multiple hash functions derived from SHA-256 to minimize
    false positives while keeping memory usage low.
    """

    def __init__(self, expected_items: int = 500_000, fpr: float = 0.001) -> None:
        """Initialize Bloom filter.

        Args:
            expected_items: Expected number of items to insert.
            fpr: Desired false positive rate.
        """
        self._size = self._optimal_size(expected_items, fpr)
        self._hash_count = self._optimal_hashes(self._size, expected_items)
        self._bits = array("B", [0] * ((self._size + 7) // 8))
        self._count = 0

    @property
    def size(self) -> int:
        """Number of bits in the filter."""
        return self._size

    @property
    def hash_count(self) -> int:
        """Number of hash functions used."""
        return self._hash_count

    @property
    def count(self) -> int:
        """Number of items inserted."""
        return self._count

    @property
    def memory_bytes(self) -> int:
        """Memory used by the bit array."""
        return len(self._bits)

    def add(self, item: str) -> None:
        """Add an item to the filter."""
        for pos in self._get_positions(item):
            byte_idx = pos >> 3
            bit_idx = pos & 7
            self._bits[byte_idx] |= 1 << bit_idx
        self._count += 1

    def __contains__(self, item: str) -> bool:
        """Check if an item might be in the filter."""
        return all(
            (self._bits[pos >> 3] >> (pos & 7)) & 1
            for pos in self._get_positions(item)
        )

    def add_many(self, items: list[str]) -> int:
        """Add multiple items. Returns count added."""
        for item in items:
            self.add(item)
        return len(items)

    def _get_positions(self, item: str) -> list[int]:
        """Get bit positions for an item using double hashing."""
        digest = hashlib.sha256(item.encode()).digest()
        h1 = int.from_bytes(digest[:8], "big")
        h2 = int.from_bytes(digest[8:16], "big")
        return [(h1 + i * h2) % self._size for i in range(self._hash_count)]

    @staticmethod
    def _optimal_size(n: int, p: float) -> int:
        """Calculate optimal bit array size."""
        return int(-n * math.log(p) / (math.log(2) ** 2))

    @staticmethod
    def _optimal_hashes(m: int, n: int) -> int:
        """Calculate optimal number of hash functions."""
        return max(1, int((m / n) * math.log(2)))
