# Notification / Ask System Design

## Philosophy

NOT Vallum. NOT popup hell. The notification system is:
1. **Contextual** — shows WHY something is asking, not just "allow/deny"
2. **Timed** — auto-blocks if you don't respond (secure by default)
3. **Smart** — learns from your decisions and suggests defaults
4. **Non-modal** — banner notifications, not blocking dialogs
5. **Batched** — groups rapid-fire requests from the same app

## Connection Request Flow

```
New connection detected
        |
        v
[Service DB Lookup] ──> Known service? ──> Apply policy silently
        |                                        |
   Unknown service                         (open/block/ask per profile)
        |
        v
[Default Policy: ASK]
        |
        v
+------------------------------------------------------------+
| Connection Request                              [x] Dismiss |
|                                                              |
| [App Icon]  Safari                                          |
|             wants to connect to                             |
|             analytics.google.com                            |
|                                                              |
| Category:  Tracking / Analytics                             |
| Risk:      Low (known tracker)                              |
| First seen: Just now                                        |
| Data:      ~200 bytes outbound                              |
|                                                              |
| [Block]  [Allow Once]  [Allow 5m]  [Allow 1h]  [Always]   |
|                                                              |
| Auto-blocking in 15s...  [==========------]                 |
+------------------------------------------------------------+
```

## Notification Tiers

### Tier 1: Silent (no notification)
For known services matching profile policy.
- Essential services on "open" policy → silently allow
- Known telemetry on "block telemetry" profile → silently block
- Repeat connections matching an existing user decision → apply previous choice

### Tier 2: Banner (non-blocking notification)
For unknown or first-time connections in "ask" mode.
- macOS UserNotification banner
- Shows app icon, destination, category, risk level
- Action buttons inline: Block / Allow Once / Allow Timed / Always Allow
- Auto-action timer (default: block after 15s if no response)
- Groups rapid requests: "Safari wants to connect to 5 new destinations"

### Tier 3: Inline Dashboard Alert
For suspicious or AI-flagged traffic.
- Appears in the mfwa dashboard traffic feed
- Rich context: request body preview, pattern match details, AI classification
- One-click actions: Block / Quarantine App / Allow with Monitoring

### Tier 4: Modal Confirmation
ONLY for critical/destructive outcomes (emergency lockdown, total isolation).
- True modal dialog with double-confirm for critical risk
- Shows exactly what will happen
- Requires explicit click (no auto-action)

## Decision Memory

Every user decision is stored and used to train the "ask" system:

```yaml
decisions:
  - app: Safari
    destination: analytics.google.com
    action: block
    timestamp: 2026-03-06T14:30:00Z
    scope: always  # once | timed | always
    expires: null   # null for "always", ISO8601 for timed

  - app: Slack
    destination: slack.com
    action: allow
    timestamp: 2026-03-06T14:31:00Z
    scope: always
```

After 5 "block always" decisions for the same category (e.g., tracking),
suggest: "You've blocked 5 trackers. Want to enable 'Block All Cross-Site Trackers'?"

## "Open for X / Block After" — The Default Ask Pattern

When policy is "ask", the default prompt is:

**"[App] wants to connect to [destination]. Allow for how long?"**

Options:
1. **Block** — block this connection now
2. **Allow Once** — allow this single request, then re-ask
3. **Allow 5 minutes** — open for 5 min, auto-block after
4. **Allow 1 hour** — open for 1 hour, auto-block after
5. **Allow Session** — open until app quits
6. **Always Allow** — permanent allow rule

Default selection: **Allow 5 minutes** (the "block after" pattern)
Auto-action: **Block** after 15 seconds of no response

## Batch Grouping

When an app makes multiple connections rapidly (common on launch):

```
+------------------------------------------------------------+
| Connection Request                              [x] Dismiss |
|                                                              |
| [App Icon]  Discord                                         |
|             wants to connect to 8 destinations              |
|                                                              |
| [v] discord.com (Messaging - Required)                     |
| [v] gateway.discord.gg (Messaging - Required)              |
| [ ] sentry.io (Crash Reporting)                            |
| [ ] discord.com/api/science (Analytics)                    |
| [ ] *.discord.com/api/v9/track (Tracking)                  |
| [v] cdn.discordapp.com (Content Delivery)                  |
| [ ] router.discordapp.net (Voice - Optional)               |
| [v] media.discordapp.net (Media)                           |
|                                                              |
| Pre-selected: Essential connections checked.                |
| Telemetry/tracking connections unchecked.                   |
|                                                              |
| [Apply Selection]  [Allow All]  [Block All]                |
|                                                              |
| Auto-applying selection in 15s...                           |
+------------------------------------------------------------+
```

The system pre-checks connections it thinks are required (based on service DB)
and unchecks analytics/tracking. User adjusts and applies.

## Contextual Intelligence

Each notification includes context pulled from the service database:

| Field | Source | Example |
|-------|--------|---------|
| App Name | Process info | "Safari" |
| App Icon | Bundle | Safari icon |
| Destination | DNS/IP | "analytics.google.com" |
| Category | Service DB + AI | "Tracking / Analytics" |
| Risk Level | Service DB | "Low (known tracker)" |
| First Seen | Connection history | "Just now" / "3 days ago" |
| Data Volume | Proxy stats | "~200 bytes outbound" |
| Frequency | Connection history | "Every 30 seconds" |
| Purpose | Service DB / AI | "Page view tracking beacon" |
| Recommendation | AI + patterns | "Block — this is a tracking pixel" |
