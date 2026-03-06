import Foundation

/// Actor-isolated service for managing the macOS Application Layer Firewall (ALF).
/// Wraps /usr/libexec/ApplicationFirewall/socketfilterfw.
actor ALFService {
    private let shell = ShellExecutor.shared
    private let alfPath = Constants.Firewall.alfPath

    // MARK: - Read Operations

    func getState() async throws -> ALFState {
        let globalResult = try await shell.execute(alfPath, arguments: ["--getglobalstate"])
        let enabled = (globalResult.stdout + globalResult.stderr).contains("enabled")

        let stealthResult = try await shell.execute(alfPath, arguments: ["--getstealthmode"])
        let stealthMode = (stealthResult.stdout + stealthResult.stderr).contains("enabled")

        let blockAllResult = try await shell.execute(alfPath, arguments: ["--getblockall"])
        let blockAll = (blockAllResult.stdout + blockAllResult.stderr).contains("enabled")

        let signedResult = try await shell.execute(alfPath, arguments: ["--getallowsigned"])
        let allowSigned = (signedResult.stdout + signedResult.stderr).contains("enabled")

        let downloadedResult = try await shell.execute(alfPath, arguments: ["--getallowsignedapp"])
        let allowDownloaded = (downloadedResult.stdout + downloadedResult.stderr).contains("enabled")

        let listResult = try await shell.execute(alfPath, arguments: ["--listapps"])
        let appRules = parseAppList(listResult.stdout + listResult.stderr)

        return ALFState(
            enabled: enabled,
            stealthMode: stealthMode,
            blockAll: blockAll,
            allowSigned: allowSigned,
            allowDownloaded: allowDownloaded,
            appRules: appRules,
            rawOutput: globalResult.stdout + globalResult.stderr
        )
    }

    func getAppRules() async throws -> [ALFAppRule] {
        let result = try await shell.execute(alfPath, arguments: ["--listapps"])
        return parseAppList(result.stdout + result.stderr)
    }

    // MARK: - Write Operations

    func enable() async throws -> CommandResult {
        try await shell.executeWithPrivileges("\(alfPath) --setglobalstate on")
    }

    func disable() async throws -> CommandResult {
        try await shell.executeWithPrivileges("\(alfPath) --setglobalstate off")
    }

    func setStealthMode(enabled: Bool) async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "\(alfPath) --setstealthmode \(enabled ? "on" : "off")"
        )
    }

    func setBlockAll(enabled: Bool) async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "\(alfPath) --setblockall \(enabled ? "on" : "off")"
        )
    }

    func allowApp(_ path: String) async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "\(alfPath) --add \(path) --unblockapp \(path)"
        )
    }

    func blockApp(_ path: String) async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "\(alfPath) --add \(path) --blockapp \(path)"
        )
    }

    func removeApp(_ path: String) async throws -> CommandResult {
        try await shell.executeWithPrivileges(
            "\(alfPath) --remove \(path)"
        )
    }

    // MARK: - Parsing

    private func parseAppList(_ output: String) -> [ALFAppRule] {
        // socketfilterfw --listapps output format:
        // ALF : <app path> : (Allow/Block) incoming connections
        var rules: [ALFAppRule] = []

        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Look for lines with paths (usually containing "/" or ".app")
            if trimmed.contains("Allow incoming") {
                if let path = extractPath(from: trimmed) {
                    rules.append(ALFAppRule(path: path, allowed: true))
                }
            } else if trimmed.contains("Block incoming") {
                if let path = extractPath(from: trimmed) {
                    rules.append(ALFAppRule(path: path, allowed: false))
                }
            }
        }

        return rules
    }

    private func extractPath(from line: String) -> String? {
        // The line typically looks like:
        // /Applications/Foo.app : Allow incoming connections
        // or:
        // 12  /usr/libexec/foo : Block incoming connections
        let components = line.components(separatedBy: " : ")
        guard components.count >= 2 else { return nil }

        var pathPart = components[0].trimmingCharacters(in: .whitespaces)

        // Strip leading number if present (e.g., "12  /path")
        if let firstSlash = pathPart.firstIndex(of: "/") {
            pathPart = String(pathPart[firstSlash...])
        }

        guard pathPart.hasPrefix("/") else { return nil }
        return pathPart
    }
}
