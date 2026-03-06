# Location Profiles — Place-Aware Network Intelligence

## Concept

Every physical location you use your Mac at has a unique network fingerprint. mfwa builds
a "place profile" for each location and automatically switches everything — firewall rules,
VPN, DNS, IP config, WAF sensitivity — when you move between places.

## Place Profile

A place profile is a collection of network signatures that identify a physical location:

```yaml
# ~/Library/Application Support/mfwa/places/home.yaml (LOCAL ONLY — never committed)
name: Home
icon: house.fill
signatures:
  wifi:
    - ssid: "MyHomeNetwork"
      bssid: "AA:BB:CC:DD:EE:FF"
    - ssid: "MyHomeNetwork_5G"
      bssid: "AA:BB:CC:DD:EE:00"
  bluetooth_devices:
    - name: "Living Room HomePod"
      address: "11:22:33:44:55:66"
    - name: "Office Printer"
      address: "77:88:99:AA:BB:CC"
  gateway:
    mac: "00:11:22:33:44:55"
  dns_servers:
    - "10.0.0.1"  # local Pi-hole
  match_threshold: 2  # Need at least 2 signals to match

network_config:
  interface: en0
  method: static
  ip: "10.0.0.50"
  subnet: "255.255.255.0"
  gateway: "10.0.0.1"
  dns: ["10.0.0.1", "1.1.1.1"]

firewall_profile: home
vpn: null
waf_level: standard
```

```yaml
# ~/Library/Application Support/mfwa/places/work.yaml
name: Work
icon: briefcase.fill
signatures:
  wifi:
    - ssid: "CorpNet"
      bssid: "DE:AD:BE:EF:00:01"
    - ssid: "CorpNet-Guest"
      bssid: "DE:AD:BE:EF:00:02"
  bluetooth_devices:
    - name: "Conference Room Display"
      address: "AA:BB:CC:00:11:22"
  gateway:
    mac: "DE:AD:BE:EF:FF:FF"
  match_threshold: 1

network_config:
  interface: en0
  method: dhcp  # Work uses DHCP
  dns: null     # Use DHCP-assigned DNS

firewall_profile: work
vpn:
  type: tailscale
  auto_connect: true
waf_level: standard
```

```yaml
# ~/Library/Application Support/mfwa/places/_default.yaml
# Fallback for unrecognized networks
name: Unknown Network
icon: questionmark.circle.fill

network_config:
  interface: en0
  method: dhcp
  dns: ["1.1.1.1", "9.9.9.9"]  # Cloudflare + Quad9

firewall_profile: coffee_shop  # Assume hostile
vpn:
  type: wireguard
  auto_connect: true
  kill_switch: true
waf_level: aggressive
```

## Detection Flow

```
Network Change Event (Wi-Fi connect, Ethernet plug, etc.)
        |
        v
[Gather Signals]
  - Current SSID + BSSID (CoreWLAN)
  - Gateway MAC address (arp table)
  - DNS servers assigned (scutil --dns)
  - Nearby Bluetooth devices (CoreBluetooth scan)
        |
        v
[Match Against Place Profiles]
  - Score each profile by matching signals
  - Profile with score >= match_threshold wins
  - If no match: use _default profile
        |
        v
[Apply Place Profile]
  1. Switch macOS Network Location (networksetup -switchtolocation)
  2. Apply IP config:
     - Static? → networksetup -setmanual en0 <ip> <subnet> <gw>
     - DHCP?   → networksetup -setdhcp en0
  3. Set DNS: networksetup -setdnsservers en0 <dns...>
  4. Apply firewall profile (load outcome set)
  5. Connect/disconnect VPN as configured
  6. Set WAF sensitivity level
  7. Log the transition
        |
        v
[Notification]
  "Switched to Home — Static IP, telemetry blocked, no VPN"
```

## Network Configuration Per Place

### Static IP
```
networksetup -setmanual "Wi-Fi" 10.0.0.50 255.255.255.0 10.0.0.1
networksetup -setdnsservers "Wi-Fi" 10.0.0.1 1.1.1.1
```

### DHCP (default for unknown locations)
```
networksetup -setdhcp "Wi-Fi"
networksetup -setdnsservers "Wi-Fi" empty  # Use DHCP-assigned
```
Or with custom DNS on DHCP:
```
networksetup -setdhcp "Wi-Fi"
networksetup -setdnsservers "Wi-Fi" 1.1.1.1 9.9.9.9
```

### DHCP with Manual DNS
For locations where you want DHCP IP but your own DNS:
```
networksetup -setdhcp "Wi-Fi"
networksetup -setdnsservers "Wi-Fi" 10.0.0.1  # Local Pi-hole
```

## Signal Collection

### Wi-Fi (CoreWLAN / airport)
```swift
import CoreWLAN
let client = CWWiFiClient.shared()
let interface = client.interface()
let ssid = interface?.ssid()        // "MyHomeNetwork"
let bssid = interface?.bssid()      // "AA:BB:CC:DD:EE:FF"
let rssi = interface?.rssiValue()   // -45
```

### Gateway MAC
```bash
arp -a | grep "gateway" | awk '{print $4}'
# or: arp $(netstat -rn | grep default | awk '{print $2}' | head -1) | awk '{print $4}'
```

### Bluetooth Proximity
```swift
import CoreBluetooth
// Scan for known devices in range
// Presence of known home/work devices confirms location
```

### DNS
```bash
scutil --dns | grep "nameserver\[0\]"
```

## Place Learning

When the user manually creates or edits a place profile, mfwa captures the current
network fingerprint automatically:

1. User connects to new Wi-Fi
2. mfwa doesn't recognize it → shows notification: "Unknown network detected. Create a place profile?"
3. User names it "Mom's House"
4. mfwa snapshots: SSID, BSSID, gateway MAC, Bluetooth devices in range
5. User configures: DHCP, block telemetry, standard WAF
6. Next time mfwa sees these signals → auto-switches to "Mom's House" profile

## Transition Safety

When switching between profiles:

1. **Snapshot current state** before applying new profile
2. **Grace period**: 10 seconds before applying firewall changes
   (in case of Wi-Fi flap / brief disconnect)
3. **Rollback**: If network drops within 30 seconds of switch, revert
4. **VPN ordering**: Connect VPN BEFORE applying kill switch rules
5. **DNS ordering**: Set DNS AFTER confirming network connectivity
6. **Logging**: Every transition logged with before/after state

## Privacy

Place profiles are stored **locally only** (`~/Library/Application Support/mfwa/places/`).
They contain:
- Wi-Fi SSIDs and BSSIDs (identifies your physical locations)
- Bluetooth device names (identifies your devices)
- IP addresses and MAC addresses (identifies your network)

**NEVER** committed to git, backed up to cloud, or stored in Resonance.
The .gitignore already excludes `*.local.yaml` and `local/` directories.
