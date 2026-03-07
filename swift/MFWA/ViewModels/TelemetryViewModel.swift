import SwiftUI

/// View model for the Telemetry Blocker — surfaces telemetry outcomes
/// with quick-execute capability and tracks blocking status.
@MainActor
final class TelemetryViewModel: ObservableObject {
    @Published var telemetryOutcomes: [Outcome] = []
    @Published var appliedOutcomes: Set<String> = []
    @Published var isLoading = false
    @Published var executingOutcomeId: String?
    @Published var lastError: String?

    private let loader = OutcomeLoader.shared
    private let engine = OutcomeEngine()

    /// Telemetry outcomes split by subcategory.
    var appleOutcomes: [Outcome] {
        telemetryOutcomes.filter { $0.subcategory == "apple" }
    }

    var thirdPartyOutcomes: [Outcome] {
        telemetryOutcomes.filter { $0.subcategory == "third_party" }
    }

    /// Count of applied blocks.
    var activeBlockCount: Int { appliedOutcomes.count }

    /// Whether a specific outcome is currently applied.
    func isApplied(_ outcome: Outcome) -> Bool {
        appliedOutcomes.contains(outcome.id)
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let all = await loader.allOutcomes
        telemetryOutcomes = all.filter { $0.category == .telemetry }
    }

    /// Quick-execute a telemetry outcome with default options.
    func quickExecute(_ outcome: Outcome) async {
        executingOutcomeId = outcome.id
        lastError = nil

        let context = ExecutionContext(
            outcome: outcome,
            optionValues: defaultOptions(for: outcome),
            parameterValues: [:]
        )

        let result = await engine.execute(context: context)

        if result.success {
            appliedOutcomes.insert(outcome.id)
        } else {
            lastError = "Failed: \(result.error ?? "unknown error")"
        }

        executingOutcomeId = nil
    }

    /// Remove a previously applied telemetry block by rolling back.
    func removeBlock(_ outcome: Outcome) async {
        let history = await engine.executionHistory
        guard let record = history.last(where: { $0.outcomeId == outcome.id }) else { return }
        let success = await engine.rollback(record: record)
        if success {
            appliedOutcomes.remove(outcome.id)
        }
    }

    /// Build default option values from outcome definition.
    private func defaultOptions(for outcome: Outcome) -> [String: OptionDefault] {
        guard let options = outcome.options else { return [:] }
        var values: [String: OptionDefault] = [:]
        for option in options {
            values[option.key] = option.default
        }
        return values
    }
}
