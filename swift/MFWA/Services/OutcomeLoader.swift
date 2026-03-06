import Foundation
import Yams

/// Actor-isolated service for loading and querying outcome definitions from YAML.
actor OutcomeLoader {
    static let shared = OutcomeLoader()

    private var outcomes: [Outcome] = []
    private var loaded = false

    /// Load all outcome definitions from the outcomes/ directory.
    func loadOutcomes(from baseDir: URL? = nil) async throws {
        let outcomesDir: URL

        if let base = baseDir {
            outcomesDir = base
        } else {
            let execURL = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[0])
            let projectRoot = execURL.deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
            outcomesDir = projectRoot.appendingPathComponent("outcomes")
        }

        guard FileManager.default.fileExists(atPath: outcomesDir.path) else {
            return
        }

        try await loadFromDirectory(outcomesDir)
    }

    private func loadFromDirectory(_ dir: URL) async throws {
        let fm = FileManager.default
        var loadedOutcomes: [Outcome] = []

        let enumerator = fm.enumerator(
            at: dir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        while let fileURL = enumerator?.nextObject() as? URL {
            guard fileURL.pathExtension == "yaml" || fileURL.pathExtension == "yml" else { continue }
            guard fileURL.lastPathComponent != "schema.yaml" else { continue }

            do {
                let data = try Data(contentsOf: fileURL)
                let yaml = String(data: data, encoding: .utf8) ?? ""
                let decoder = YAMLDecoder()
                let parsed = try decoder.decode([Outcome].self, from: yaml)
                loadedOutcomes.append(contentsOf: parsed)
            } catch {
                print("Warning: failed to parse outcomes from \(fileURL.lastPathComponent): \(error)")
            }
        }

        outcomes = loadedOutcomes
        loaded = true
    }

    // MARK: - Queries

    var allOutcomes: [Outcome] {
        outcomes
    }

    func outcomes(inCategory category: OutcomeCategory) -> [Outcome] {
        outcomes.filter { $0.category == category }
    }

    func outcomes(forSubcategory subcategory: String) -> [Outcome] {
        outcomes.filter { $0.subcategory == subcategory }
    }

    func searchOutcomes(_ query: String) -> [Outcome] {
        let lowered = query.lowercased()
        return outcomes.filter {
            $0.name.lowercased().contains(lowered) ||
            $0.description.lowercased().contains(lowered) ||
            $0.subcategory.lowercased().contains(lowered)
        }
    }

    func safeOutcomes() -> [Outcome] {
        outcomes.filter { $0.risk == .safe }
    }

    func outcomesByCategory() -> [OutcomeCategory: [Outcome]] {
        Dictionary(grouping: outcomes, by: \.category)
    }

    var isLoaded: Bool { loaded }
    var outcomeCount: Int { outcomes.count }
}
