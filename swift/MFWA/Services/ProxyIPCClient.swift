import Foundation

/// JSON-RPC 2.0 client for communicating with the Python proxy daemon
/// over a Unix domain socket. Supports request/response and receiving
/// server-side notifications (traffic.entry, detection.alert).
///
/// All RPC calls return raw `Data` (the JSON result payload) which callers
/// deserialize as needed. This avoids Swift 6 Sendable issues with `Any`.
actor ProxyIPCClient {
    static let shared = ProxyIPCClient()

    private let socketPath: String
    private var connection: NWConnectionWrapper?
    private var pendingRequests: [String: CheckedContinuation<Data, Error>] = [:]
    private var notificationHandlers: [(@Sendable (String, Data) -> Void)] = []
    private var isConnected = false

    init(socketPath: String = "/tmp/mfwa-proxy.sock") {
        self.socketPath = socketPath
    }

    // MARK: - Connection

    func connect() async throws {
        guard !isConnected else { return }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw IPCError.connectionFailed("socket() failed")
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)

        let pathBytes = socketPath.utf8CString
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            let bound = ptr.withMemoryRebound(to: CChar.self, capacity: 104) { dest in
                pathBytes.withUnsafeBufferPointer { src in
                    let count = min(src.count, 104)
                    dest.update(from: src.baseAddress!, count: count)
                    return count
                }
            }
            _ = bound
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard connectResult == 0 else {
            close(fd)
            throw IPCError.connectionFailed("connect() failed: \(errno)")
        }

        connection = NWConnectionWrapper(fd: fd)
        isConnected = true

        Task { await readLoop() }
    }

    func disconnect() {
        isConnected = false
        connection?.close()
        connection = nil

        for (_, continuation) in pendingRequests {
            continuation.resume(throwing: IPCError.disconnected)
        }
        pendingRequests.removeAll()
    }

    // MARK: - RPC Calls

    /// Send a JSON-RPC request and get back the raw result JSON as Data.
    func call(_ method: String, params: [String: Any]? = nil) async throws -> Data {
        guard isConnected, let conn = connection else {
            throw IPCError.notConnected
        }

        let id = UUID().uuidString.prefix(8).lowercased()
        var msg: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
            "id": String(id),
        ]
        if let params { msg["params"] = params }

        let data = try JSONSerialization.data(withJSONObject: msg)
        var lineData = data
        lineData.append(0x0A)

        try conn.send(lineData)

        return try await withCheckedThrowingContinuation { continuation in
            pendingRequests[String(id)] = continuation
        }
    }

    /// Call and decode the result as a dictionary.
    func callDict(_ method: String, params: [String: Any]? = nil) async throws -> [String: Any] {
        let data = try await call(method, params: params)
        let json = try JSONSerialization.jsonObject(with: data)
        return json as? [String: Any] ?? [:]
    }

    /// Call and decode the result as an array of dictionaries.
    func callArray(_ method: String, params: [String: Any]? = nil) async throws -> [[String: Any]] {
        let data = try await call(method, params: params)
        let json = try JSONSerialization.jsonObject(with: data)
        return json as? [[String: Any]] ?? []
    }

    /// Send a notification (no response expected).
    func notify(_ method: String, params: [String: Any]? = nil) throws {
        guard isConnected, let conn = connection else {
            throw IPCError.notConnected
        }

        var msg: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
        ]
        if let params { msg["params"] = params }

        let data = try JSONSerialization.data(withJSONObject: msg)
        var lineData = data
        lineData.append(0x0A)

        try conn.send(lineData)
    }

    /// Register a handler for server notifications.
    func onNotification(_ handler: @escaping @Sendable (String, Data) -> Void) {
        notificationHandlers.append(handler)
    }

    // MARK: - Convenience Methods

    func proxyStatus() async throws -> [String: Any] {
        try await callDict("proxy.status")
    }

    func startProxy() async throws -> [String: Any] {
        try await callDict("proxy.start")
    }

    func stopProxy() async throws -> [String: Any] {
        try await callDict("proxy.stop")
    }

    func recentTraffic(count: Int = 100) async throws -> [[String: Any]] {
        try await callArray("traffic.recent", params: ["count": count])
    }

    func trafficStats() async throws -> [String: Any] {
        try await callDict("traffic.stats")
    }

    func recentDetections(limit: Int = 200) async throws -> [[String: Any]] {
        try await callArray("traffic.detections", params: ["limit": limit])
    }

    func configureRemoteLogging(
        endpoint: String,
        token: String = "",
        minSeverity: String? = nil
    ) async throws -> [String: Any] {
        var params: [String: Any] = ["endpoint": endpoint]
        if !token.isEmpty { params["auth_token"] = token }
        if let sev = minSeverity { params["min_severity"] = sev }
        return try await callDict("logging.configure", params: params)
    }

    func disableRemoteLogging() async throws -> [String: Any] {
        try await callDict("logging.configure", params: ["endpoint": ""])
    }

    // MARK: - Read Loop

    private func readLoop() async {
        guard let conn = connection else { return }

        var lineBuffer = Data()

        while isConnected {
            do {
                let chunk = try conn.receive(maxLength: 4096)
                if chunk.isEmpty {
                    disconnect()
                    break
                }

                lineBuffer.append(chunk)

                while let newlineIndex = lineBuffer.firstIndex(of: 0x0A) {
                    let lineData = Data(lineBuffer[lineBuffer.startIndex..<newlineIndex])
                    lineBuffer = Data(lineBuffer[lineBuffer.index(after: newlineIndex)...])

                    guard let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else {
                        continue
                    }

                    if let id = json["id"] as? String {
                        // Response to a pending request
                        if let continuation = pendingRequests.removeValue(forKey: id) {
                            if let error = json["error"] as? [String: Any] {
                                continuation.resume(throwing: IPCError.rpcError(
                                    code: error["code"] as? Int ?? -1,
                                    message: error["message"] as? String ?? "Unknown error"
                                ))
                            } else {
                                // Re-serialize the result value as Data for Sendable safety
                                let resultValue = json["result"] as Any
                                let resultData = try JSONSerialization.data(
                                    withJSONObject: resultValue
                                )
                                continuation.resume(returning: resultData)
                            }
                        }
                    } else if let method = json["method"] as? String {
                        // Server notification
                        let paramsData: Data
                        if let params = json["params"] {
                            paramsData = (try? JSONSerialization.data(withJSONObject: params)) ?? Data()
                        } else {
                            paramsData = Data()
                        }
                        for handler in notificationHandlers {
                            handler(method, paramsData)
                        }
                    }
                }
            } catch {
                if isConnected {
                    disconnect()
                }
                break
            }
        }
    }
}

// MARK: - Socket Wrapper

private final class NWConnectionWrapper: @unchecked Sendable {
    private let fd: Int32

    init(fd: Int32) {
        self.fd = fd
    }

    func send(_ data: Data) throws {
        try data.withUnsafeBytes { buffer in
            guard let ptr = buffer.baseAddress else { return }
            let sent = Darwin.send(fd, ptr, buffer.count, 0)
            if sent < 0 {
                throw IPCError.sendFailed(errno)
            }
        }
    }

    func receive(maxLength: Int) throws -> Data {
        var buffer = [UInt8](repeating: 0, count: maxLength)
        let received = Darwin.recv(fd, &buffer, maxLength, 0)
        if received < 0 {
            throw IPCError.receiveFailed(errno)
        }
        return Data(buffer[0..<received])
    }

    func close() {
        Darwin.close(fd)
    }
}

// MARK: - Errors

enum IPCError: Error, LocalizedError {
    case notConnected
    case disconnected
    case connectionFailed(String)
    case sendFailed(Int32)
    case receiveFailed(Int32)
    case rpcError(code: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .notConnected: return "Not connected to proxy daemon"
        case .disconnected: return "Connection to proxy daemon lost"
        case .connectionFailed(let msg): return "Connection failed: \(msg)"
        case .sendFailed(let err): return "Send failed (errno \(err))"
        case .receiveFailed(let err): return "Receive failed (errno \(err))"
        case .rpcError(_, let msg): return "RPC error: \(msg)"
        }
    }
}
