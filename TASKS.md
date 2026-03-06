# Tasks

Source of truth for all work items.

## Phase 0: Infrastructure Baseline [COMPLETE]

- [x] Initialize git repository
- [x] Create INFRASTRUCTURE.md with current system state
- [x] Create project structure
- [x] Create CLAUDE.md
- [x] Create CHANGELOG.md
- [x] Create initial runbooks
- [x] Set up Python project (pyproject.toml, pytest, ruff, mypy)
- [x] Verify toolchain: tests pass, lint clean, types clean

## Capability Inventory

| # | Capability | Priority | Dependencies | Est. Sessions |
|---|-----------|----------|-------------|---------------|
| 1 | Apple Service Database | P0 | None | 2-3 |
| 2 | ALF Manager | P0 | None | 1-2 |
| 3 | PF Rule Engine | P0 | Service DB | 2-3 |
| 4 | Telemetry Blocker | P0 | Service DB, PF | 1-2 |
| 5 | User-Intent Detector | P1 | Service DB | 2-3 |
| 6 | Hardening Profiles | P1 | PF, ALF, Service DB | 1-2 |
| 7 | Drift Monitor | P1 | PF, ALF | 1-2 |
| 8 | Unified CLI | P0 | All P0 caps | 1-2 |
| 9 | TUI Dashboard | P2 | CLI, Monitor | 2-3 |
| 10 | Alerting | P2 | Monitor | 1 |

### Build Order
1. Apple Service Database (foundation for everything)
2. ALF Manager (simpler layer, quick win)
3. PF Rule Engine (the core)
4. Telemetry Blocker (high-value, depends on 1+3)
5. Unified CLI (ties it all together)
6. User-Intent Detector
7. Hardening Profiles
8. Drift Monitor
9. TUI Dashboard
10. Alerting

## Lunation 1 (Current)

- [ ] **Apple Service Database** — Build 1-4
  - [ ] Research and catalog macOS system services and their network needs
  - [ ] Define YAML schema for service definitions
  - [ ] Create service loader and query API
  - [ ] Tag services: essential / telemetry / optional / user-app
  - [ ] Tests for service database
- [ ] **ALF Manager** — Build 1-4
  - [ ] Wrap socketfilterfw in typed Python API
  - [ ] List, add, remove, block/unblock operations
  - [ ] Backup and restore ALF state
  - [ ] Tests for ALF operations (mocked, no sudo needed)
