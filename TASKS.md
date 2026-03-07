# Tasks

Source of truth for all work items.

## Phase 0: Infrastructure Baseline [COMPLETE]

- [x] Initialize git repository
- [x] Create INFRASTRUCTURE.md with current system state
- [x] Create project structure (initial Python)
- [x] Create CLAUDE.md, CHANGELOG.md, runbooks
- [x] Set up Python 3.14 toolchain (pytest, ruff, mypy — all passing)
- [x] Study MacGuts architecture for UI patterns
- [x] Validate Apple Intelligence API (FoundationModels available)
- [x] Validate mitmproxy 12.x installed
- [x] Research local LLM options
- [x] Create 119 outcome presets across 12 categories
- [x] Design notification/ask system (4-tier, auto-block, batch grouping)
- [x] Design WAF-like continuous monitor (exfiltration, PII, attack vectors, beacons)
- [x] Design location profiles (place-aware auto-switching with static/DHCP per location)
- [x] Full outcome schema with options, parameters, conditionals, composites
- [x] VPN tooling design (ZeroTier, WireGuard, Tailscale, OpenVPN + controllers)
- [x] Network ad blocker architecture (DNS-level + HTTP proxy blocking, Bloom filter)
- [x] Custom block page (light/dark, unblock controls, stats, noscript fallback)
- [x] Blocklist sources config (13 public lists, ~500K domains)
- [x] Browser extensions — shared core (API client, popup, background worker, content script)
- [x] Browser extensions — Chrome/Firefox manifests (Manifest V3)
- [x] Browser extensions — Safari build guide
- [x] Ad blocker outcome presets (8 presets: enable/disable, conservative/aggressive, malware-only, social block)

## Capability Inventory (Final)

| # | Capability | Priority | Layer | Status |
|---|-----------|----------|-------|--------|
| 1 | Apple Service Database | P0 | Swift+YAML | **DONE** — 31 services, loader, browser |
| 2 | PF Manager | P0 | Swift | **DONE** — full actor service |
| 3 | ALF Manager | P0 | Swift | **DONE** — full actor service |
| 4 | Outcome Engine | P0 | Swift | **DONE** — engine, execution, rollback |
| 5 | Telemetry Blocker | P0 | Swift+PF | **DONE** — quick-execute, status tracking |
| 6 | SwiftUI App Shell | P0 | Swift | **DONE** — MVVM, design system, 13 views |
| 7 | Notification/Ask System | P0 | Swift | **DONE** — 4-tier, auto-block, banners |
| 8 | MITM Proxy Daemon | P0 | Python | **DONE** — addon pipeline, daemon, IPC |
| 9 | Pattern Matcher | P0 | Python | **DONE** — 22 rules, 5 categories, 41 tests |
| 10 | WAF Continuous Monitor | P1 | Python | Architecture done |
| 11 | One-Off Packet Detector | P1 | Python | Architecture done |
| 12 | AI Analyzer (Apple Intelligence) | P1 | Swift | API validated |
| 13 | AI Analyzer (Ollama) | P1 | Python | Models identified |
| 14 | Traffic Dashboard | P1 | Swift | Not started |
| 15 | VPN Manager | P1 | Swift | 18 outcomes defined |
| 16 | Location Profiles | P1 | Swift | Architecture done |
| 17 | Hardening Profiles | P2 | Swift | Covered by outcomes |
| 18 | User-Intent Detector | P2 | Swift | Not started |
| 19 | Drift Monitor | P2 | Swift | Not started |
| 20 | Alerting | P2 | Swift | Not started |
| 21 | Atomic Rule Editor | P0 | Swift | **DONE** — builder, preview, dry-run, apply |
| 22 | Network Ad Blocker | P1 | Python+Swift | Architecture done, block page + lists done |
| 23 | Browser Extensions | P1 | JS | Shared core + Chrome/Firefox/Safari done |

### Build Order

**Phase 1: Foundation**
1. SwiftUI App Shell (MacGuts MVVM, design system, sidebar)
2. Apple Service Database (YAML loader, Swift models, 30+ services)
3. PF Manager (pfctl actor service)
4. ALF Manager (socketfilterfw actor service)

**Phase 2: Core UX**
5. Outcome Engine (load YAML outcomes, execute step sequences)
6. Notification/Ask System (banner notifications, auto-block timer)
7. Atomic Rule Editor (full PF/ALF rule builder UI)
8. Telemetry Blocker (wire up outcomes to engines)

**Phase 3: Deep Inspection**
9. MITM Proxy Daemon (mitmproxy addon pipeline)
10. Pattern Matcher (WAF rules, PII detection, attack vectors)
11. Proxy <-> App IPC (Unix socket, JSON-RPC)

**Phase 4: Intelligence**
12. AI Analyzer — Apple Intelligence
13. AI Analyzer — Ollama fallback
14. One-Off Packet Detector
15. WAF Continuous Monitor
16. Traffic Dashboard

**Phase 5: Place-Aware + Network**
17. Location Profiles (Wi-Fi/BT/gateway fingerprinting)
18. Auto-detect location and switch profiles
19. Static IP / DHCP per place
20. VPN Manager (auto-connect per place)
21. Network Ad Blocker (DNS blocking daemon, Bloom filter, list updater)
22. Browser Extensions (package + distribute shared core)

**Phase 6: Polish**
23. Hardening Profiles
24. User-Intent Detector
25. Drift Monitor + Alerting

## Lunation 1 — COMPLETE

- [x] **SwiftUI App Shell**
  - [x] Create Swift Package (macOS 15+, swift-tools-version 6.0, Yams dependency)
  - [x] Port MacGuts design system (DS namespace — Fonts, Icons, Spacing, Card, Sidebar, Colors)
  - [x] IconSidebar (collapsible, 5 categories, status indicators)
  - [x] ContentView with detail view routing
  - [x] Command palette (Cmd+K, search/filter, keyboard navigation)
  - [x] StatusBarView (PF/ALF state, rule counts, service/outcome counts)
  - [x] ToastView (success/error notifications)
  - [x] DashboardView (status cards, ALF details, quick actions)
  - [x] Outcome card grid (category grouping, risk badges, detail sheet)
  - [x] PlaceholderView for future sections
  - [x] Constants, Extensions
- [x] **Apple Service Database**
  - [x] Expand to 31 services (8 essential, 7 telemetry, 16 optional)
  - [x] Swift YAML loader (ServiceDatabase actor, Yams decoder)
  - [x] Service browser view (list + detail, category filter, search, port/destination display)
- [x] **PF + ALF Managers**
  - [x] PfctlService actor (getState, getRules, getAnchors, getAnchorRules, getActiveConnections, getTrafficStats, enable/disable, dryRun, loadAnchorRules, flushAnchorRules)
  - [x] ALFService actor (getState, getAppRules, enable/disable, setStealthMode, setBlockAll, allowApp/blockApp/removeApp)
  - [x] Full PF rule parser (action, direction, proto, from, to, port)
  - [x] ALF app list parser (path extraction, allow/block status)
  - [x] Connection state parser
  - [x] Traffic stats parser
  - [x] PFRulesView (table with filter, enable/disable toggle)
  - [x] ALFRulesView (table with stealth mode display, filter)
  - [x] ConnectionsView (live table with auto-refresh, traffic stats, state coloring)
- [x] **Models**
  - [x] Outcome model (Codable from YAML, options, parameters, steps, DynamicCodingKey)
  - [x] AppleService model (Codable, network requirements, ports, destinations)
  - [x] FirewallRule, FirewallState, FirewallStats, ALFState, ALFAppRule
  - [x] ActiveConnection, TrafficStats, CommandResult
  - [x] SidebarItem + SidebarCategory (5 categories, 12 items)
- [x] **ViewModels**
  - [x] AppViewModel (central state, firewall refresh, data loading)
  - [x] FirewallViewModel (PF + ALF state, enable/disable actions)
  - [x] OutcomeViewModel (load, filter, category grouping)
  - [x] ServiceViewModel (load, filter, category grouping)
- [x] **Services**
  - [x] ShellExecutor actor (execute, executeWithPrivileges, Swift 6 strict concurrency)
  - [x] OutcomeLoader actor (YAML directory scan, search, category grouping)
- [x] Outcome execution engine (wired in Lunation 2)

## Lunation 2 — COMPLETE

- [x] **Outcome Engine**
  - [x] ExecutionContext (template resolution, conditional evaluation)
  - [x] ExecutionResult / StepResult / ExecutionRecord types
  - [x] OutcomeEngine actor (pf_rule, pf_block_destinations, pf_allow_destinations, alf_block, alf_allow, alf_setting, shell steps)
  - [x] Batch PF rule application with dry-run validation
  - [x] Conditional step evaluation from option values
  - [x] ALF service name → binary path resolution via ServiceDatabase
  - [x] Execution history and rollback support
  - [x] OutcomeExecutionViewModel (prepare → confirm → execute → result flow)
  - [x] OutcomeExecutionView (options/parameters config, steps preview, live results, undo)
  - [x] Wire OutcomeBrowserView to launch OutcomeExecutionView
- [x] **Notification/Ask System**
  - [x] NotificationManager (@MainActor, 4-tier routing: silent/banner/inline/modal)
  - [x] Policy-based routing (open → silent, ask+low → banner, ask+medium → inline, restricted/critical → modal)
  - [x] Auto-block timer (15s default countdown)
  - [x] Decision memory (remember user choices for repeated scenarios)
  - [x] macOS UNUserNotificationCenter integration
  - [x] NotificationBannerView (countdown ring, allow/block/dismiss buttons)
  - [x] NotificationOverlay (stacked banners at top of app)
  - [x] Wired into ContentView ZStack
- [x] **Atomic Rule Editor**
  - [x] AtomicPFRule model (generates ruleString from builder fields)
  - [x] PFAction/PFDirection/PFProtocol enums
  - [x] AtomicRuleEditorView (HSplitView: builder form + session rules list)
  - [x] Live rule preview with text selection
  - [x] Dry-run validation against pfctl
  - [x] Apply to anchor with cumulative session rules
  - [x] Added ruleEditor sidebar item with routing
- [x] **Telemetry Blocker**
  - [x] TelemetryViewModel (load telemetry outcomes, quick-execute, rollback, status tracking)
  - [x] TelemetryBlockerView (Apple + third-party sections, one-click block/remove, status banner)
  - [x] Quick-execute with default options for simple outcomes
  - [x] Customize button linking to OutcomeExecutionView for outcomes with options
  - [x] Active block counter and per-outcome applied status
  - [x] Added telemetry sidebar item with routing

## Lunation 3 — COMPLETE

- [x] **Traffic Logging System**
  - [x] TrafficEntry/Detection data models with full serialization
  - [x] TrafficRingBuffer (thread-safe, fixed-capacity circular buffer, 10K default)
  - [x] Query engine (filter by time, service, severity, blocked, detections)
  - [x] Listener callbacks for real-time streaming
  - [x] RemoteForwarder (background HTTP POST, batching, retry, auth token, TLS toggle)
  - [x] Severity-based filtering for remote forwarding (only forward HIGH+ etc.)
- [x] **Pattern Matcher**
  - [x] 22 compiled regex rules across 5 categories
  - [x] PII leak detection (email, phone, SSN, credit card, serial, UUID, MAC, coords, home dir)
  - [x] Exfiltration detection (base64 in URL/body, file paths)
  - [x] Attack vector detection (SQLi, XSS, path traversal, command injection, Log4Shell, SSRF)
  - [x] Beacon detection (suspicious user-agents)
  - [x] Telemetry endpoint detection (Google, Apple, crash reporting SDKs)
- [x] **MITM Proxy Daemon**
  - [x] mitmproxy addon pipeline (ServiceTagger → PatternInspector → TrafficLogger)
  - [x] ServiceTaggerDB (loads service YAML, exact + wildcard hostname matching)
  - [x] ProxyDaemon orchestrator (mitmproxy subprocess, ring buffer, IPC server)
  - [x] Real-time detection alert streaming to Swift clients
  - [x] CLI entry point with remote logging config options
- [x] **Proxy ↔ App IPC**
  - [x] JSON-RPC 2.0 protocol with NDJSON framing
  - [x] IPCServer (async Unix socket, multi-client, method registration)
  - [x] 10 RPC methods (proxy.status/start/stop, traffic.recent/query/stats/detections, logging.configure/status)
  - [x] Bidirectional notifications (traffic.entry, detection.alert)
  - [x] Swift ProxyIPCClient actor (Unix socket, call/notify, notification handlers)
  - [x] TrafficLogEntry/TrafficDetection/TrafficSeverity Swift models
- [x] **Tests**
  - [x] 41 Python tests (ring buffer: 9, pattern matcher: 20, IPC protocol: 12)
  - [x] All passing, ruff lint clean

## Lunation 4 — COMPLETE

- [x] **AI Analyzer**
  - [x] AIAnalyzerViewModel (Apple Intelligence + Ollama dual-engine)
  - [x] Ollama REST API integration (generate endpoint, structured prompt/response)
  - [x] Apple Intelligence stub (FoundationModels canImport guard, structured fallback)
  - [x] Risk scoring, recommendation generation, tag extraction
  - [x] AIAnalyzerView (analysis cards, config sidebar, engine selection)
- [x] **One-Off Packet Detector** (Python)
  - [x] PacketDetector class with deep analysis
  - [x] 5 heuristic rules (large payload, unusual method, missing UA, high entropy, response ratio)
  - [x] Risk scoring with category diversity and volume bonuses
  - [x] Content fingerprinting for dedup
  - [x] Batch analysis support
- [x] **WAF Continuous Monitor** (Python)
  - [x] WAFMonitor attaches to ring buffer as listener
  - [x] Rolling window threat scoring with rate-based anomaly detection
  - [x] Auto-block recommendations (monitor/alert/block thresholds)
  - [x] Alert aggregation, deduplication, callback system
  - [x] ThreatEvent model with serialization
- [x] **Traffic Dashboard**
  - [x] TrafficDashboardViewModel (IPC streaming, auto-refresh, filters)
  - [x] TrafficDashboardView (real-time table, stats pills, detection sidebar, top hosts)
  - [x] Filter bar (search, detections-only, blocked-only)
  - [x] Disconnected state with daemon start instructions
- [x] **Logs View**
  - [x] LogsView (monospaced log viewer, severity filtering, auto-scroll)
  - [x] Search, level filter (all/detections/blocked/errors)
- [x] **Tests**
  - [x] 67 Python tests total (bloom: 6, WAF: 6, packet detector: 10, + previous 45)
  - [x] All passing, ruff lint clean

## Lunation 5 — COMPLETE

- [x] **Location Profiles**
  - [x] LocationProfile model (SSID/BSSID/gateway fingerprint, DHCP/static, security settings)
  - [x] LocationViewModel (CoreWLAN detection, auto-match, gateway MAC via arp)
  - [x] LocationProfilesView (profile cards, add/edit sheets, activation, badges)
  - [x] ProfileEditorSheet (full form with network fingerprint, IP config, security sections)
  - [x] 3 built-in profiles: Home, Office, Public Wi-Fi
- [x] **VPN Manager**
  - [x] VPNProfile model (WireGuard, Tailscale, ZeroTier, OpenVPN)
  - [x] VPNViewModel (auto-detect installed VPNs, connect/disconnect via shell)
  - [x] VPNManagerView (detection, connection cards, status indicators)
- [x] **Network Ad Blocker**
  - [x] BloomFilter (SHA-256 double hashing, optimal size/hash calculation, ~600KB for 500K domains)
  - [x] BlocklistManager (10 sources, hosts/domains/adblock format parsers, cache, whitelist)
  - [x] DNSBlockingServer (UDP proxy, NXDOMAIN for blocked, upstream forwarding)
  - [x] AdBlockerView (source management, whitelist, stats, block page info)
- [x] **Browser Extensions** — shared core already complete from Phase 0

## Lunation 6 — COMPLETE

- [x] **Settings**
  - [x] SettingsView (proxy, notifications, AI, DNS, general settings via @AppStorage)
- [x] **Drift Monitor**
  - [x] DriftMonitorView (monitored components, drift event cards, restore/acknowledge)
  - [x] DriftEvent model with severity levels
- [x] **All Views Wired**
  - [x] AI Analyzer + Drift Monitor added to sidebar (intelligence category)
  - [x] All PlaceholderViews replaced with real implementations
  - [x] 16 sidebar items across 5 categories, all routed
