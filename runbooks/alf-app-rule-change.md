# Runbook: ALF Application Rule Change

## Purpose
Procedure for modifying Application Layer Firewall rules on macOS.

## Pre-Change Checklist

- [ ] Document the change request (app path, allow/block, reason)
- [ ] Export current ALF state: `socketfilterfw --listapps > backup_alf_$(date +%Y%m%d).txt`
- [ ] Verify current ALF state: `socketfilterfw --getglobalstate`

## Common Operations

### Allow an application
```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add /path/to/app
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --unblockapp /path/to/app
```

### Block an application
```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add /path/to/app
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --blockapp /path/to/app
```

### Remove an application rule
```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --remove /path/to/app
```

### Enable stealth mode
```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on
```

## Rollback

Re-add or remove rules manually based on the backup export.
ALF does not support atomic rollback — changes are immediate and individual.

## Post-Change

- [ ] Verify with `socketfilterfw --listapps`
- [ ] Update CHANGELOG.md
- [ ] Test affected application connectivity
