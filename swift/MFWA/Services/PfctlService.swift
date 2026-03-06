import Foundation

/// Actor-isolated service for managing the macOS PF (Packet Filter) firewall.
/// All shell interactions go through ShellExecutor.
actor PfctlService {
    private let shell = ShellExecutor.shared

    // MARK: - Read Operations

    func getState() async throws -> FirewallState {
        let statusResult = try await shell.execute("pfctl", arguments: ["-s", "info"])
        let output = statusResult.stdout + statusResult.stderr
        let enabled = output.contains("Status: Enabled")

        let rulesResult = try await shell.execute("pfctl", arguments: ["-s", "rules"])
        let rules = parseRules(rulesResult.stdout + rulesResult.stderr)

        let stats = parseStats(output)

        return FirewallState(
            enabled: enabled,
            rules: rules,
            stats: stats,
            rawOutput: output
        )
    }

    func getRules() async throws -> [FirewallRule] {
        let result = try await shell.execute("pfctl", arguments: ["-s", "rules"])
        return parseRules(result.stdout + result.stderr)
    }

    func getAnchors() async throws -> [String] {
        let result = try await shell.execute("pfctl", arguments: ["-s", "Anchors"])
        let output = result.stdout + result.stderr
        return output.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    func getAnchorRules(_ anchor: String) async throws -> [FirewallRule] {
        let result = try await shell.execute("pfctl", arguments: ["-a", anchor, "-s", "rules"])
        return parseRules(result.stdout + result.stderr)
    }

    func getActiveConnections() async throws -> [ActiveConnection] {
        let result = try await shell.execute("pfctl", arguments: ["-s", "states"])
        return parseConnections(result.stdout + result.stderr)
    }

    func getTrafficStats() async throws -> TrafficStats {
        let result = try await shell.execute("pfctl", arguments: ["-s", "info"])
        return parseTrafficStats(result.stdout + result.stderr)
    }

    // MARK: - Write Operations

    func enable() async throws -> CommandResult {
        try await shell.executeWithPrivileges("pfctl -e")
    }

    func disable() async throws -> CommandResult {
        try await shell.executeWithPrivileges("pfctl -d")
    }

    /// Dry-run a ruleset (pfctl -n -f) — returns the result without applying.
    func dryRun(rules: String) async throws -> CommandResult {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mfwa_pf_\(UUID().uuidString).conf")
        try rules.write(to: tempURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempURL) }
        return try await shell.execute("pfctl", arguments: ["-n", "-f", tempURL.path])
    }

    /// Load a ruleset into the mfwa anchor.
    func loadAnchorRules(_ rules: String) async throws -> CommandResult {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mfwa_pf_\(UUID().uuidString).conf")
        try rules.write(to: tempURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempURL) }
        return try await shell.executeWithPrivileges(
            "pfctl -a \(Constants.Firewall.mfwaAnchorName) -f \(tempURL.path)"
        )
    }

    func flushAnchorRules() async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "pfctl -a \(Constants.Firewall.mfwaAnchorName) -F rules"
        )
    }

    // MARK: - Parsing

    private func parseRules(_ output: String) -> [FirewallRule] {
        output.components(separatedBy: "\n").compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty,
                  !trimmed.hasPrefix("No "),
                  !trimmed.hasPrefix("TRANSLATION") else { return nil }

            let parts = trimmed.split(separator: " ").map(String.init)
            guard parts.count >= 3 else { return nil }

            let action = parts[0]
            guard ["pass", "block", "match", "scrub"].contains(action) else { return nil }

            let direction = parts.count > 1 ? parts[1] : ""
            let proto = parts.first(where: { ["tcp", "udp", "icmp", "icmp6"].contains($0) }) ?? "any"
            let fromIdx = parts.firstIndex(of: "from")
            let toIdx = parts.firstIndex(of: "to")
            let from = fromIdx.map { idx in parts.count > idx + 1 ? parts[idx + 1] : "any" } ?? "any"
            let to = toIdx.map { idx in parts.count > idx + 1 ? parts[idx + 1] : "any" } ?? "any"
            let portIdx = parts.firstIndex(of: "port")
            let port = portIdx.flatMap { idx in parts.count > idx + 1 ? parts[idx + 1] : nil }

            return FirewallRule(
                action: action,
                direction: direction,
                proto: proto,
                from: from,
                to: to,
                port: port,
                rawLine: trimmed
            )
        }
    }

    private func parseStats(_ output: String) -> FirewallStats {
        var states = 0, searches = 0, inserts = 0, removals = 0

        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("current entries") {
                states = extractInt(from: trimmed)
            } else if trimmed.contains("searches") {
                searches = extractInt(from: trimmed)
            } else if trimmed.contains("inserts") {
                inserts = extractInt(from: trimmed)
            } else if trimmed.contains("removals") {
                removals = extractInt(from: trimmed)
            }
        }

        return FirewallStats(
            statesCount: states,
            searches: searches,
            inserts: inserts,
            removals: removals,
            rawOutput: output
        )
    }

    private func parseConnections(_ output: String) -> [ActiveConnection] {
        output.components(separatedBy: "\n").compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty,
                  !trimmed.hasPrefix("No "),
                  !trimmed.lowercased().hasPrefix("all ") || trimmed.contains("->") else { return nil }

            let parts = trimmed.split(separator: " ").map(String.init)
            guard parts.count >= 5 else { return nil }

            let protoIdx: Int
            if ["tcp", "udp", "icmp", "icmp6"].contains(parts[0].lowercased()) {
                protoIdx = 0
            } else if parts.count > 1 && ["tcp", "udp", "icmp", "icmp6"].contains(parts[1].lowercased()) {
                protoIdx = 1
            } else {
                return nil
            }

            guard parts.count > protoIdx + 4,
                  parts[protoIdx + 2] == "->" else { return nil }

            let srcFull = parts[protoIdx + 1]
            let dstFull = parts[protoIdx + 3]
            let state = parts.count > protoIdx + 4 ? parts[protoIdx + 4] : "UNKNOWN"

            let (srcIP, srcPort) = splitAddress(srcFull)
            let (dstIP, dstPort) = splitAddress(dstFull)

            let ageIdx = parts.firstIndex(of: "age")
            let age = ageIdx.flatMap { idx in parts.count > idx + 1 ? parts[idx + 1] : nil } ?? ""

            return ActiveConnection(
                proto: parts[protoIdx],
                sourceIP: srcIP,
                sourcePort: srcPort,
                destIP: dstIP,
                destPort: dstPort,
                state: state.components(separatedBy: ":").first ?? state,
                age: age
            )
        }
    }

    private func splitAddress(_ address: String) -> (ip: String, port: String) {
        if let lastColon = address.lastIndex(of: ":") {
            let ip = String(address[address.startIndex..<lastColon])
            let port = String(address[address.index(after: lastColon)...])
            return (ip, port)
        }
        return (address, "")
    }

    private func parseTrafficStats(_ output: String) -> TrafficStats {
        var bytesIn = 0, bytesOut = 0, packetsIn = 0, packetsOut = 0

        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("Bytes In") { bytesIn = extractInt(from: trimmed) }
            else if trimmed.contains("Bytes Out") { bytesOut = extractInt(from: trimmed) }
            else if trimmed.contains("Packets In") { packetsIn = extractInt(from: trimmed) }
            else if trimmed.contains("Packets Out") { packetsOut = extractInt(from: trimmed) }
        }

        return TrafficStats(
            bytesIn: bytesIn,
            bytesOut: bytesOut,
            packetsIn: packetsIn,
            packetsOut: packetsOut
        )
    }

    private func extractInt(from line: String) -> Int {
        line.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap { Int($0) }
            .first ?? 0
    }
}
