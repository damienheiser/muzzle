import Foundation

// MARK: - Atomic Rule Builder

/// A user-constructed PF rule from the atomic rule editor.
struct AtomicPFRule: Identifiable, Sendable {
    let id = UUID()
    var action: PFAction = .block
    var direction: PFDirection = .inbound
    var proto: PFProtocol = .any
    var interface: String?
    var fromAddress: String = "any"
    var fromPort: String?
    var toAddress: String = "any"
    var toPort: String?
    var flags: String?
    var log: Bool = false

    /// Generate the PF rule string.
    var ruleString: String {
        var parts: [String] = []

        parts.append(action.rawValue)
        parts.append(direction.pfValue)

        if log { parts.append("log") }

        if let iface = interface, !iface.isEmpty {
            parts.append("on \(iface)")
        }

        if proto != .any {
            parts.append("proto \(proto.rawValue)")
        }

        parts.append("from \(fromAddress)")
        if let fp = fromPort, !fp.isEmpty {
            parts.append("port \(fp)")
        }

        parts.append("to \(toAddress)")
        if let tp = toPort, !tp.isEmpty {
            parts.append("port \(tp)")
        }

        if let f = flags, !f.isEmpty {
            parts.append(f)
        }

        return parts.joined(separator: " ")
    }
}

enum PFAction: String, CaseIterable, Sendable {
    case pass
    case block
    case match
}

enum PFDirection: String, CaseIterable, Sendable {
    case inbound = "in"
    case outbound = "out"
    case both = "any"

    var pfValue: String {
        switch self {
        case .inbound: return "in"
        case .outbound: return "out"
        case .both: return ""
        }
    }

    var displayName: String {
        switch self {
        case .inbound: return "Inbound"
        case .outbound: return "Outbound"
        case .both: return "Both"
        }
    }
}

enum PFProtocol: String, CaseIterable, Sendable {
    case any
    case tcp
    case udp
    case icmp
    case icmp6
}
