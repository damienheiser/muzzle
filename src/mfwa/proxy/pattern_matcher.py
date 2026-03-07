"""WAF-like pattern matching engine.

Detects exfiltration, PII leakage, attack vectors, beacons, and telemetry
patterns in HTTP traffic. Rules are compiled regex sets organized by category.

Used as a mitmproxy addon and callable independently for testing.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field

from mfwa.logging.models import Detection, DetectionCategory, Severity


@dataclass(frozen=True, slots=True)
class PatternRule:
    """A single detection rule with compiled regex."""

    id: str
    category: DetectionCategory
    severity: Severity
    description: str
    pattern: re.Pattern[str]
    check_url: bool = True
    check_body: bool = True
    check_headers: bool = False


@dataclass
class MatchContext:
    """Traffic context to match patterns against."""

    url: str = ""
    request_body: str = ""
    response_body: str = ""
    request_headers: dict[str, str] = field(default_factory=dict)
    response_headers: dict[str, str] = field(default_factory=dict)
    method: str = ""
    content_type: str = ""
    request_size: int = 0
    response_size: int = 0
    dst_host: str = ""
    dst_port: int = 0
    service_name: str = ""


class PatternMatcher:
    """Compiled pattern matching engine.

    Pre-compiles all regex patterns on init for fast matching.
    Thread-safe — all state is read-only after construction.
    """

    def __init__(self) -> None:
        self._rules: list[PatternRule] = []
        self._build_rules()

    @property
    def rule_count(self) -> int:
        return len(self._rules)

    def match(self, ctx: MatchContext) -> list[Detection]:
        """Run all rules against a traffic context. Returns detections."""
        detections: list[Detection] = []

        for rule in self._rules:
            matched_content = ""

            if rule.check_url and ctx.url:
                m = rule.pattern.search(ctx.url)
                if m:
                    matched_content = m.group(0)

            if not matched_content and rule.check_body and ctx.request_body:
                m = rule.pattern.search(ctx.request_body)
                if m:
                    matched_content = m.group(0)

            if not matched_content and rule.check_headers and ctx.request_headers:
                header_str = "\n".join(
                    f"{k}: {v}" for k, v in ctx.request_headers.items()
                )
                m = rule.pattern.search(header_str)
                if m:
                    matched_content = m.group(0)

            if matched_content:
                # Truncate matched content for safety (no sensitive data in logs)
                safe_content = matched_content[:120] + (
                    "..." if len(matched_content) > 120 else ""
                )
                detections.append(Detection(
                    rule_id=rule.id,
                    category=rule.category,
                    severity=rule.severity,
                    description=rule.description,
                    matched_content=safe_content,
                ))

        return detections

    def _build_rules(self) -> None:
        """Build the compiled rule set."""
        self._rules.extend(self._pii_rules())
        self._rules.extend(self._exfiltration_rules())
        self._rules.extend(self._attack_vector_rules())
        self._rules.extend(self._beacon_rules())
        self._rules.extend(self._telemetry_rules())

    def _pii_rules(self) -> list[PatternRule]:
        """PII leakage detection patterns."""
        return [
            PatternRule(
                id="PII-001",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.MEDIUM,
                description="Email address in non-email traffic",
                pattern=re.compile(
                    r"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="PII-002",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.MEDIUM,
                description="Phone number pattern detected",
                pattern=re.compile(
                    r"(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}"
                ),
            ),
            PatternRule(
                id="PII-003",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.CRITICAL,
                description="SSN-like pattern detected",
                pattern=re.compile(r"\b\d{3}-\d{2}-\d{4}\b"),
            ),
            PatternRule(
                id="PII-004",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.CRITICAL,
                description="Credit card number pattern (Luhn candidate)",
                pattern=re.compile(r"\b(?:\d{4}[-\s]?){3}\d{4}\b"),
            ),
            PatternRule(
                id="PII-005",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.HIGH,
                description="macOS serial number pattern",
                pattern=re.compile(r"\b[A-Z0-9]{10,12}\b"),
                check_url=False,  # Too many false positives in URLs
            ),
            PatternRule(
                id="PII-006",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.HIGH,
                description="Hardware UUID in request",
                pattern=re.compile(
                    r"[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="PII-007",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.MEDIUM,
                description="MAC address in non-ARP traffic",
                pattern=re.compile(
                    r"(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}"
                ),
            ),
            PatternRule(
                id="PII-008",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.MEDIUM,
                description="Geographic coordinates detected",
                pattern=re.compile(
                    r"-?\d{1,3}\.\d{4,},\s*-?\d{1,3}\.\d{4,}"
                ),
            ),
            PatternRule(
                id="PII-009",
                category=DetectionCategory.PII_LEAK,
                severity=Severity.LOW,
                description="Home directory path leaked",
                pattern=re.compile(r"/Users/[a-zA-Z0-9._-]+"),
            ),
        ]

    def _exfiltration_rules(self) -> list[PatternRule]:
        """Data exfiltration detection patterns."""
        return [
            PatternRule(
                id="EXFIL-001",
                category=DetectionCategory.EXFILTRATION,
                severity=Severity.MEDIUM,
                description="Base64-encoded data in URL parameters",
                pattern=re.compile(
                    r"[?&][a-zA-Z_]+=(?:[A-Za-z0-9+/]{40,}={0,2})"
                ),
                check_body=False,
            ),
            PatternRule(
                id="EXFIL-002",
                category=DetectionCategory.EXFILTRATION,
                severity=Severity.HIGH,
                description="Long base64 blob in request body",
                pattern=re.compile(
                    r"(?:[A-Za-z0-9+/]{100,}={0,2})"
                ),
                check_url=False,
            ),
            PatternRule(
                id="EXFIL-003",
                category=DetectionCategory.EXFILTRATION,
                severity=Severity.MEDIUM,
                description="File path reference in request body",
                pattern=re.compile(
                    r"(?:/[a-zA-Z0-9._-]+){3,}"
                ),
                check_url=False,
            ),
        ]

    def _attack_vector_rules(self) -> list[PatternRule]:
        """Attack vector patterns (Cloudflare WAF-style)."""
        return [
            PatternRule(
                id="ATK-001",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.HIGH,
                description="SQL injection keywords detected",
                pattern=re.compile(
                    r"(?:UNION\s+SELECT|DROP\s+TABLE|INSERT\s+INTO|DELETE\s+FROM|"
                    r"UPDATE\s+\w+\s+SET|OR\s+1\s*=\s*1|AND\s+1\s*=\s*1)",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="ATK-002",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.HIGH,
                description="XSS payload detected",
                pattern=re.compile(
                    r"<script[^>]*>|javascript:|on(?:error|load|click|mouseover)\s*=",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="ATK-003",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.HIGH,
                description="Path traversal attempt",
                pattern=re.compile(r"(?:\.\./){2,}"),
            ),
            PatternRule(
                id="ATK-004",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.CRITICAL,
                description="Command injection metacharacters",
                pattern=re.compile(
                    r"[;&|`$]\s*(?:cat|ls|id|whoami|curl|wget|nc|bash|sh|python|perl)\b",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="ATK-005",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.CRITICAL,
                description="Log4Shell JNDI lookup pattern",
                pattern=re.compile(
                    r"\$\{jndi:(?:ldap|rmi|dns)://",
                    re.IGNORECASE,
                ),
            ),
            PatternRule(
                id="ATK-006",
                category=DetectionCategory.ATTACK_VECTOR,
                severity=Severity.HIGH,
                description="SSRF attempt — internal IP in parameter",
                pattern=re.compile(
                    r"(?:127\.0\.0\.1|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|"
                    r"172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}|"
                    r"192\.168\.\d{1,3}\.\d{1,3}|localhost)"
                ),
                check_body=False,
            ),
        ]

    def _beacon_rules(self) -> list[PatternRule]:
        """Beacon and C2 communication patterns."""
        return [
            PatternRule(
                id="BEACON-001",
                category=DetectionCategory.BEACON,
                severity=Severity.MEDIUM,
                description="Suspicious user-agent string",
                pattern=re.compile(
                    r"(?:curl/|wget/|python-requests|Go-http-client|"
                    r"Java/\d|libwww-perl)",
                    re.IGNORECASE,
                ),
                check_url=False,
                check_body=False,
                check_headers=True,
            ),
        ]

    def _telemetry_rules(self) -> list[PatternRule]:
        """Known telemetry endpoint patterns."""
        return [
            PatternRule(
                id="TELEM-001",
                category=DetectionCategory.TELEMETRY,
                severity=Severity.LOW,
                description="Known analytics endpoint",
                pattern=re.compile(
                    r"(?:google-analytics\.com|googletagmanager\.com|"
                    r"facebook\.com/tr|mixpanel\.com|amplitude\.com|"
                    r"segment\.(?:com|io)|hotjar\.com|fullstory\.com)",
                    re.IGNORECASE,
                ),
                check_body=False,
                check_headers=False,
            ),
            PatternRule(
                id="TELEM-002",
                category=DetectionCategory.TELEMETRY,
                severity=Severity.LOW,
                description="Apple telemetry endpoint",
                pattern=re.compile(
                    r"(?:diagnostics\.apple\.com|xp\.apple\.com|"
                    r"metrics\.apple\.com|iadsdk\.apple\.com|"
                    r"pancake\.apple\.com|smoot\.apple\.com)",
                    re.IGNORECASE,
                ),
                check_body=False,
                check_headers=False,
            ),
            PatternRule(
                id="TELEM-003",
                category=DetectionCategory.TELEMETRY,
                severity=Severity.LOW,
                description="Crash reporting SDK endpoint",
                pattern=re.compile(
                    r"(?:sentry\.io|crashlytics\.com|bugsnag\.com|"
                    r"rollbar\.com|raygun\.com)",
                    re.IGNORECASE,
                ),
                check_body=False,
                check_headers=False,
            ),
        ]
