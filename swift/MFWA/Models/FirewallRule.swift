import Foundation

// MARK: - PF Firewall State

struct FirewallState: Sendable {
    let enabled: Bool
    let rules: [FirewallRule]
    let stats: FirewallStats
    let rawOutput: String
}

struct FirewallRule: Identifiable, Hashable, Sendable {
    let id = UUID()
    let action: String      // pass, block, match, scrub
    let direction: String   // in, out
    let proto: String       // tcp, udp, icmp, any
    let from: String
    let to: String
    let port: String?
    let rawLine: String

    var displayAction: String {
        switch action.lowercased() {
        case "pass": return "Allow"
        case "block": return "Block"
        case "match": return "Match"
        case "scrub": return "Scrub"
        default: return action
        }
    }

    var displayDirection: String {
        switch direction.lowercased() {
        case "in": return "Inbound"
        case "out": return "Outbound"
        default: return direction
        }
    }
}

struct FirewallStats: Sendable {
    let statesCount: Int
    let searches: Int
    let inserts: Int
    let removals: Int
    let rawOutput: String
}

// MARK: - ALF (Application Layer Firewall) State

struct ALFState: Sendable {
    let enabled: Bool
    let stealthMode: Bool
    let blockAll: Bool
    let allowSigned: Bool
    let allowDownloaded: Bool
    let appRules: [ALFAppRule]
    let rawOutput: String
}

struct ALFAppRule: Identifiable, Hashable, Sendable {
    let id = UUID()
    let path: String
    let allowed: Bool

    var appName: String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }
}

// MARK: - Active Connection

struct ActiveConnection: Identifiable, Sendable {
    let id = UUID()
    let proto: String
    let sourceIP: String
    let sourcePort: String
    let destIP: String
    let destPort: String
    let state: String
    let age: String
}

// MARK: - Traffic Stats

struct TrafficStats: Sendable {
    let bytesIn: Int
    let bytesOut: Int
    let packetsIn: Int
    let packetsOut: Int

    static let zero = TrafficStats(bytesIn: 0, bytesOut: 0, packetsIn: 0, packetsOut: 0)
}

// MARK: - Command Result

struct CommandResult: Identifiable, Sendable {
    let id: UUID
    let command: String
    let stdout: String
    let stderr: String
    let exitCode: Int32
    let duration: TimeInterval
    let timestamp: Date

    init(
        id: UUID = UUID(),
        command: String,
        stdout: String = "",
        stderr: String = "",
        exitCode: Int32 = 0,
        duration: TimeInterval = 0,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.command = command
        self.stdout = stdout
        self.stderr = stderr
        self.exitCode = exitCode
        self.duration = duration
        self.timestamp = timestamp
    }

    var succeeded: Bool { exitCode == 0 }

    var isAccessDenied: Bool {
        exitCode != 0 && (
            stderr.contains("Operation not permitted") ||
            stderr.contains("Permission denied") ||
            stderr.contains("not privileged") ||
            stderr.contains("requires root") ||
            stderr.contains("EPERM")
        )
    }
}
