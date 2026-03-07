"""Blocklist manager — downloads, parses, and maintains ad-blocking domain lists.

Supports multiple list formats (hosts file, domain list, adblock filter).
Periodically updates from configured sources.
"""

from __future__ import annotations

import logging
import re
import threading
import time
from dataclasses import dataclass, field
from pathlib import Path
from urllib.request import Request, urlopen

from mfwa.adblocker.bloom import BloomFilter

logger = logging.getLogger(__name__)


@dataclass
class BlocklistSource:
    """A blocklist source configuration."""

    name: str
    url: str
    format: str = "hosts"  # hosts, domains, adblock
    enabled: bool = True
    category: str = "ads"  # ads, tracking, malware, social


# Default blocklist sources (~500K domains)
_SB = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
_AG = "https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt"
_PL = "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=hosts&showintro=0"
_MD = "https://mirror1.malwaredomains.com/files/justdomains"
_NT = "https://raw.githubusercontent.com/notracking/hosts-blocklists/master/hostnames.txt"
_EP = "https://easylist.to/easylist/easyprivacy.txt"
_DP = "https://someonewhocares.org/hosts/hosts"
_OI = "https://dbl.oisd.nl/basic/"
_UH = "https://urlhaus.abuse.ch/downloads/hostfile/"
_PA = "https://phishing.army/download/phishing_army_blocklist.txt"

DEFAULT_SOURCES: list[BlocklistSource] = [
    BlocklistSource("StevenBlack Unified", _SB, "hosts", True, "ads"),
    BlocklistSource("AdGuard DNS", _AG, "adblock", True, "ads"),
    BlocklistSource("Peter Lowe's Ad List", _PL, "hosts", True, "ads"),
    BlocklistSource("Malware Domains", _MD, "domains", True, "malware"),
    BlocklistSource("NoTracking", _NT, "hosts", True, "tracking"),
    BlocklistSource("EasyPrivacy 3rd Party", _EP, "adblock", True, "tracking"),
    BlocklistSource("Dan Pollock's hosts", _DP, "hosts", True, "ads"),
    BlocklistSource("OISD Basic", _OI, "domains", True, "ads"),
    BlocklistSource("URLhaus Malware", _UH, "hosts", True, "malware"),
    BlocklistSource("Phishing Army", _PA, "domains", True, "malware"),
]


@dataclass
class BlocklistStats:
    """Statistics about loaded blocklists."""

    total_domains: int = 0
    sources_loaded: int = 0
    sources_failed: int = 0
    last_update: float = 0
    bloom_memory_bytes: int = 0
    categories: dict[str, int] = field(default_factory=dict)

    def to_dict(self) -> dict[str, object]:
        return {
            "total_domains": self.total_domains,
            "sources_loaded": self.sources_loaded,
            "sources_failed": self.sources_failed,
            "last_update": self.last_update,
            "bloom_memory_kb": self.bloom_memory_bytes // 1024,
            "categories": dict(self.categories),
        }


class BlocklistManager:
    """Manages ad-blocking domain lists with Bloom filter lookup.

    Downloads lists from configured sources, parses multiple formats,
    and loads domains into a Bloom filter for fast O(1) lookups.
    """

    def __init__(
        self,
        sources: list[BlocklistSource] | None = None,
        cache_dir: Path | None = None,
    ) -> None:
        self._sources = sources or DEFAULT_SOURCES
        self._cache_dir = cache_dir or Path.home() / ".mfwa" / "blocklists"
        self._bloom = BloomFilter(expected_items=600_000)
        self._whitelist: set[str] = set()
        self._stats = BlocklistStats()
        self._lock = threading.Lock()

    @property
    def stats(self) -> BlocklistStats:
        return self._stats

    def is_blocked(self, domain: str) -> bool:
        """Check if a domain is blocked."""
        domain = domain.lower().strip(".")
        if domain in self._whitelist:
            return False
        return domain in self._bloom

    def whitelist(self, domain: str) -> None:
        """Add a domain to the whitelist (bypass blocking)."""
        self._whitelist.add(domain.lower().strip("."))

    def remove_whitelist(self, domain: str) -> None:
        """Remove a domain from the whitelist."""
        self._whitelist.discard(domain.lower().strip("."))

    def load_all(self) -> BlocklistStats:
        """Download and load all enabled blocklist sources."""
        self._cache_dir.mkdir(parents=True, exist_ok=True)
        self._stats = BlocklistStats()

        for source in self._sources:
            if not source.enabled:
                continue
            try:
                domains = self._fetch_and_parse(source)
                count = self._bloom.add_many(domains)
                self._stats.total_domains += count
                self._stats.sources_loaded += 1
                self._stats.categories[source.category] = (
                    self._stats.categories.get(source.category, 0) + count
                )
                logger.info(
                    "Loaded %d domains from %s (%s)",
                    count, source.name, source.category,
                )
            except Exception as e:
                self._stats.sources_failed += 1
                logger.warning("Failed to load %s: %s", source.name, e)

        self._stats.last_update = time.time()
        self._stats.bloom_memory_bytes = self._bloom.memory_bytes
        return self._stats

    def _fetch_and_parse(self, source: BlocklistSource) -> list[str]:
        """Fetch a blocklist and parse domains from it."""
        cache_file = self._cache_dir / f"{source.name.replace(' ', '_')}.txt"

        # Try to download
        try:
            req = Request(source.url, headers={"User-Agent": "Muzzle/1.0"})
            with urlopen(req, timeout=30) as resp:  # noqa: S310
                content = resp.read().decode("utf-8", errors="ignore")
            cache_file.write_text(content)
        except Exception:
            # Fall back to cache
            if cache_file.exists():
                content = cache_file.read_text()
            else:
                raise

        # Parse based on format
        if source.format == "hosts":
            return self._parse_hosts(content)
        if source.format == "domains":
            return self._parse_domains(content)
        if source.format == "adblock":
            return self._parse_adblock(content)
        return []

    def _parse_hosts(self, content: str) -> list[str]:
        """Parse hosts file format (0.0.0.0 domain.com)."""
        domains: list[str] = []
        for line in content.splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) >= 2 and parts[0] in ("0.0.0.0", "127.0.0.1"):
                domain = parts[1].lower().strip(".")
                if domain and domain != "localhost":
                    domains.append(domain)
        return domains

    def _parse_domains(self, content: str) -> list[str]:
        """Parse plain domain list (one per line)."""
        domains: list[str] = []
        for line in content.splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            domain = line.lower().strip(".")
            if domain and "." in domain:
                domains.append(domain)
        return domains

    def _parse_adblock(self, content: str) -> list[str]:
        """Parse adblock filter format (||domain.com^)."""
        domains: list[str] = []
        pattern = re.compile(r"^\|\|([a-z0-9][\w\-.]+[a-z0-9])\^")
        for line in content.splitlines():
            line = line.strip().lower()
            if line.startswith("!") or not line.startswith("||"):
                continue
            match = pattern.match(line)
            if match:
                domains.append(match.group(1))
        return domains
