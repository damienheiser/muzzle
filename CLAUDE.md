# CLAUDE.md

<!-- HEM Profile: it-ops -->

## Purpose

**mfwa** (macOS Firewall Automation) — a unified macOS firewall product replacing Murus and Vallum. Integrates PF (Packet Filter) and ALF (Application Layer Firewall) into a single tool with:

- **Apple service intelligence** — curated database of every known macOS system service, its binary path, network needs, and whether it's user-initiated or telemetry
- **Telemetry blocking** — block Apple analytics, diagnostics, and third-party phone-home calls by default
- **User-intent filtering** — distinguish user-initiated network activity from background system calls
- **Clean UI** — no popup storm; smart defaults with a proper management interface
- **Unified PF + ALF** — one tool to manage both layers coherently

## Rules of Engagement

- Quality: Correctness > Security > Simplicity > Maintainability > Performance
- NEVER commit network specifics (IPs, ports, rules with real addresses) to git
- All rule changes require documented purpose and rollback plan
- Test PF rule changes with `pfctl -n` (dry-run) before applying
- Python code requires type hints and docstrings
- Apple service database uses generic domain patterns, not resolved IPs

## Architecture

- `src/mfwa/pf/` — PF rule generation, validation, deployment
- `src/mfwa/alf/` — ALF (socketfilterfw) rule management
- `src/mfwa/monitor/` — State monitoring, drift detection, alerting
- `src/mfwa/harden/` — Security hardening profiles and enforcement
- `src/mfwa/services/` — Apple service intelligence database
- `src/mfwa/intent/` — User-intent detection (user-initiated vs background)
- `src/mfwa/cli.py` — Unified CLI entry point
- `profiles/` — Rule templates and hardening baselines (YAML)
- `services/` — Apple service definitions (YAML)
- `runbooks/` — Operational procedures
- `tests/` — Test suite

## Tech Stack

- Python 3.14 — orchestration, monitoring, CLI
- Click + Rich — CLI framework with good terminal UI
- YAML — service definitions, rule templates, profiles
- pytest + mypy + ruff — testing, types, linting

## Commands

```bash
source .venv/bin/activate
pytest -v                          # Run tests
mypy src/                          # Type check
ruff check src/ tests/             # Lint
mfwa status                        # Show firewall status
mfwa --help                        # CLI help
```
