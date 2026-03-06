# CLAUDE.md

<!-- HEM Profile: it-ops -->

## Purpose

**mfwa** (macOS Firewall Automation) — a native macOS firewall + traffic intelligence app replacing Murus and Vallum. Beautiful SwiftUI GUI following MacGuts design patterns, with a Python mitmproxy daemon for deep traffic inspection and on-device AI for exfiltration detection.

### Core Principles
- **Outcome buttons, not atomic calls** — "Block All Telemetry" as one button, not 50 rules
- **Service intelligence** — curated database of every macOS service, its purpose, and network needs
- **No popups** — smart defaults with a dashboard, not Vallum-style modal hell
- **On-device AI** — Apple Intelligence + Ollama for traffic classification, nothing leaves the Mac
- **Dual-layer firewall** — unified PF + ALF management in one tool

## Sibling Project: MacGuts

MacGuts (`Systems Operations/MacGuts/`) is the design reference. mfwa follows:
- Same MVVM + actor service architecture
- Same design system (`DS` namespace)
- Same NavigationSplitView + icon sidebar pattern
- Same command preview bar, confirmation dialogs, risk levels
- Same non-sandboxed, zero-dependency philosophy

## Rules of Engagement

- Quality: Correctness > Security > Simplicity > Maintainability > Performance
- NEVER commit network specifics (IPs, ports, rules with real addresses) to git
- All rule changes require documented purpose and rollback plan
- Test PF rule changes with `pfctl -n` (dry-run) before applying
- Swift code follows MacGuts conventions (actors for services, @MainActor ViewModels)
- Python code requires type hints and docstrings

## Architecture

### Swift (GUI + Firewall Management)
```
MFWApp/
  App/           — @main entry point, window/menu config
  Models/        — Service definitions, firewall rules, outcomes, traffic events
  ViewModels/    — @MainActor ObservableObject per module
  Views/         — SwiftUI views, NavigationSplitView, outcome cards
  Services/      — Actor-isolated: PfctlService, ALFService, ServiceDB, ProxyClient
  Utilities/     — Design system, shell executor, extensions
  AI/            — Apple Intelligence classifier (FoundationModels)
```

### Python (MITM Proxy + Analysis)
```
src/mfwa/
  proxy/         — mitmproxy addon pipeline
  analyzer/      — Pattern matcher, anomaly detector
  services/      — Service database loader (shared YAML)
  cli.py         — Daemon management CLI
```

### Shared
```
services/        — Apple service YAML definitions (read by both Swift and Python)
profiles/        — Hardening profile definitions (YAML)
```

## Tech Stack

| Component | Technology | Purpose |
|-----------|-----------|---------|
| GUI | SwiftUI (macOS 15+) | Native animated dashboard |
| Firewall mgmt | Swift + pfctl/socketfilterfw | PF and ALF control |
| MITM proxy | Python + mitmproxy 12.x | Traffic interception and inspection |
| AI (primary) | Swift + FoundationModels | On-device Apple Intelligence |
| AI (fallback) | Python + Ollama (Gemma 3 4B) | Local LLM when AI not enabled |
| AI (baseline) | Python regex/signatures | Pattern matching always available |
| IPC | Unix socket + JSON-RPC | Swift app <-> Python daemon |
| Service DB | YAML | Human-readable, shared between layers |

## Commands

```bash
# Swift app
swift build                         # Build the app
swift test                          # Run Swift tests
make run                            # Build and launch

# Python daemon
source .venv/bin/activate
pytest -v                           # Run Python tests
mypy src/                           # Type check Python
ruff check src/ tests/              # Lint Python
mfwa proxy start                    # Start MITM proxy daemon
```
