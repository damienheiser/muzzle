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
| 1 | Apple Service Database | P0 | Swift+YAML | Schema done, 5 seeds |
| 2 | PF Manager | P0 | Swift | Not started |
| 3 | ALF Manager | P0 | Swift | Not started |
| 4 | Outcome Engine | P0 | Swift | 119 presets defined |
| 5 | Telemetry Blocker | P0 | Swift+PF | 20 outcomes defined |
| 6 | SwiftUI App Shell | P0 | Swift | Not started |
| 7 | Notification/Ask System | P0 | Swift | Architecture done |
| 8 | MITM Proxy Daemon | P0 | Python | Not started |
| 9 | Pattern Matcher | P0 | Python | WAF rules designed |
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
| 21 | Atomic Rule Editor | P0 | Swift | Schema done |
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

## Lunation 1 — Ready to Build

- [ ] **SwiftUI App Shell**
  - [ ] Create Swift Package (macOS 15+)
  - [ ] Port MacGuts design system (DS namespace)
  - [ ] NavigationSplitView + icon sidebar
  - [ ] Command palette skeleton
  - [ ] Outcome card grid view
  - [ ] Status bar with firewall state
- [ ] **Apple Service Database**
  - [ ] Expand to 30+ services (full macOS daemon catalog)
  - [ ] Swift YAML loader
  - [ ] Service browser view with category filters
- [ ] **PF + ALF Managers**
  - [ ] Actor-based services (follow MacGuts PfctlService pattern)
  - [ ] Parse rules, states, info
  - [ ] Outcome execution engine (run outcome steps)
