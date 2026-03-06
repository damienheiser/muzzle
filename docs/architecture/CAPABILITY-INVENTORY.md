# Capability Inventory

## P0 — First Lunation (Must Ship)

### 1. Apple Service Database
The foundation. A YAML-based database of every known macOS system service with:
- Binary path(s)
- Purpose description
- Network requirements (ports, protocols, destinations)
- Category tag: essential / telemetry / optional
- Whether it's user-initiated or background

### 2. ALF Manager
Typed Python wrapper around socketfilterfw. Operations:
- List current app rules
- Add/remove applications
- Block/unblock applications
- Export/import state
- Backup/restore

### 3. PF Rule Engine
Generate, validate, and deploy PF rules. Features:
- Generate rules from service database + profile
- Dry-run validation (pfctl -n)
- Anchor-aware (don't break com.apple anchors)
- Rule templates with variables
- Backup before deploy

### 4. Telemetry Blocker
Block known Apple telemetry endpoints. Uses service database to:
- Identify telemetry services
- Generate PF block rules for telemetry destinations
- Generate ALF block rules for telemetry binaries
- Support allowlisting specific telemetry if needed

### 5. Unified CLI
Single `mfwa` command:
- `mfwa status` — show both PF and ALF state
- `mfwa apply <profile>` — deploy a hardening profile
- `mfwa block-telemetry` — enable telemetry blocking
- `mfwa services list` — browse service database
- `mfwa backup` / `mfwa restore` — state management

## P1 — Second Lunation

### 6. User-Intent Detector
Distinguish user-initiated vs background network calls. Approaches:
- Track foreground app via NSWorkspace
- Monitor process trees (user shell -> app -> network)
- Tag connections as user-intent vs system-background

### 7. Hardening Profiles
Pre-built profiles:
- **minimal** — block telemetry, allow everything else
- **standard** — block telemetry + optional services, allow essential
- **paranoid** — block everything, allowlist only what's needed

### 8. Drift Monitor
Watch for unauthorized changes:
- Periodic PF rule comparison
- ALF state comparison
- Alert on drift from intended state

## P2 — Future

### 9. TUI Dashboard
Rich terminal UI showing:
- Live firewall status
- Active connections with service labels
- Block/allow counts
- Quick actions

### 10. Alerting
Notification system:
- macOS notifications for drift/blocks
- Optional webhook/email for remote monitoring

## Build Order

```
1. Apple Service Database ──┐
2. ALF Manager ─────────────┤
3. PF Rule Engine ──────────┼── 4. Telemetry Blocker ── 5. Unified CLI
                            │
                            ├── 6. User-Intent Detector
                            ├── 7. Hardening Profiles
                            └── 8. Drift Monitor ── 9. TUI Dashboard
                                                  └── 10. Alerting
```
