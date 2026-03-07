import Foundation

/// ViewModel for VPN connection management.
/// Supports WireGuard, Tailscale, ZeroTier, and OpenVPN.
@MainActor
final class VPNViewModel: ObservableObject {
    @Published var profiles: [VPNProfile] = []
    @Published var isRefreshing = false
    @Published var errorMessage: String?

    private let shell = ShellExecutor()

    // MARK: - Detection

    func detectVPNs() async {
        isRefreshing = true
        errorMessage = nil
        var detected: [VPNProfile] = []

        // Check Tailscale
        if let ts = await detectTailscale() {
            detected.append(ts)
        }

        // Check WireGuard
        if let wg = await detectWireGuard() {
            detected.append(wg)
        }

        // Check ZeroTier
        if let zt = await detectZeroTier() {
            detected.append(zt)
        }

        // Check OpenVPN
        if let ovpn = await detectOpenVPN() {
            detected.append(ovpn)
        }

        profiles = detected
        isRefreshing = false
    }

    // MARK: - Connection Management

    func connect(_ profile: VPNProfile) async {
        guard let idx = profiles.firstIndex(where: { $0.id == profile.id }) else { return }

        do {
            switch profile.type {
            case .tailscale:
                _ = try await shell.execute("/usr/local/bin/tailscale", arguments: ["up"])
            case .wireguard:
                if let config = profile.configPath {
                    _ = try await shell.execute("/usr/local/bin/wg-quick", arguments: ["up", config])
                }
            case .zerotier:
                _ = try await shell.execute("/usr/local/bin/zerotier-cli", arguments: ["join", profile.id])
            case .openvpn:
                if let config = profile.configPath {
                    _ = try await shell.execute("/usr/local/bin/openvpn", arguments: ["--config", config, "--daemon"])
                }
            }
            profiles[idx].isConnected = true
        } catch {
            errorMessage = "Failed to connect \(profile.name): \(error.localizedDescription)"
        }
    }

    func disconnect(_ profile: VPNProfile) async {
        guard let idx = profiles.firstIndex(where: { $0.id == profile.id }) else { return }

        do {
            switch profile.type {
            case .tailscale:
                _ = try await shell.execute("/usr/local/bin/tailscale", arguments: ["down"])
            case .wireguard:
                if let config = profile.configPath {
                    _ = try await shell.execute("/usr/local/bin/wg-quick", arguments: ["down", config])
                }
            case .zerotier:
                _ = try await shell.execute("/usr/local/bin/zerotier-cli", arguments: ["leave", profile.id])
            case .openvpn:
                _ = try await shell.execute("/usr/bin/killall", arguments: ["openvpn"])
            }
            profiles[idx].isConnected = false
        } catch {
            errorMessage = "Failed to disconnect \(profile.name): \(error.localizedDescription)"
        }
    }

    // MARK: - Detection Helpers

    private func detectTailscale() async -> VPNProfile? {
        do {
            let result = try await shell.execute("/usr/local/bin/tailscale", arguments: ["status", "--json"])
            let connected = result.output.contains("\"BackendState\":\"Running\"")
            return VPNProfile(
                id: "tailscale",
                name: "Tailscale",
                type: .tailscale,
                isConnected: connected,
                autoConnect: false
            )
        } catch {
            return nil
        }
    }

    private func detectWireGuard() async -> VPNProfile? {
        do {
            let result = try await shell.execute("/usr/local/bin/wg", arguments: ["show"])
            return VPNProfile(
                id: "wireguard",
                name: "WireGuard",
                type: .wireguard,
                isConnected: !result.output.isEmpty,
                autoConnect: false
            )
        } catch {
            return nil
        }
    }

    private func detectZeroTier() async -> VPNProfile? {
        do {
            let result = try await shell.execute("/usr/local/bin/zerotier-cli", arguments: ["listnetworks"])
            return VPNProfile(
                id: "zerotier",
                name: "ZeroTier",
                type: .zerotier,
                isConnected: result.output.contains("OK"),
                autoConnect: false
            )
        } catch {
            return nil
        }
    }

    private func detectOpenVPN() async -> VPNProfile? {
        do {
            let result = try await shell.execute("/usr/bin/pgrep", arguments: ["-x", "openvpn"])
            return VPNProfile(
                id: "openvpn",
                name: "OpenVPN",
                type: .openvpn,
                isConnected: result.exitCode == 0,
                autoConnect: false
            )
        } catch {
            return nil
        }
    }
}
