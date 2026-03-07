"""DNS blocking server.

Lightweight DNS proxy that intercepts queries and blocks domains
matching the blocklist. Forwards non-blocked queries to upstream DNS.
Uses the Bloom filter for O(1) domain lookups.
"""

from __future__ import annotations

import logging
import socket
import struct
import threading
from dataclasses import dataclass

from mfwa.adblocker.blocklist import BlocklistManager

logger = logging.getLogger(__name__)


@dataclass
class DNSStats:
    """DNS server statistics."""

    total_queries: int = 0
    blocked_queries: int = 0
    forwarded_queries: int = 0
    errors: int = 0

    def to_dict(self) -> dict[str, object]:
        return {
            "total_queries": self.total_queries,
            "blocked_queries": self.blocked_queries,
            "forwarded_queries": self.forwarded_queries,
            "errors": self.errors,
            "block_rate": (
                f"{self.blocked_queries / self.total_queries * 100:.1f}%"
                if self.total_queries > 0
                else "0%"
            ),
        }


class DNSBlockingServer:
    """A DNS proxy server that blocks ad/tracking domains.

    Listens on a local UDP port, checks incoming queries against the
    blocklist (Bloom filter), and either returns NXDOMAIN for blocked
    domains or forwards to an upstream DNS server.
    """

    def __init__(
        self,
        blocklist: BlocklistManager,
        listen_addr: str = "127.0.0.1",
        listen_port: int = 5353,
        upstream_dns: str = "1.1.1.1",
        upstream_port: int = 53,
    ) -> None:
        self._blocklist = blocklist
        self._listen_addr = listen_addr
        self._listen_port = listen_port
        self._upstream_dns = upstream_dns
        self._upstream_port = upstream_port
        self._stats = DNSStats()
        self._running = False
        self._sock: socket.socket | None = None
        self._thread: threading.Thread | None = None

    @property
    def stats(self) -> DNSStats:
        return self._stats

    @property
    def is_running(self) -> bool:
        return self._running

    def start(self) -> None:
        """Start the DNS blocking server."""
        if self._running:
            return

        self._sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self._sock.bind((self._listen_addr, self._listen_port))
        self._sock.settimeout(1.0)
        self._running = True

        self._thread = threading.Thread(target=self._serve, daemon=True)
        self._thread.start()

        logger.info(
            "DNS blocking server started on %s:%d (upstream: %s:%d)",
            self._listen_addr, self._listen_port,
            self._upstream_dns, self._upstream_port,
        )

    def stop(self) -> None:
        """Stop the DNS blocking server."""
        self._running = False
        if self._sock:
            self._sock.close()
            self._sock = None
        if self._thread:
            self._thread.join(timeout=5)
            self._thread = None

    def _serve(self) -> None:
        """Main server loop — receive DNS queries and respond."""
        while self._running and self._sock:
            try:
                data, addr = self._sock.recvfrom(4096)
                self._stats.total_queries += 1

                # Parse the query domain
                domain = self._extract_domain(data)
                if not domain:
                    self._stats.errors += 1
                    continue

                if self._blocklist.is_blocked(domain):
                    # Return NXDOMAIN (blocked)
                    response = self._build_nxdomain(data)
                    self._sock.sendto(response, addr)
                    self._stats.blocked_queries += 1
                    logger.debug("BLOCKED: %s", domain)
                else:
                    # Forward to upstream
                    response = self._forward_query(data)
                    if response:
                        self._sock.sendto(response, addr)
                        self._stats.forwarded_queries += 1
                    else:
                        self._stats.errors += 1

            except TimeoutError:
                continue
            except Exception as e:
                if self._running:
                    logger.debug("DNS server error: %s", e)
                    self._stats.errors += 1

    def _extract_domain(self, data: bytes) -> str | None:
        """Extract the queried domain name from a DNS packet."""
        try:
            # Skip header (12 bytes)
            offset = 12
            labels: list[str] = []

            while offset < len(data):
                length = data[offset]
                if length == 0:
                    break
                offset += 1
                labels.append(data[offset : offset + length].decode("ascii"))
                offset += length

            return ".".join(labels).lower() if labels else None
        except Exception:
            return None

    def _build_nxdomain(self, query: bytes) -> bytes:
        """Build an NXDOMAIN response for a blocked domain."""
        # Copy the transaction ID and set response flags
        response = bytearray(query[:2])  # Transaction ID

        # Flags: QR=1, OPCODE=0, AA=1, TC=0, RD=1, RA=1, RCODE=3 (NXDOMAIN)
        response.extend(struct.pack(">H", 0x8583))

        # QDCOUNT=1, ANCOUNT=0, NSCOUNT=0, ARCOUNT=0
        response.extend(struct.pack(">HHH", 1, 0, 0))

        # Append original question section
        # Skip header (12 bytes), copy the question
        offset = 12
        while offset < len(query):
            length = query[offset]
            if length == 0:
                offset += 1
                break
            offset += 1 + length
        # Include QTYPE and QCLASS (4 bytes after null label)
        offset += 4
        response.extend(query[12:offset])

        return bytes(response)

    def _forward_query(self, data: bytes) -> bytes | None:
        """Forward a DNS query to the upstream server."""
        try:
            sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sock.settimeout(5.0)
            sock.sendto(data, (self._upstream_dns, self._upstream_port))
            response, _ = sock.recvfrom(4096)
            sock.close()
            return response
        except Exception as e:
            logger.debug("Upstream DNS error: %s", e)
            return None
