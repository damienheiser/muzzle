import Foundation
import CoreWLAN
import SystemConfiguration

/// ViewModel for location profiles and auto-detection.
@MainActor
final class LocationViewModel: ObservableObject {
    @Published var profiles: [LocationProfile] = [
        .home, .office, .publicWifi,
    ]
    @Published var activeProfile: LocationProfile?
    @Published var currentSSID: String?
    @Published var currentBSSID: String?
    @Published var currentGateway: String?
    @Published var autoSwitch = true
    @Published var errorMessage: String?

    // MARK: - Detection

    func detectCurrentNetwork() {
        let client = CWWiFiClient.shared()
        if let iface = client.interface() {
            currentSSID = iface.ssid()
            currentBSSID = iface.bssid()
        }

        // Try to detect gateway
        currentGateway = detectGatewayMAC()

        // Auto-match profile
        if autoSwitch {
            autoMatchProfile()
        }
    }

    func autoMatchProfile() {
        for profile in profiles {
            if let ssid = profile.ssid, ssid == currentSSID {
                activateProfile(profile)
                return
            }
            if let bssid = profile.bssid, bssid == currentBSSID {
                activateProfile(profile)
                return
            }
            if let gwMAC = profile.gatewayMAC, gwMAC == currentGateway {
                activateProfile(profile)
                return
            }
        }
    }

    func activateProfile(_ profile: LocationProfile) {
        // Deactivate all others
        for i in profiles.indices {
            profiles[i].isActive = (profiles[i].id == profile.id)
        }
        activeProfile = profiles.first { $0.id == profile.id }
    }

    func addProfile(_ profile: LocationProfile) {
        profiles.append(profile)
    }

    func deleteProfile(_ id: String) {
        profiles.removeAll { $0.id == id }
        if activeProfile?.id == id {
            activeProfile = nil
        }
    }

    func updateProfile(_ profile: LocationProfile) {
        if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[idx] = profile
            if activeProfile?.id == profile.id {
                activeProfile = profile
            }
        }
    }

    // MARK: - Gateway Detection

    private func detectGatewayMAC() -> String? {
        // Use arp -a to find the default gateway MAC
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/arp")
        process.arguments = ["-a"]

        let pipe = Pipe()
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                // Parse first entry (usually the gateway)
                let lines = output.components(separatedBy: "\n")
                for line in lines where line.contains("gateway") {
                    // Extract MAC address from arp output
                    let parts = line.components(separatedBy: " ")
                    if parts.count > 3 {
                        return parts[3]
                    }
                }
            }
        } catch {
            // Gateway detection failed silently
        }

        return nil
    }
}
