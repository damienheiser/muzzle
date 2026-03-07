"""Service attribution database for the proxy layer.

Lightweight lookup table mapping destination hosts to known services.
Loaded from the same YAML service definitions used by the Swift app.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

import yaml


@dataclass
class ServiceInfo:
    """Minimal service info for proxy-side attribution."""

    name: str
    category: str  # essential, telemetry, optional
    essential: bool = False
    tls_passthrough: bool = False
    destinations: list[str] = field(default_factory=list)


class ServiceTaggerDB:
    """Fast hostname → service lookup for the proxy addon.

    Loads service definitions from YAML and builds a hostname lookup table.
    Supports wildcard matching (*.apple.com).
    """

    def __init__(self) -> None:
        self._exact: dict[str, ServiceInfo] = {}
        self._wildcard: list[tuple[str, ServiceInfo]] = []

    @property
    def service_count(self) -> int:
        return len({s.name for s in self._exact.values()})

    def load_from_directory(self, path: Path) -> int:
        """Load service definitions from a directory of YAML files.

        Returns number of services loaded.
        """
        count = 0
        if not path.is_dir():
            return 0

        for yaml_file in sorted(path.rglob("*.yaml")):
            if yaml_file.name.startswith(".") or yaml_file.name == "schema.yaml":
                continue
            try:
                with yaml_file.open() as f:
                    docs = yaml.safe_load(f)

                if isinstance(docs, list):
                    for doc in docs:
                        self._register_service(doc)
                        count += 1
                elif isinstance(docs, dict):
                    self._register_service(docs)
                    count += 1
            except Exception:
                continue

        return count

    def lookup(self, hostname: str) -> ServiceInfo | None:
        """Look up a hostname against the service database.

        Checks exact match first, then wildcard patterns.
        """
        hostname = hostname.lower().strip(".")

        # Exact match
        if hostname in self._exact:
            return self._exact[hostname]

        # Wildcard match (*.example.com matches sub.example.com)
        for pattern, service in self._wildcard:
            if hostname.endswith(pattern):
                return service

        return None

    def is_passthrough(self, hostname: str) -> bool:
        """Check if a hostname should bypass TLS inspection."""
        service = self.lookup(hostname)
        return service.tls_passthrough if service else False

    def _register_service(self, doc: dict[str, object]) -> None:
        """Register a single service definition."""
        name = str(doc.get("name", ""))
        if not name:
            return

        category = str(doc.get("category", "unknown"))
        essential = category == "essential"
        tls_passthrough = bool(doc.get("tls_passthrough", False))

        info = ServiceInfo(
            name=name,
            category=category,
            essential=essential,
            tls_passthrough=tls_passthrough,
        )

        # Extract destinations from network requirements
        # network can be a dict (single) or list of dicts
        networks = doc.get("network", {})
        net_list: list[dict[str, object]] = []
        if isinstance(networks, dict):
            net_list = [networks]
        elif isinstance(networks, list):
            net_list = [n for n in networks if isinstance(n, dict)]

        for net in net_list:
            dests = net.get("destinations", [])
            if isinstance(dests, list):
                for dest in dests:
                    dest_str = str(dest).lower().strip(".")
                    info.destinations.append(dest_str)
                    if dest_str.startswith("*."):
                        suffix = dest_str[1:]  # ".example.com"
                        self._wildcard.append((suffix, info))
                    else:
                        self._exact[dest_str] = info
