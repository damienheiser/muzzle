# Runbook: Emergency Lockdown

## Purpose
Immediately restrict all non-essential network access in case of suspected compromise.

## Severity: CRITICAL
Execute immediately. Document after.

## Steps

### 1. Enable stealth mode (ALF)
```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setblockall on
```

### 2. Block all PF traffic (except loopback)
```bash
echo "block all
pass on lo0" | sudo pfctl -f -
sudo pfctl -e 2>/dev/null  # ensure PF is enabled
```

### 3. Verify lockdown
```bash
sudo pfctl -s rules
socketfilterfw --getglobalstate
socketfilterfw --getstealthmode
socketfilterfw --getblockall
```

### 4. Investigate
- Check active connections: `netstat -an | grep ESTABLISHED`
- Check listening ports: `lsof -i -P | grep LISTEN`
- Review system logs: `log show --predicate 'subsystem == "com.apple.alf"' --last 1h`

## Recovery
Reverse in order:
1. Restore PF rules: `sudo pfctl -f /etc/pf.conf`
2. Disable block-all: `socketfilterfw --setblockall off`
3. Optionally disable stealth: `socketfilterfw --setstealthmode off`

## Post-Incident
- [ ] Document timeline and findings
- [ ] Update firewall rules based on findings
- [ ] Review and harden baseline profile
