# Tasks

Source of truth for all work items.

## Phase 0: Infrastructure Baseline [COMPLETE]

- [x] Initialize git repository
- [x] Create INFRASTRUCTURE.md with current system state
- [x] Create project structure (initial Python)
- [x] Create CLAUDE.md
- [x] Create CHANGELOG.md
- [x] Create initial runbooks
- [x] Set up Python project (pyproject.toml, pytest, ruff, mypy)
- [x] Verify toolchain: tests pass, lint clean, types clean
- [x] Study MacGuts architecture for UI patterns
- [x] Validate Apple Intelligence API (FoundationModels available, needs enabling)
- [x] Validate mitmproxy 12.x installed
- [x] Research local LLM options (Gemma 3 4B, Phi-4 Mini, Llama 3.2 3B, Qwen3 8B)

## Architecture Decision: Hybrid Swift + Python

**Decision**: SwiftUI native app (following MacGuts patterns) + Python mitmproxy daemon backend

- **SwiftUI App**: GUI, firewall management, service database, outcome buttons
- **Python Daemon**: mitmproxy addons, traffic analysis pipeline, pattern matching
- **Swift CLI Tool**: Apple Intelligence classifier (FoundationModels framework)
- **Ollama** (optional): Local LLM fallback for traffic classification
- Communication: Unix socket / JSON-RPC between Swift app and Python daemon

## Capability Inventory (Revised)

| # | Capability | Priority | Layer | Dependencies | Est. Sessions |
|---|-----------|----------|-------|-------------|---------------|
| 1 | Apple Service Database | P0 | Swift | None | 2-3 |
| 2 | PF Manager | P0 | Swift | None | 2-3 |
| 3 | ALF Manager | P0 | Swift | None | 1-2 |
| 4 | Outcome Engine | P0 | Swift | Service DB, PF, ALF | 2-3 |
| 5 | Telemetry Blocker | P0 | Swift+PF | Service DB, PF | 1-2 |
| 6 | SwiftUI App Shell | P0 | Swift | MacGuts patterns | 2-3 |
| 7 | MITM Proxy Daemon | P0 | Python | mitmproxy | 3-4 |
| 8 | Pattern Matcher | P0 | Python | MITM Proxy | 2-3 |
| 9 | One-Off Packet Detector | P1 | Python | MITM Proxy | 2 |
| 10 | AI Analyzer (Apple Intelligence) | P1 | Swift | FoundationModels | 2-3 |
| 11 | AI Analyzer (Ollama fallback) | P1 | Python | Ollama | 1-2 |
| 12 | Traffic Dashboard | P1 | Swift | MITM Proxy, Patterns | 2-3 |
| 13 | Hardening Profiles | P1 | Swift | PF, ALF, Service DB | 1-2 |
| 14 | User-Intent Detector | P2 | Swift | NSWorkspace, processes | 2-3 |
| 15 | Drift Monitor | P2 | Swift | PF, ALF | 1-2 |
| 16 | Alerting | P2 | Swift | Monitor, UserNotifications | 1 |

### Build Order

**Phase 1: Foundation (Swift App + Service DB)**
1. SwiftUI App Shell (MacGuts-style MVVM, design system)
2. Apple Service Database (YAML -> Swift models, categories)
3. PF Manager (pfctl wrapper, actor service)
4. ALF Manager (socketfilterfw wrapper)

**Phase 2: Outcomes + Blocking**
5. Outcome Engine (compound actions as single buttons)
6. Telemetry Blocker (service DB -> PF/ALF rules)

**Phase 3: Deep Inspection**
7. MITM Proxy Daemon (mitmproxy + addon pipeline)
8. Pattern Matcher (PII, telemetry signatures, known exfil patterns)
9. Proxy <-> App communication (Unix socket / JSON-RPC)

**Phase 4: Intelligence**
10. AI Analyzer — Apple Intelligence (FoundationModels)
11. AI Analyzer — Ollama fallback (Gemma 3 4B or Phi-4 Mini)
12. One-Off Packet Detector (frequency/anomaly analysis)
13. Traffic Dashboard (live traffic view with service attribution)

**Phase 5: Polish**
14. Hardening Profiles (minimal / standard / paranoid)
15. User-Intent Detector
16. Drift Monitor + Alerting

## Lunation 1 (Current)

- [ ] **SwiftUI App Shell** — Build 1-4
  - [ ] Create Swift Package with macOS 15+ target
  - [ ] Port MacGuts design system (DS namespace, DesignSystem.swift)
  - [ ] Implement NavigationSplitView with icon sidebar
  - [ ] Create animated dashboard placeholder
  - [ ] Command palette skeleton
  - [ ] Verify build
- [ ] **Apple Service Database** — Build 1-4
  - [ ] Finalize YAML schema for service definitions
  - [ ] Catalog 30+ core macOS services with network needs
  - [ ] Swift service loader (reads YAML, produces typed models)
  - [ ] Category filtering: essential / telemetry / optional / user-app
  - [ ] Service browser view with search and category filters
- [ ] **PF Manager** — Build 1-2
  - [ ] Actor-based PfctlService (extend MacGuts pattern)
  - [ ] Parse rules, states, info from pfctl output
  - [ ] FirewallPreset outcomes (reuse + extend MacGuts presets)

## Local LLM Options for Traffic Analysis

| Model | Params | Disk | RAM | Speed | Quality | Notes |
|-------|--------|------|-----|-------|---------|-------|
| Llama 3.2 3B | 3B | ~2 GB | 8 GB | Fast | Good | Smallest viable |
| Gemma 3 4B | 4B | ~3 GB | 8 GB | Fast | Better | Best balance |
| Phi-4 Mini | ~4B | ~2.5 GB | 8 GB | Fast | Good | Strong reasoning |
| Qwen3 8B | 8B | ~5 GB | 12 GB | Medium | Best | If RAM allows |
| Apple Intelligence | ? | Built-in | Built-in | Fast | Good | Free, needs enabling |

**Recommendation**: Ship with Gemma 3 4B as default Ollama model. Apple Intelligence as primary when available. Pattern matching as always-available fallback.
