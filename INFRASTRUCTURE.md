# Infrastructure Baseline

## Target System

- **OS**: macOS 26.3 (Build 25D125)
- **Kernel**: Darwin 25.3.0 (xnu-12377.81.4~5/RELEASE_ARM64_T8112)
- **Architecture**: ARM64 (Apple Silicon)

## Firewall Components

### PF (Packet Filter)

- **Config**: `/etc/pf.conf`
- **State**: Running with default Apple anchor configuration
- **Anchors**: `com.apple/*` (scrub, nat, rdr, dummynet, anchor)
- **Anchor source**: `/etc/pf.anchors/com.apple`
- **Management**: `pfctl(8)` — requires root
- **Notes**: PF is not auto-enabled at boot; components enable/disable via `-E`/`-X` references

### ALF (Application Layer Firewall)

- **State**: Enabled (globalstate = 1)
- **Management**: `/usr/libexec/ApplicationFirewall/socketfilterfw`
- **Config store**: `/Library/Preferences/com.apple.alf`
- **Current rules**: 13 applications, all set to "Allow incoming connections"
- **Stealth mode**: Not checked (verify with `--getstealthmode`)

## Key Paths

| Path | Purpose |
|------|---------|
| `/etc/pf.conf` | Main PF ruleset |
| `/etc/pf.anchors/` | PF anchor files |
| `/Library/Preferences/com.apple.alf` | ALF preference store |
| `/usr/libexec/ApplicationFirewall/socketfilterfw` | ALF CLI tool |

## Dependencies

- `pfctl` — built-in, requires sudo
- `socketfilterfw` — built-in, requires sudo for modifications
- Python 3.12+ — for orchestration layer
- Murus (optional) — GUI for PF, available via Homebrew (`brew install murus`)

## Current ALF App Rules

See local runbooks for specific application paths and states. Not committed to git per security policy.
