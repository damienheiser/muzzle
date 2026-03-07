import Foundation

/// A traffic entry received from the proxy daemon via IPC.
struct TrafficLogEntry: Identifiable, Sendable {
    let id: String
    let timestamp: Date
    let dstHost: String
    let dstPort: Int
    let method: String
    let url: String
    let statusCode: Int
    let contentType: String
    let requestSize: Int
    let responseSize: Int
    let serviceName: String
    let detections: [TrafficDetection]
    let blocked: Bool

    var hasDetections: Bool { !detections.isEmpty }

    var maxSeverity: TrafficSeverity? {
        detections.map(\.severity).max()
    }

    static func from(dict: [String: Any]) -> TrafficLogEntry {
        let detections = (dict["detections"] as? [[String: Any]] ?? []).map {
            TrafficDetection.from(dict: $0)
        }
        let ts = dict["timestamp"] as? TimeInterval ?? 0
        return TrafficLogEntry(
            id: dict["id"] as? String ?? UUID().uuidString,
            timestamp: Date(timeIntervalSince1970: ts),
            dstHost: dict["dst_host"] as? String ?? "",
            dstPort: dict["dst_port"] as? Int ?? 0,
            method: dict["method"] as? String ?? "",
            url: dict["url"] as? String ?? "",
            statusCode: dict["status_code"] as? Int ?? 0,
            contentType: dict["content_type"] as? String ?? "",
            requestSize: dict["request_size"] as? Int ?? 0,
            responseSize: dict["response_size"] as? Int ?? 0,
            serviceName: dict["service_name"] as? String ?? "",
            detections: detections,
            blocked: dict["blocked"] as? Bool ?? false
        )
    }
}

struct TrafficDetection: Identifiable, Sendable {
    let id = UUID()
    let ruleId: String
    let category: String
    let severity: TrafficSeverity
    let description: String
    let matchedContent: String

    static func from(dict: [String: Any]) -> TrafficDetection {
        TrafficDetection(
            ruleId: dict["rule_id"] as? String ?? "",
            category: dict["category"] as? String ?? "unknown",
            severity: TrafficSeverity(rawValue: dict["severity"] as? String ?? "low") ?? .low,
            description: dict["description"] as? String ?? "",
            matchedContent: dict["matched_content"] as? String ?? ""
        )
    }
}

enum TrafficSeverity: String, Comparable, Sendable {
    case low
    case medium
    case high
    case critical

    private var order: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        case .critical: return 3
        }
    }

    static func < (lhs: TrafficSeverity, rhs: TrafficSeverity) -> Bool {
        lhs.order < rhs.order
    }
}

/// Statistics from the proxy daemon's ring buffer.
struct TrafficBufferStats: Sendable {
    let capacity: Int
    let size: Int
    let totalLogged: Int
    let totalBlocked: Int
    let totalDetections: Int
    let entriesPerSecond: Double

    static func from(dict: [String: Any]) -> TrafficBufferStats {
        TrafficBufferStats(
            capacity: dict["capacity"] as? Int ?? 0,
            size: dict["size"] as? Int ?? 0,
            totalLogged: dict["total_logged"] as? Int ?? 0,
            totalBlocked: dict["total_blocked"] as? Int ?? 0,
            totalDetections: dict["total_detections"] as? Int ?? 0,
            entriesPerSecond: dict["entries_per_second"] as? Double ?? 0
        )
    }
}
