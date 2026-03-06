# Runbook: PF Rule Change

## Purpose
Procedure for modifying PF (Packet Filter) rules on macOS.

## Pre-Change Checklist

- [ ] Document the change request (what rule, why, expiry date)
- [ ] Back up current ruleset: `sudo pfctl -s rules > backup_$(date +%Y%m%d_%H%M%S).rules`
- [ ] Back up current pf.conf: `sudo cp /etc/pf.conf /etc/pf.conf.bak`
- [ ] Verify current PF state: `sudo pfctl -s info`
- [ ] Ensure rollback plan is documented below

## Execution

1. Edit rule file or generate from template
2. **Dry-run validation**: `sudo pfctl -n -f /path/to/new/pf.conf`
   - If errors: fix and re-validate. Do NOT proceed with errors.
3. **Load rules**: `sudo pfctl -f /path/to/new/pf.conf`
4. **Verify**: `sudo pfctl -s rules` — confirm new rules loaded
5. **Test connectivity**: verify expected traffic flows

## Rollback

```bash
sudo pfctl -f /etc/pf.conf.bak
sudo pfctl -s rules  # verify rollback
```

## Post-Change

- [ ] Update CHANGELOG.md
- [ ] Update INFRASTRUCTURE.md if architecture changed
- [ ] Verify no unintended blocks (check logs, test services)
- [ ] Document rule purpose and expiry in rule comments
