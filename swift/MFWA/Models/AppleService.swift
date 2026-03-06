import Foundation

// MARK: - Apple Service Definition

/// Represents a macOS system service or daemon loaded from YAML.
struct AppleService: Identifiable, Codable, Sendable {
    var id: String { name }

    let name: String
    let binaryPaths: [String]
    let category: ServiceCategory
    let userInitiated: Bool
    let description: String
    let network: ServiceNetwork
    let notes: String?
    let references: [String]?

    enum CodingKeys: String, CodingKey {
        case name
        case binaryPaths = "binary_paths"
        case category
        case userInitiated = "user_initiated"
        case description, network, notes, references
    }
}

enum ServiceCategory: String, Codable, CaseIterable, Sendable {
    case essential
    case telemetry
    case optional
    case userApp = "user-app"
    case unknown
}

struct ServiceNetwork: Codable, Sendable {
    let requiresNetwork: Bool
    let listens: Bool
    let destinations: [String]?
    let ports: [ServicePort]?
    let protocols: [String]?

    enum CodingKeys: String, CodingKey {
        case requiresNetwork = "requires_network"
        case listens, destinations, ports, protocols
    }
}

struct ServicePort: Codable, Sendable {
    let port: Int
    let `protocol`: String
    let direction: String
    let purpose: String
}
