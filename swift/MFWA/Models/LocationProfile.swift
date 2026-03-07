import Foundation

/// A network location profile with place-aware auto-switching.
struct LocationProfile: Identifiable, Codable, Sendable, Hashable {
    let id: String
    var name: String
    var icon: String  // SF Symbol name
    var isActive: Bool

    // Fingerprint for auto-detection
    var ssid: String?  // Wi-Fi network name
    var bssid: String?  // Wi-Fi access point
    var gatewayMAC: String?  // Default gateway MAC

    // Network configuration
    var useDHCP: Bool
    var staticIP: String?
    var subnet: String?
    var gateway: String?
    var dns: [String]

    // Security settings
    var firewallProfile: String?  // Outcome preset to apply
    var vpnProfile: String?  // VPN to auto-connect
    var blockTelemetry: Bool
    var strictMode: Bool  // Apply hardened rules

    var displayDescription: String {
        var parts: [String] = []
        if let ssid { parts.append("Wi-Fi: \(ssid)") }
        if useDHCP { parts.append("DHCP") } else { parts.append("Static") }
        if vpnProfile != nil { parts.append("VPN") }
        if blockTelemetry { parts.append("No Telemetry") }
        return parts.joined(separator: " | ")
    }

    static let home = LocationProfile(
        id: "home",
        name: "Home",
        icon: "house.fill",
        isActive: false,
        ssid: nil,
        bssid: nil,
        gatewayMAC: nil,
        useDHCP: true,
        staticIP: nil,
        subnet: nil,
        gateway: nil,
        dns: [],
        firewallProfile: nil,
        vpnProfile: nil,
        blockTelemetry: true,
        strictMode: false
    )

    static let office = LocationProfile(
        id: "office",
        name: "Office",
        icon: "building.2.fill",
        isActive: false,
        ssid: nil,
        bssid: nil,
        gatewayMAC: nil,
        useDHCP: true,
        staticIP: nil,
        subnet: nil,
        gateway: nil,
        dns: [],
        firewallProfile: nil,
        vpnProfile: nil,
        blockTelemetry: false,
        strictMode: false
    )

    static let publicWifi = LocationProfile(
        id: "public",
        name: "Public Wi-Fi",
        icon: "wifi.exclamationmark",
        isActive: false,
        ssid: nil,
        bssid: nil,
        gatewayMAC: nil,
        useDHCP: true,
        staticIP: nil,
        subnet: nil,
        gateway: nil,
        dns: ["1.1.1.1", "9.9.9.9"],
        firewallProfile: "strict-firewall",
        vpnProfile: "auto",
        blockTelemetry: true,
        strictMode: true
    )
}

/// VPN connection profile.
struct VPNProfile: Identifiable, Codable, Sendable, Hashable {
    let id: String
    var name: String
    var type: VPNType
    var isConnected: Bool
    var autoConnect: Bool
    var configPath: String?

    enum VPNType: String, Codable, Sendable, CaseIterable {
        case wireguard = "WireGuard"
        case tailscale = "Tailscale"
        case zerotier = "ZeroTier"
        case openvpn = "OpenVPN"
    }

    var icon: String {
        switch type {
        case .wireguard: return "lock.shield.fill"
        case .tailscale: return "arrow.triangle.branch"
        case .zerotier: return "circle.hexagongrid.fill"
        case .openvpn: return "lock.open.fill"
        }
    }
}
