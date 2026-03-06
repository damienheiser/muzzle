import SwiftUI

@MainActor
final class OutcomeExecutionViewModel: ObservableObject {
    @Published var isExecuting = false
    @Published var lastResult: ExecutionResult?
    @Published var showResult = false
    @Published var showConfirmation = false
    @Published var confirmationOutcome: Outcome?
    @Published var executionContext: ExecutionContext?

    // Option values for the current outcome being configured
    @Published var optionValues: [String: OptionDefault] = [:]
    @Published var parameterValues: [String: String] = [:]

    private let engine = OutcomeEngine()
    private let notificationManager = NotificationManager.shared

    // MARK: - Prepare Execution

    /// Initialize option values from outcome defaults.
    func prepareOutcome(_ outcome: Outcome) {
        optionValues = [:]
        parameterValues = [:]

        if let options = outcome.options {
            for option in options {
                optionValues[option.key] = option.default
            }
        }

        if let params = outcome.parameters {
            for param in params {
                parameterValues[param.name] = param.default ?? ""
            }
        }
    }

    /// Set an option value.
    func setOption(_ key: String, value: OptionDefault) {
        optionValues[key] = value
    }

    /// Set a parameter value.
    func setParameter(_ name: String, value: String) {
        parameterValues[name] = value
    }

    // MARK: - Execute

    /// Execute an outcome, respecting its notification policy.
    func executeOutcome(_ outcome: Outcome) {
        let context = ExecutionContext(
            outcome: outcome,
            optionValues: optionValues,
            parameterValues: parameterValues
        )

        let tier = notificationManager.evaluateOutcome(outcome, context: context)

        switch tier {
        case .silent:
            performExecution(context)

        case .banner:
            notificationManager.sendBannerNotification(for: outcome)
            notificationManager.requestDecision(for: outcome, context: context)
            // Also show inline for responsiveness
            confirmationOutcome = outcome
            executionContext = context
            showConfirmation = true

        case .inline:
            confirmationOutcome = outcome
            executionContext = context
            showConfirmation = true

        case .modal:
            confirmationOutcome = outcome
            executionContext = context
            showConfirmation = true

        case .remembered(let decision):
            switch decision {
            case .allow:
                performExecution(context)
            case .block, .dismiss:
                break // Don't execute
            case .allowTemporarily:
                performExecution(context)
            }
        }
    }

    /// Confirm and execute after user approval.
    func confirmExecution() {
        guard let context = executionContext else { return }
        showConfirmation = false
        performExecution(context)
    }

    /// Cancel a pending execution.
    func cancelExecution() {
        showConfirmation = false
        confirmationOutcome = nil
        executionContext = nil
    }

    // MARK: - Rollback

    func rollbackLast() async {
        let records = await engine.executionHistory
        guard let last = records.last else { return }
        let success = await engine.rollback(record: last)
        if success {
            // Show success toast via parent view model
        }
    }

    // MARK: - History

    func getHistory() async -> [ExecutionRecord] {
        await engine.executionHistory
    }

    // MARK: - Private

    private func performExecution(_ context: ExecutionContext) {
        isExecuting = true
        Task {
            let result = await engine.execute(context: context)
            self.lastResult = result
            self.isExecuting = false
            self.showResult = true
        }
    }
}
