import Foundation

// MARK: - Execution Context

/// Holds user-selected option values and parameter inputs for an outcome execution.
struct ExecutionContext: Sendable {
    let outcome: Outcome
    let optionValues: [String: OptionDefault]
    let parameterValues: [String: String]

    /// Resolve a template string like "{{block_diagnostics}}" against option values.
    func resolveTemplate(_ template: String) -> String {
        var result = template
        for (key, value) in optionValues {
            result = result.replacingOccurrences(of: "{{\(key)}}", with: value.stringValue)
        }
        for (key, value) in parameterValues {
            result = result.replacingOccurrences(of: "{{\(key)}}", with: value)
        }
        return result
    }

    /// Check if a conditional expression evaluates to true.
    func evaluateConditional(_ conditional: String?) -> Bool {
        guard let cond = conditional else { return true }
        let resolved = resolveTemplate(cond)
        // "true" or "1" means execute; "false" or "0" means skip
        return resolved.lowercased() == "true" || resolved == "1"
    }
}

// MARK: - Execution Result

struct ExecutionResult: Identifiable, Sendable {
    let id = UUID()
    let outcome: Outcome
    let stepResults: [StepResult]
    let timestamp: Date
    let duration: TimeInterval
    let success: Bool
    let error: String?

    var failedSteps: [StepResult] {
        stepResults.filter { !$0.success }
    }
}

struct StepResult: Identifiable, Sendable {
    let id = UUID()
    let stepIndex: Int
    let stepType: String
    let success: Bool
    let message: String
    let skipped: Bool
    let commandResult: CommandResult?
}

// MARK: - Execution History

struct ExecutionRecord: Identifiable, Sendable {
    let id = UUID()
    let outcomeId: String
    let outcomeName: String
    let category: OutcomeCategory
    let risk: RiskLevel
    let timestamp: Date
    let success: Bool
    let stepCount: Int
    let failedCount: Int
    let duration: TimeInterval
    /// Snapshot of PF rules before execution — for rollback
    let previousRules: String?
}

// MARK: - Notification Decision

enum NotificationDecision: Sendable {
    case allow
    case block
    case dismiss
    case allowTemporarily(TimeInterval)
}

struct PendingNotification: Identifiable, Sendable {
    let id = UUID()
    let outcome: Outcome
    let context: ExecutionContext
    let createdAt: Date
    let autoBlockAfter: TimeInterval

    var timeRemaining: TimeInterval {
        max(0, autoBlockAfter - Date().timeIntervalSince(createdAt))
    }

    var isExpired: Bool {
        timeRemaining <= 0
    }
}
