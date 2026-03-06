import Foundation
import Yams

/// Actor-isolated service that loads and queries the Apple service database from YAML files.
actor ServiceDatabase {
    static let shared = ServiceDatabase()

    private var services: [AppleService] = []
    private var loaded = false

    /// Load all service definitions from the services/ directory alongside the binary.
    func loadServices(from baseDir: URL? = nil) async throws {
        let servicesDir: URL

        if let base = baseDir {
            servicesDir = base
        } else {
            // Look for services/ directory relative to the executable
            let execURL = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[0])
            let projectRoot = execURL.deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
            servicesDir = projectRoot.appendingPathComponent("services")
        }

        guard FileManager.default.fileExists(atPath: servicesDir.path) else {
            // Fallback: try the hardcoded project path
            let fallback = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("services")
            if FileManager.default.fileExists(atPath: fallback.path) {
                try await loadFromDirectory(fallback)
            }
            return
        }

        try await loadFromDirectory(servicesDir)
    }

    private func loadFromDirectory(_ dir: URL) async throws {
        let fm = FileManager.default
        var loadedServices: [AppleService] = []

        // Scan category subdirectories
        let categories = ["essential", "telemetry", "optional", "user-app"]
        for category in categories {
            let categoryDir = dir.appendingPathComponent(category)
            guard fm.fileExists(atPath: categoryDir.path) else { continue }

            let contents = try fm.contentsOfDirectory(at: categoryDir, includingPropertiesForKeys: nil)
            for fileURL in contents where fileURL.pathExtension == "yaml" || fileURL.pathExtension == "yml" {
                // Skip schema.yaml
                guard fileURL.lastPathComponent != "schema.yaml" else { continue }
                do {
                    let data = try Data(contentsOf: fileURL)
                    let yaml = String(data: data, encoding: .utf8) ?? ""
                    let decoder = YAMLDecoder()
                    let service = try decoder.decode(AppleService.self, from: yaml)
                    loadedServices.append(service)
                } catch {
                    // Log but don't fail on individual parse errors
                    print("Warning: failed to parse \(fileURL.lastPathComponent): \(error)")
                }
            }
        }

        services = loadedServices
        loaded = true
    }

    // MARK: - Queries

    var allServices: [AppleService] {
        services
    }

    func service(named name: String) -> AppleService? {
        services.first { $0.name == name }
    }

    func services(inCategory category: ServiceCategory) -> [AppleService] {
        services.filter { $0.category == category }
    }

    func essentialServices() -> [AppleService] {
        services(inCategory: .essential)
    }

    func telemetryServices() -> [AppleService] {
        services(inCategory: .telemetry)
    }

    func serviceForBinary(_ path: String) -> AppleService? {
        services.first { $0.binaryPaths.contains(path) }
    }

    func searchServices(_ query: String) -> [AppleService] {
        let lowered = query.lowercased()
        return services.filter {
            $0.name.lowercased().contains(lowered) ||
            $0.description.lowercased().contains(lowered) ||
            $0.category.rawValue.lowercased().contains(lowered)
        }
    }

    var isLoaded: Bool { loaded }
    var serviceCount: Int { services.count }
}
