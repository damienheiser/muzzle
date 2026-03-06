# Architecture

## System Overview

mfwa is a unified macOS firewall + traffic intelligence tool. It integrates PF, ALF, and a MITM inspection proxy with on-device AI analysis to give complete visibility and control over what leaves your Mac.

```
+---------------------------------------------------------------+
|              mfwa — SwiftUI Native App (macOS 15+)            |
|         (MacGuts design system, animated, outcome buttons)    |
+---------------------------------------------------------------+
|                    Unified Rule Engine                         |
|  +----------------------------------------------------------+ |
|  |              Apple Service Database                       | |
|  |  (paths, purposes, network needs, categories)             | |
|  +----------------------------------------------------------+ |
|  +------------------------+ +-------------------------------+ |
|  |   PF Manager           | |   ALF Manager                 | |
|  |   (pfctl wrapper)      | |   (socketfilterfw wrapper)    | |
|  +------------------------+ +-------------------------------+ |
|  +----------------------------------------------------------+ |
|  |        MITM Proxy (mitmproxy engine)                      | |
|  |  +--------------------+ +-------------------------------+ | |
|  |  | Pattern Matcher    | | Exfiltration Analyzer         | | |
|  |  | (regex, signatures,| | (Apple Intelligence when      | | |
|  |  |  known telemetry)  | |  available, pattern fallback) | | |
|  |  +--------------------+ +-------------------------------+ | |
|  |  +--------------------+ +-------------------------------+ | |
|  |  | One-Off Detector   | | Packet Logger                 | | |
|  |  | (anomaly/frequency | | (structured capture with      | | |
|  |  |  analysis)         | |  service attribution)         | | |
|  |  +--------------------+ +-------------------------------+ | |
|  +----------------------------------------------------------+ |
|  +----------------------------------------------------------+ |
|  |    Intent Detector + Telemetry Blocker + Monitor          | |
|  +----------------------------------------------------------+ |
+---------------------------------------------------------------+
|  macOS Kernel: PF + ALF + Network Extension (transparent)     |
+---------------------------------------------------------------+
```

## Key Design Decisions

### 1. Service-First Architecture
Everything flows from the Apple Service Database. Rather than managing raw firewall rules, users manage *services* — each service knows its binary paths, what network access it needs, and whether it's essential, telemetry, or optional.

### 2. Dual-Layer Firewall Integration
PF handles network-level filtering (ports, protocols, destinations). ALF handles application-level filtering (which binaries can listen/connect). mfwa coordinates both to prevent conflicts and gaps.

### 3. MITM Proxy for Deep Inspection
A transparent MITM proxy (powered by mitmproxy 12.x) intercepts TLS traffic for inspection. This enables:
- **Content-level pattern matching**: Detect PII, device identifiers, telemetry payloads
- **One-off packet detection**: Flag connections that happen once (likely beacons/exfiltration)
- **AI-powered analysis**: On-device Apple Intelligence classifies traffic intent
- **Service attribution**: Every intercepted request is tagged to its originating service

### 4. Tiered Analysis Engine
Traffic analysis uses a tiered approach:
1. **Fast path**: Known service + known destination = skip deep inspection
2. **Pattern match**: Regex/signature matching against known telemetry patterns, PII patterns (UUIDs, serial numbers, email, location)
3. **Anomaly detection**: Statistical analysis — one-off connections, unusual timing, new destinations for known services
4. **AI classification**: Tiered on-device LLM analysis:
   - **Apple Intelligence** (FoundationModels) — free, built-in, fastest (requires enabling)
   - **Ollama local LLM** (Gemma 3 4B / Phi-4 Mini / Llama 3.2 3B) — fallback, ~2-3GB
   - Classifies ambiguous traffic as BENIGN / TELEMETRY / SUSPICIOUS / EXFILTRATION

### 5. No Popups — Smart Defaults
Unlike Vallum, mfwa doesn't prompt on every connection. It ships with a curated service database and pattern library. Unknown activity goes to a log/dashboard, not a modal dialog.

### 6. Telemetry Categories
Services are tagged:
- **essential** — Required for macOS to function (DNS, DHCP, auth, updates)
- **telemetry** — Apple diagnostics, analytics, Siri suggestions (blocked by default)
- **optional** — iCloud, App Store, Maps, etc. (user choice)
- **user-app** — Third-party applications (managed individually)
- **unknown** — Not in database (policy-controlled)

### 7. Rule Provenance
Every firewall rule traces back to either a service definition or a user-created custom rule. No orphan rules.

## Data Flow

```
Network Traffic
      |
      v
[MITM Proxy] ──> [Pattern Matcher] ──> known telemetry? ──> LOG + BLOCK
      |                                        |
      |                                  unknown pattern
      |                                        |
      |                                        v
      |                              [One-Off Detector]
      |                                        |
      |                               frequent?  one-off?
      |                                  |           |
      |                                  v           v
      |                                LOG      [AI Analyzer]
      |                                              |
      |                                    BENIGN / SUSPICIOUS
      |                                       |          |
      |                                      LOG      ALERT + LOG
      v
[Service DB Lookup] ──> attribute to service ──> tag in logs
      |
      v
[PF/ALF Rule Engine] ──> enforce policy per profile
      |
      v
[Monitor] ──> drift detection ──> alert on state changes
```

## Proxy Architecture

### Transparent Interception
mitmproxy runs in transparent mode. PF redirect rules route traffic through the proxy without requiring per-app proxy configuration.

### TLS Inspection
A local CA certificate is generated on first run and must be trusted in the system keychain. This enables inspection of TLS traffic for content analysis. Services marked as `tls_passthrough: true` in the service DB bypass inspection (e.g., banking, healthcare).

### Addon Pipeline
mitmproxy addons (Python scripts) form the analysis pipeline:
1. `service_tagger.py` — attribute request to a service from the DB
2. `pattern_matcher.py` — regex/signature matching
3. `oneoff_detector.py` — frequency analysis and anomaly flagging
4. `ai_analyzer.py` — Apple Intelligence classification (with fallback)
5. `packet_logger.py` — structured logging with all metadata

### Performance
- Fast-path bypass for known-safe essential services
- Pattern matching uses compiled regex sets
- AI analysis only invoked for ambiguous traffic (not every packet)
- Async pipeline — analysis doesn't block traffic flow

## GUI Architecture — "Outcome Buttons"

Following MacGuts design patterns. The key innovation: users don't manage individual firewall rules. They press **outcome buttons** that execute compound multi-step operations.

### Outcome Examples (hundreds planned)

**Security Outcomes**
- "Block All Telemetry" — blocks 20+ known telemetry services via PF + ALF
- "Paranoid Mode" — block everything except DNS + web browsing
- "Lock Down Now" — emergency: stealth mode + block all + kill connections
- "Privacy Mode" — block telemetry + optional services, keep essential

**Network Outcomes**
- "Development Mode" — open dev ports, allow localhost
- "Gaming Mode" — optimize for low-latency gaming traffic
- "SSH Only" — block everything except SSH
- "Local Network Only" — no internet, only LAN

**Inspection Outcomes**
- "Watch This App" — MITM proxy targeting a specific application
- "What's Phoning Home?" — show all background connections with service labels
- "Audit Mode" — log everything, block nothing, generate report
- "Find the Leak" — AI-powered analysis of all outbound traffic for PII

**Service Outcomes**
- "Allow iCloud Only" — block everything except iCloud services
- "Allow Updates Only" — only Apple software update endpoints
- "Kill Siri" — block all Siri/assistant network calls

### Outcome Data Model
```swift
struct Outcome: Identifiable {
    let id: UUID
    let name: String           // "Block All Telemetry"
    let icon: String           // SF Symbol
    let description: String    // Human-readable explanation
    let category: OutcomeCategory
    let riskLevel: RiskLevel
    let steps: [OutcomeStep]   // Ordered list of atomic operations
    let isReversible: Bool
    let warning: String?
}

enum OutcomeStep {
    case pfRule(action: PFAction, rule: String)
    case alfRule(app: String, action: ALFAction)
    case proxyConfig(mode: ProxyMode)
    case systemSetting(key: String, value: Any)
    case compound([OutcomeStep])
}
```

## Technology Choices

| Choice | Rationale |
|--------|-----------|
| SwiftUI (macOS 15+) | Native, animated, MacGuts design patterns |
| Swift MVVM + Actors | Same architecture as MacGuts, proven pattern |
| Python 3.14 + mitmproxy 12.x | Best MITM proxy, Python-scriptable addons |
| Apple Intelligence (FoundationModels) | Free on-device LLM, private |
| Ollama (Gemma 3 4B) | Local LLM fallback, ~3GB, runs on 8GB RAM |
| YAML | Human-readable service/profile definitions |
| Unix socket + JSON-RPC | IPC between Swift app and Python daemon |
| subprocess for pfctl/socketfilterfw | Direct system tool invocation |

## ADR Log

| # | Decision | Date |
|---|----------|------|
| ADR-001 | Use mitmproxy as MITM engine (not custom) | 2026-03-06 |
| ADR-002 | Tiered analysis: pattern match -> anomaly -> AI | 2026-03-06 |
| ADR-003 | SwiftUI native app following MacGuts patterns | 2026-03-06 |
| ADR-004 | TLS passthrough list for sensitive services | 2026-03-06 |
| ADR-005 | Outcome buttons as primary UI paradigm (not individual rules) | 2026-03-06 |
| ADR-006 | Hybrid Swift+Python: Swift for GUI/firewall, Python for MITM | 2026-03-06 |
| ADR-007 | Triple AI tier: Apple Intelligence -> Ollama -> Pattern matching | 2026-03-06 |
