# Network Ad Blocker Architecture

## Overview

mfwa includes a network-level ad blocker that operates at the DNS + HTTP proxy layer.
Unlike browser-only ad blockers (uBlock Origin, etc.), this blocks ads for ALL applications
on the Mac — not just browsers. Think Pi-hole, but local and integrated.

When a blocked domain is requested through a browser, instead of a connection error, the
user sees a **custom block page** explaining what was blocked, why, and offering one-click
unblock options. A companion **browser extension** provides a persistent interface.

## How It Works

```
App/Browser makes DNS request
        |
        v
[mfwa DNS Interceptor]
  - Check domain against blocklists
  - Check user overrides (allowed/blocked)
        |
   Blocked?
   /      \
  No       Yes
  |         |
  v         v
[Normal   [Return mfwa proxy IP]
 DNS]           |
                v
          [mfwa HTTP Proxy]
            - Serve block page (HTML) for browser requests
            - Return empty/reset for non-browser (app) requests
            - Log the block with metadata
```

### DNS-Level Blocking
mfwa runs a lightweight local DNS resolver on 127.0.0.1:5300 (non-standard port to avoid
conflict with mDNSResponder). A PF redirect rule sends DNS queries through it:

```
# PF rule to intercept DNS
rdr on lo0 proto { tcp, udp } from any to any port 53 -> 127.0.0.1 port 5300
```

For blocked domains, the resolver returns the mfwa proxy IP (127.0.0.1) so the browser
connects to the local proxy instead of the ad server.

### HTTP Block Page
When a browser connects to a blocked domain (routed to 127.0.0.1), the mfwa proxy:
1. Detects it's a browser request (User-Agent header)
2. Serves a custom HTML block page
3. The block page shows what was blocked and offers unblock options
4. Non-browser requests get a TCP reset (clean failure)

### HTTPS Blocked Domains
For HTTPS requests to blocked domains, the proxy can't serve an HTML page without
a trusted certificate (which we have from the MITM CA). If the MITM CA is trusted:
- Serve the block page over HTTPS using the mfwa CA
If the MITM CA is NOT trusted:
- Return a connection reset (browser shows ERR_CONNECTION_RESET)
- The browser extension detects this and shows an inline notification

## Blocklists

### Built-In Lists (Auto-Updated)

| List | Entries | Focus | URL |
|------|---------|-------|-----|
| Steven Black Unified | ~90K | Ads + malware + fakenews | github.com/StevenBlack/hosts |
| EasyList | ~70K | Advertising | easylist.to |
| EasyPrivacy | ~25K | Tracking | easylist.to |
| AdGuard DNS Filter | ~50K | Ads + tracking | adguardteam.github.io |
| OISD Big | ~200K | Comprehensive | oisd.nl |
| Peter Lowe's Ad List | ~3K | Conservative, hand-curated | pgl.yoyo.org |
| Malware Domain List | ~30K | Malware + phishing | malwaredomainlist.com |
| Phishing Army | ~10K | Phishing domains | phishing.army |

### List Formats Supported
- **Hosts file** format (`0.0.0.0 domain.com` or `127.0.0.1 domain.com`)
- **Domains-only** (one domain per line)
- **ABP/AdBlock Plus** format (`||domain.com^`)
- **Wildcard** (`*.ads.example.com`)

### List Management
- Auto-update every 24 hours (configurable)
- Lists compiled into a single Bloom filter + hash set for O(1) lookup
- User can enable/disable individual lists
- User can add custom blocklists by URL
- User can add custom block/allow entries

### User Overrides

Three levels of override, checked in order:
1. **Permanent Allow** — domain is never blocked (survives list updates)
2. **Temporary Allow** — domain is allowed for a duration, then re-blocked
3. **Permanent Block** — domain is always blocked even if removed from lists
4. **Temporary Block** — domain is blocked for a duration, then re-checked

Override storage: `~/Library/Application Support/mfwa/adblock/overrides.json`

## Block Page Design

### Goals
- **Informative**: Show WHAT was blocked and WHY
- **Actionable**: One-click unblock options
- **Beautiful**: Matches mfwa design language, not a scary error page
- **Fast**: Lightweight HTML, inline CSS, no external resources
- **Accessible**: Works without JavaScript (graceful degradation)

### Block Page Content

```
+------------------------------------------------------------+
|                                                              |
|    [mfwa shield icon]                                       |
|                                                              |
|    This page was blocked by mfwa                            |
|                                                              |
|    Domain:    ads.google.com                                |
|    List:      EasyList                                      |
|    Category:  Advertising                                   |
|    Requested: 2 seconds ago by Safari                       |
|                                                              |
|    [Unblock 5 min]  [Unblock 1 hr]  [Unblock Always]      |
|                                                              |
|    [Keep Blocked]   [Report False Positive]                 |
|                                                              |
|    Blocked 847 requests today | 12.3 MB saved              |
|                                                              |
+------------------------------------------------------------+
```

### Block Page Communication
The block page talks to the mfwa daemon via a local REST API:

```
POST http://127.0.0.1:9876/api/v1/adblock/override
{
  "domain": "ads.google.com",
  "action": "allow",
  "duration": "5m"  // "5m", "1h", "session", "permanent"
}
```

After submitting, the page auto-refreshes to load the originally blocked content.

## Browser Extension

### Supported Browsers
- **Chrome** (Manifest V3) — also works in Edge, Brave, Arc, Opera
- **Firefox** (WebExtension Manifest V3)
- **Safari** (Safari Web Extension — wraps WebExtension in Xcode project)

### Extension Features

1. **Badge Counter**: Shows number of blocks on current page
2. **Popup Dashboard**:
   - Block count for current page / today / all time
   - Data saved estimate
   - Recent blocks with domain names
   - Quick toggle: pause blocking for this site
3. **Per-Site Controls**:
   - "Allow all on this site" (temp or permanent)
   - "Block everything on this site" (paranoid mode for site)
4. **Inline Notifications**:
   - When a resource is blocked, show a subtle indicator in the page
   - Click to see what was blocked and unblock
5. **Unblock Flow**:
   - Right-click any broken element → "Unblock this resource"
   - Extension communicates with mfwa daemon API
   - Page auto-reloads the unblocked resource
6. **Settings Sync**:
   - Extension reads config from mfwa daemon (not its own storage)
   - All browsers share the same block/allow lists
   - Changes in one browser immediately affect all

### Extension Architecture

```
[Browser Extension]
       |
       | HTTP to localhost:9876
       v
[mfwa Daemon API]
       |
       ├── GET  /api/v1/adblock/status          — blocking stats
       ├── GET  /api/v1/adblock/blocks?url=...   — blocks for current page
       ├── POST /api/v1/adblock/override          — add allow/block override
       ├── DELETE /api/v1/adblock/override/{id}   — remove override
       ├── GET  /api/v1/adblock/lists             — configured blocklists
       └── POST /api/v1/adblock/lists/{id}/toggle — enable/disable list
```

### Extension Communication with Block Page

When the MITM CA is NOT trusted (no HTTPS interception), the extension detects
blocked connections via:
1. `webRequest.onErrorOccurred` — catches connection resets
2. Cross-references with mfwa API to confirm it was an ad block
3. Injects an inline banner at the top of the page:
   "[mfwa] 3 resources blocked on this page. [Review] [Allow All]"

## Integration with Existing mfwa Systems

### Outcome Integration
The ad blocker is exposed as outcomes:

- "Enable Ad Blocker" — turns on DNS interception + proxy
- "Disable Ad Blocker" — turns off, passes all DNS normally
- "Aggressive Ad Blocking" — enables all lists including experimental
- "Conservative Ad Blocking" — only hand-curated lists (Peter Lowe's)
- "Allow Ads on Current Site" — whitelist current domain (via extension)

### WAF Integration
The WAF monitor can detect when an "allowed" ad network starts serving
malware or doing fingerprinting — even after the user allows ads:

- Ad domain allowed → WAF monitors traffic through that domain
- If WAF detects attack vectors or PII harvesting → re-block + alert

### Telemetry Blocker Integration
The ad blocker lists overlap with telemetry blocking. mfwa deduplicates:
- Ad blocker handles domain-level blocking (DNS)
- Telemetry blocker handles process-level blocking (ALF/PF)
- Both systems share the same override database

## Performance

- Bloom filter for fast negative lookups (99.99% of domains pass through)
- Hash set for confirmed blocked domains
- Total memory: ~10MB for 500K domain blocklist
- Lookup time: <1ms per query
- Block page serve time: <5ms
- List compilation: ~2 seconds for full rebuild on update
