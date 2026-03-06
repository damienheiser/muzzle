# Architecture

## System Overview

mfwa is a unified macOS firewall management tool that sits above both PF and ALF, providing intelligent rule management based on a curated database of known Apple services.

```
+--------------------------------------------------+
|                  mfwa CLI / TUI                   |
+--------------------------------------------------+
|              Unified Rule Engine                  |
|  +--------------------------------------------+  |
|  |          Apple Service Database             |  |
|  |  (paths, purposes, network needs, tags)     |  |
|  +--------------------------------------------+  |
|  +-------------------+  +--------------------+   |
|  |   PF Manager      |  |   ALF Manager      |   |
|  |   (pfctl wrapper)  |  |   (socketfilterfw) |   |
|  +-------------------+  +--------------------+   |
|  +--------------------------------------------+  |
|  |     Intent Detector + Telemetry Blocker     |  |
|  +--------------------------------------------+  |
|  +--------------------------------------------+  |
|  |     Monitor (drift detection, alerting)     |  |
|  +--------------------------------------------+  |
+--------------------------------------------------+
|              macOS Kernel (PF + ALF)              |
+--------------------------------------------------+
```

## Key Design Decisions

### 1. Service-First Architecture
Everything flows from the Apple Service Database. Rather than managing raw firewall rules, users manage *services* — each service knows its binary paths, what network access it needs, and whether it's essential, telemetry, or optional.

### 2. Dual-Layer Integration
PF handles network-level filtering (ports, protocols, destinations). ALF handles application-level filtering (which binaries can listen/connect). mfwa coordinates both to prevent conflicts and gaps.

### 3. No Popups — Smart Defaults
Unlike Vallum, mfwa doesn't prompt on every connection. It ships with a curated service database that knows what macOS needs to function. Unknown binaries default to a configurable policy (block/allow/prompt-once).

### 4. Telemetry Categories
Services are tagged into categories:
- **essential** — Required for macOS to function (DNS, DHCP, auth, updates)
- **telemetry** — Apple diagnostics, analytics, Siri suggestions (blocked by default)
- **optional** — iCloud, App Store, Maps, etc. (user choice)
- **user-app** — Third-party applications (managed individually)
- **unknown** — Not in database (policy-controlled)

### 5. Rule Provenance
Every firewall rule traces back to either a service definition or a user-created custom rule. No orphan rules.

## Data Flow

1. **Service DB** defines what exists and what it needs
2. **Profile** (minimal/standard/paranoid) sets the baseline policy per category
3. **Rule Engine** generates PF + ALF rules from service definitions + profile
4. **Deployment** applies rules via pfctl and socketfilterfw (requires sudo)
5. **Monitor** watches for drift between intended and actual state
6. **CLI/TUI** is the user interface for all operations

## Technology Choices

| Choice | Rationale |
|--------|-----------|
| Python 3.14 | Available on system, rich ecosystem, good for CLIs |
| Click | Best Python CLI framework, composable commands |
| Rich | Terminal UI without heavy dependencies |
| YAML | Human-readable service definitions and profiles |
| subprocess for pfctl/socketfilterfw | Direct system tool invocation, no brittle parsing of internal formats |
