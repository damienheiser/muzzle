@preconcurrency import Foundation
import Dispatch

actor ShellExecutor {
    static let shared = ShellExecutor()

    func execute(
        _ executable: String,
        arguments: [String] = [],
        timeout: TimeInterval = 30
    ) async throws -> CommandResult {
        let start = Date()
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()

        let resolvedPath = resolveExecutable(executable)
        process.executableURL = URL(fileURLWithPath: resolvedPath)
        process.arguments = arguments
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let command = ([executable] + arguments).joined(separator: " ")

        return try await withCheckedThrowingContinuation { continuation in
            nonisolated(unsafe) let timeoutItem = DispatchWorkItem { [weak process] in
                process?.terminate()
            }
            DispatchQueue.global().asyncAfter(
                deadline: .now() + timeout,
                execute: timeoutItem
            )

            do {
                try process.run()
            } catch {
                timeoutItem.cancel()
                continuation.resume(throwing: ShellError.launchFailed(command: command, error: error))
                return
            }

            process.terminationHandler = { _ in
                timeoutItem.cancel()
                let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

                let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
                let stderr = String(data: stderrData, encoding: .utf8) ?? ""
                let duration = Date().timeIntervalSince(start)

                let result = CommandResult(
                    command: command,
                    stdout: stdout,
                    stderr: stderr,
                    exitCode: process.terminationStatus,
                    duration: duration
                )
                continuation.resume(returning: result)
            }
        }
    }

    func executeWithPrivileges(
        _ command: String,
        timeout: TimeInterval = 30
    ) async throws -> CommandResult {
        let escaped = command.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(escaped)\" with administrator privileges"
        return try await execute(
            "osascript",
            arguments: ["-e", script],
            timeout: timeout
        )
    }

    private func resolveExecutable(_ name: String) -> String {
        if name.hasPrefix("/") { return name }

        let searchPaths = [
            "/usr/bin",
            "/usr/sbin",
            "/bin",
            "/sbin",
            "/usr/local/bin",
            "/opt/homebrew/bin",
        ]

        for dir in searchPaths {
            let path = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return "/usr/bin/\(name)"
    }
}

enum ShellError: LocalizedError {
    case launchFailed(command: String, error: Error)
    case timeout(command: String)
    case nonZeroExit(command: String, code: Int32, stderr: String)

    var errorDescription: String? {
        switch self {
        case .launchFailed(let cmd, let err):
            return "Failed to launch '\(cmd)': \(err.localizedDescription)"
        case .timeout(let cmd):
            return "Command timed out: '\(cmd)'"
        case .nonZeroExit(let cmd, let code, let stderr):
            return "'\(cmd)' exited with code \(code): \(stderr)"
        }
    }
}
