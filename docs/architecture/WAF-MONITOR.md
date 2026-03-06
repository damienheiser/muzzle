# WAF-Like Continuous Monitoring

## Philosophy

Even "allowed" connections are not trusted. Like Cloudflare's WAF sitting in front of
a web server, mfwa continuously inspects allowed traffic for suspicious patterns.
The firewall decides WHO can talk. The WAF monitor decides if WHAT they're saying is okay.

## Architecture

```
Allowed Connection
        |
        v
[Content Inspector] ──> Pattern Library
        |                    |
        |              Match found?
        |                /       \
        |             Yes         No
        |              |           |
        |         [Classify]    [Pass]
        |          /    |    \
        |     BLOCK  ALERT  LOG
        |
        v
[Anomaly Detector]
        |
        ├── Volume anomaly? (10x normal data for this service)
        ├── Timing anomaly? (connection at unusual hour)
        ├── Destination anomaly? (known service hitting unknown IP)
        ├── Frequency anomaly? (burst of connections)
        └── Content anomaly? (encrypted blob to new destination)
```

## Detection Categories

### 1. Data Exfiltration Patterns
Traffic that looks like data being smuggled out.

| Pattern | Description | Severity |
|---------|-------------|----------|
| `large_upload_new_dest` | >1MB upload to destination never seen before | HIGH |
| `base64_in_url` | Base64-encoded data in URL parameters | MEDIUM |
| `dns_tunneling` | Unusually long DNS queries (data in subdomain) | HIGH |
| `steganographic_upload` | Image upload with entropy suggesting hidden data | MEDIUM |
| `trickle_exfil` | Small periodic uploads to same destination | MEDIUM |
| `encrypted_blob_unknown` | Encrypted payload to non-standard endpoint | HIGH |
| `clipboard_in_request` | Request body contains clipboard-like content | HIGH |
| `file_path_in_request` | Local file paths appearing in request bodies | MEDIUM |

### 2. PII Leakage Patterns
Personal information being sent without explicit user action.

| Pattern | Regex/Heuristic | Severity |
|---------|-----------------|----------|
| `email_address` | Standard email regex in non-email-app traffic | MEDIUM |
| `phone_number` | Phone number patterns in non-phone-app traffic | MEDIUM |
| `ssn_pattern` | SSN-like patterns (XXX-XX-XXXX) | CRITICAL |
| `credit_card` | Luhn-valid card number patterns | CRITICAL |
| `device_serial` | macOS serial number (from `ioreg`) | HIGH |
| `hardware_uuid` | IOPlatformUUID appearing in requests | HIGH |
| `mac_address` | MAC address in non-ARP traffic | MEDIUM |
| `location_coords` | Lat/long coordinate pairs | MEDIUM |
| `home_directory` | `/Users/<username>` paths | LOW |
| `hostname_leak` | Machine hostname in unexpected context | LOW |
| `contact_names` | Names from Contacts appearing in analytics payloads | MEDIUM |
| `keychain_reference` | Keychain item identifiers | HIGH |

### 3. Attack Vector Patterns (Cloudflare-Style)
Traffic that resembles known attack patterns — even if outbound.

| Pattern | Description | Severity |
|---------|-------------|----------|
| `sql_injection` | SQL keywords in parameters (SELECT, UNION, DROP) | HIGH |
| `xss_payload` | Script tags, event handlers in URL/body | HIGH |
| `path_traversal` | `../` sequences in URLs | HIGH |
| `command_injection` | Shell metacharacters in parameters | CRITICAL |
| `xxe_payload` | XML external entity patterns | HIGH |
| `ssrf_attempt` | Internal IP addresses in URL parameters | HIGH |
| `header_injection` | CRLF injection in headers | MEDIUM |
| `log4shell` | JNDI lookup patterns | CRITICAL |
| `credential_stuffing` | Rapid auth attempts to same endpoint | HIGH |
| `api_abuse` | >100 requests/min to same API endpoint | MEDIUM |

### 4. Behavioral Anomalies
Not pattern-based — statistical deviation from baseline.

| Anomaly | Detection Method | Severity |
|---------|-----------------|----------|
| `volume_spike` | >3 standard deviations from mean data volume | MEDIUM |
| `new_destination` | Connection to domain never seen in baseline period | LOW |
| `time_anomaly` | Connection at hour when this service normally sleeps | LOW |
| `frequency_burst` | 10x normal connection frequency in 1-minute window | MEDIUM |
| `protocol_switch` | Service using unusual port/protocol | HIGH |
| `cert_change` | TLS certificate changed for known destination | HIGH |
| `response_size_anomaly` | Response 10x larger than normal for this endpoint | MEDIUM |
| `latency_anomaly` | Response time 5x normal (possible MITM by attacker) | MEDIUM |

### 5. Beacon Detection
Identifying regular check-in patterns typical of C2 or telemetry.

| Pattern | Description | Severity |
|---------|-------------|----------|
| `fixed_interval` | Connections at exact fixed intervals (e.g., every 60s) | MEDIUM |
| `jittered_interval` | Connections with slight randomized delay (C2 jitter) | HIGH |
| `sleep_beacon` | Low-frequency beacon during system idle | MEDIUM |
| `heartbeat_new_dest` | Regular heartbeat to destination not in service DB | HIGH |

## Response Actions

When the WAF monitor detects something:

### Severity: LOW
- Log the event with full context
- Increment counter in dashboard
- No user notification

### Severity: MEDIUM
- Log with context
- Dashboard alert (yellow)
- Banner notification if dashboard not visible
- Suggest: "We noticed [app] sending [pattern]. Review?"

### Severity: HIGH
- Log with full request/response capture
- Dashboard alert (red)
- Banner notification with action buttons
- Auto-throttle: reduce connection to 1 req/10s until reviewed
- Suggest: "Block this connection?"

### Severity: CRITICAL
- Immediately block the connection
- Dashboard alert (red, persistent)
- System notification (critical)
- Snapshot the traffic for forensic review
- Suggest: "Quarantine [app]?"

## Continuous Learning

The WAF monitor builds a baseline over time:

1. **First 48 hours**: Learning mode. Logs everything, blocks nothing.
   Builds baseline of normal traffic patterns per service.

2. **After baseline**: Anomaly detection activates.
   Flags deviations from learned normal behavior.

3. **User feedback loop**: When user marks a detection as false positive,
   the pattern is tuned. When confirmed, pattern confidence increases.

4. **AI reclassification**: Periodically feeds accumulated "MEDIUM" alerts
   to the AI tier for batch classification. AI may promote to HIGH or
   dismiss as normal.

## WAF Rule Library

Stored in `profiles/waf-rules/`:

```yaml
# waf-rules/exfiltration.yaml
rules:
  - id: EXFIL-001
    name: Large upload to new destination
    pattern:
      type: behavioral
      conditions:
        - upload_bytes: ">1048576"  # 1MB
        - destination_age: "<1h"    # never seen before
    severity: high
    action: throttle_and_alert
    description: >
      Significant data upload to a destination not seen in baseline.
      Could indicate data exfiltration.

  - id: EXFIL-002
    name: DNS tunneling
    pattern:
      type: content
      conditions:
        - query_length: ">63"  # labels >63 chars
        - query_entropy: ">4.0"  # high entropy = encoded data
    severity: high
    action: block_and_alert
    description: >
      DNS query with unusually long, high-entropy labels suggesting
      data is being exfiltrated via DNS tunneling.
```

## Integration with Outcomes

WAF monitoring is **always on** at some level:

| Outcome Category | WAF Level |
|-----------------|-----------|
| Open / Allow All | Full monitoring, alert on HIGH+ |
| Standard profiles | Full monitoring, alert on MEDIUM+ |
| Paranoid profiles | Full monitoring, block on MEDIUM+ |
| Emergency lockdown | N/A (everything blocked) |

Users can toggle WAF sensitivity:
- **Relaxed**: Only CRITICAL patterns trigger
- **Standard**: MEDIUM+ triggers (default)
- **Aggressive**: LOW+ triggers (noisy but thorough)
