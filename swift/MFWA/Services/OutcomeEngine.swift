import Foundation

/// The Outcome Engine: executes compound outcome step sequences against PF/ALF.
///
/// Step types handled:
/// - pf_rule:               Add a PF rule to the mfwa anchor
/// - pf_block_destinations: Block outbound to domain patterns via PF
/// - pf_allow_destinations: Allow outbound to domain patterns via PF
/// - alf_block:             Block an app via ALF (socketfilterfw)
/// - alf_allow:             Allow an app via ALF
/// - alf_setting:           Change ALF settings (stealth, blockall, etc.)
/// - shell:                 Execute an arbitrary shell command (privileged)
/// - composite:             Reference another outcome by ID
///
/// Each step can have a `conditional` field that references option values.
/// Steps with conditionals that evaluate to false are skipped.
actor OutcomeEngine {
    private let pfService = PfctlService()
    private let alfService = ALFService()
    private let serviceDB = ServiceDatabase.shared
    private let shell = ShellExecutor.shared

    private var history: [ExecutionRecord] = []

    // MARK: - Execute Outcome

    func execute(context: ExecutionContext) async -> ExecutionResult {
        let start = Date()
        var stepResults: [StepResult] = []
        var allSuccess = true

        // Snapshot current rules for rollback capability
        let previousRules = try? await pfService.getRules()
            .map(\.rawLine)
            .joined(separator: "\n")

        // Build the complete PF ruleset from all pf_rule steps
        var pfRules: [String] = []
        // nonPfStepResults reserved for future composite step tracking

        for (index, step) in context.outcome.steps.enumerated() {
            // Check conditional
            let conditional = step.extra["conditional"]
            let condString: String? = {
                if case .string(let s) = conditional { return s }
                return nil
            }()

            if !context.evaluateConditional(condString) {
                stepResults.append(StepResult(
                    stepIndex: index,
                    stepType: step.type,
                    success: true,
                    message: "Skipped (conditional false)",
                    skipped: true,
                    commandResult: nil
                ))
                continue
            }

            switch step.type {
            case "pf_rule":
                let rule = buildPFRule(from: step, context: context)
                pfRules.append(rule)
                stepResults.append(StepResult(
                    stepIndex: index,
                    stepType: step.type,
                    success: true,
                    message: "Queued: \(rule)",
                    skipped: false,
                    commandResult: nil
                ))

            case "pf_block_destinations":
                let rules = buildBlockDestinationRules(from: step, context: context)
                pfRules.append(contentsOf: rules)
                stepResults.append(StepResult(
                    stepIndex: index,
                    stepType: step.type,
                    success: true,
                    message: "Queued \(rules.count) block rules",
                    skipped: false,
                    commandResult: nil
                ))

            case "pf_allow_destinations":
                let rules = buildAllowDestinationRules(from: step, context: context)
                pfRules.append(contentsOf: rules)
                stepResults.append(StepResult(
                    stepIndex: index,
                    stepType: step.type,
                    success: true,
                    message: "Queued \(rules.count) allow rules",
                    skipped: false,
                    commandResult: nil
                ))

            case "alf_block":
                let result = await executeALFBlock(step: step, context: context)
                stepResults.append(result)
                if !result.success { allSuccess = false }

            case "alf_allow":
                let result = await executeALFAllow(step: step, context: context)
                stepResults.append(result)
                if !result.success { allSuccess = false }

            case "alf_setting":
                let result = await executeALFSetting(step: step, index: index)
                stepResults.append(result)
                if !result.success { allSuccess = false }

            case "shell":
                let result = await executeShellStep(step: step, index: index, context: context)
                stepResults.append(result)
                if !result.success { allSuccess = false }

            default:
                // Unknown step type — log and continue
                stepResults.append(StepResult(
                    stepIndex: index,
                    stepType: step.type,
                    success: true,
                    message: "Unhandled step type: \(step.type) (skipped)",
                    skipped: true,
                    commandResult: nil
                ))
            }
        }

        // Apply all queued PF rules in one batch
        if !pfRules.isEmpty {
            let pfResult = await applyPFRules(pfRules)
            if !pfResult.success {
                allSuccess = false
                // Update the PF step results to reflect failure
                for i in 0..<stepResults.count {
                    if stepResults[i].stepType.hasPrefix("pf_") && !stepResults[i].skipped {
                        stepResults[i] = StepResult(
                            stepIndex: stepResults[i].stepIndex,
                            stepType: stepResults[i].stepType,
                            success: false,
                            message: pfResult.message,
                            skipped: false,
                            commandResult: pfResult.commandResult
                        )
                    }
                }
            }
        }

        let duration = Date().timeIntervalSince(start)

        // Record history
        let record = ExecutionRecord(
            outcomeId: context.outcome.id,
            outcomeName: context.outcome.name,
            category: context.outcome.category,
            risk: context.outcome.risk,
            timestamp: start,
            success: allSuccess,
            stepCount: context.outcome.steps.count,
            failedCount: stepResults.filter { !$0.success && !$0.skipped }.count,
            duration: duration,
            previousRules: previousRules
        )
        history.append(record)

        return ExecutionResult(
            outcome: context.outcome,
            stepResults: stepResults,
            timestamp: start,
            duration: duration,
            success: allSuccess,
            error: allSuccess ? nil : "Some steps failed"
        )
    }

    // MARK: - Rollback

    func rollback(record: ExecutionRecord) async -> Bool {
        guard let previousRules = record.previousRules else { return false }
        do {
            _ = try await pfService.loadAnchorRules(previousRules)
            return true
        } catch {
            return false
        }
    }

    // MARK: - History

    var executionHistory: [ExecutionRecord] { history }

    func clearHistory() { history.removeAll() }

    // MARK: - PF Rule Building

    private func buildPFRule(from step: OutcomeStep, context: ExecutionContext) -> String {
        var parts: [String] = []

        let action = stringValue(step.extra["action"]) ?? "block"
        parts.append(action)

        let direction = stringValue(step.extra["direction"]) ?? ""
        if !direction.isEmpty && direction != "both" {
            parts.append(direction)
        }

        if let iface = stringValue(step.extra["interface"]) {
            parts.append("on \(iface)")
        }

        if let proto = stringValue(step.extra["proto"]) {
            parts.append("proto \(proto)")
        }

        let target = stringValue(step.extra["target"])
        if let t = target, t != "all" {
            parts.append("from any to \(t)")
        } else if target == "all" {
            // For "block in all" / "pass out all" etc
            if !direction.isEmpty {
                parts.append("all")
            }
        }

        if let port = stringValue(step.extra["port"]) {
            // Only add port if we haven't already said "all"
            if target != "all" {
                parts.append("port \(port)")
            }
        }

        if let flags = stringValue(step.extra["flags"]) {
            parts.append(flags)
        }

        return context.resolveTemplate(parts.joined(separator: " "))
    }

    private func buildBlockDestinationRules(from step: OutcomeStep, context: ExecutionContext) -> [String] {
        guard case .array(let destinations) = step.extra["destinations"] else { return [] }
        return destinations.map { dest in
            let resolved = context.resolveTemplate(dest)
            // Domain patterns can't be used directly in PF — we use table references or
            // generate individual rules. For now, generate block rules per destination.
            return "block out quick to \(resolved)"
        }
    }

    private func buildAllowDestinationRules(from step: OutcomeStep, context: ExecutionContext) -> [String] {
        guard case .array(let destinations) = step.extra["destinations"] else { return [] }
        return destinations.map { dest in
            let resolved = context.resolveTemplate(dest)
            return "pass out quick to \(resolved)"
        }
    }

    // MARK: - ALF Execution

    private func executeALFBlock(step: OutcomeStep, context: ExecutionContext) async -> StepResult {
        let service = stringValue(step.extra["service"])
        let path = stringValue(step.extra["path"])

        // Resolve the binary path from service name
        let binaryPath: String?
        if let svc = service {
            let svcDef = await serviceDB.service(named: svc)
            binaryPath = svcDef?.binaryPaths.first ?? path
        } else {
            binaryPath = path
        }

        guard let binary = binaryPath else {
            return StepResult(
                stepIndex: 0, stepType: "alf_block",
                success: false, message: "No binary path for service: \(service ?? "nil")",
                skipped: false, commandResult: nil
            )
        }

        do {
            let result = try await alfService.blockApp(binary)
            return StepResult(
                stepIndex: 0, stepType: "alf_block",
                success: result.succeeded, message: "Blocked \(service ?? binary)",
                skipped: false, commandResult: result
            )
        } catch {
            return StepResult(
                stepIndex: 0, stepType: "alf_block",
                success: false, message: "Failed to block \(service ?? binary): \(error)",
                skipped: false, commandResult: nil
            )
        }
    }

    private func executeALFAllow(step: OutcomeStep, context: ExecutionContext) async -> StepResult {
        let service = stringValue(step.extra["service"])
        let path = stringValue(step.extra["path"])

        let binaryPath: String?
        if let svc = service {
            let svcDef = await serviceDB.service(named: svc)
            binaryPath = svcDef?.binaryPaths.first ?? path
        } else {
            binaryPath = path
        }

        guard let binary = binaryPath else {
            return StepResult(
                stepIndex: 0, stepType: "alf_allow",
                success: false, message: "No binary path for service: \(service ?? "nil")",
                skipped: false, commandResult: nil
            )
        }

        do {
            let result = try await alfService.allowApp(binary)
            return StepResult(
                stepIndex: 0, stepType: "alf_allow",
                success: result.succeeded, message: "Allowed \(service ?? binary)",
                skipped: false, commandResult: result
            )
        } catch {
            return StepResult(
                stepIndex: 0, stepType: "alf_allow",
                success: false, message: "Failed to allow \(service ?? binary): \(error)",
                skipped: false, commandResult: nil
            )
        }
    }

    private func executeALFSetting(step: OutcomeStep, index: Int) async -> StepResult {
        let key = stringValue(step.extra["key"]) ?? ""
        let value = step.extra["value"]

        do {
            switch key {
            case "stealthmode":
                let enabled = boolValue(value)
                _ = try await alfService.setStealthMode(enabled: enabled)
                return StepResult(
                    stepIndex: index, stepType: "alf_setting",
                    success: true, message: "Stealth mode: \(enabled ? "on" : "off")",
                    skipped: false, commandResult: nil
                )

            case "blockall":
                let enabled = boolValue(value)
                _ = try await alfService.setBlockAll(enabled: enabled)
                return StepResult(
                    stepIndex: index, stepType: "alf_setting",
                    success: true, message: "Block all: \(enabled ? "on" : "off")",
                    skipped: false, commandResult: nil
                )

            case "globalstate":
                let enabled = boolValue(value)
                if enabled {
                    _ = try await alfService.enable()
                } else {
                    _ = try await alfService.disable()
                }
                return StepResult(
                    stepIndex: index, stepType: "alf_setting",
                    success: true, message: "ALF: \(enabled ? "enabled" : "disabled")",
                    skipped: false, commandResult: nil
                )

            default:
                return StepResult(
                    stepIndex: index, stepType: "alf_setting",
                    success: false, message: "Unknown ALF setting: \(key)",
                    skipped: false, commandResult: nil
                )
            }
        } catch {
            return StepResult(
                stepIndex: index, stepType: "alf_setting",
                success: false, message: "ALF setting failed: \(error)",
                skipped: false, commandResult: nil
            )
        }
    }

    // MARK: - Shell Execution

    private func executeShellStep(step: OutcomeStep, index: Int, context: ExecutionContext) async -> StepResult {
        let command = stringValue(step.extra["command"]) ?? ""
        let resolved = context.resolveTemplate(command)
        let privileged = boolValue(step.extra["privileged"])

        do {
            let result: CommandResult
            if privileged {
                result = try await shell.executeWithPrivileges(resolved)
            } else {
                let parts = resolved.split(separator: " ", maxSplits: 1).map(String.init)
                let executable = parts.first ?? resolved
                let args = parts.count > 1 ? parts[1].split(separator: " ").map(String.init) : []
                result = try await shell.execute(executable, arguments: args)
            }
            return StepResult(
                stepIndex: index, stepType: "shell",
                success: result.succeeded, message: result.succeeded ? "OK" : result.stderr,
                skipped: false, commandResult: result
            )
        } catch {
            return StepResult(
                stepIndex: index, stepType: "shell",
                success: false, message: "Shell failed: \(error)",
                skipped: false, commandResult: nil
            )
        }
    }

    // MARK: - PF Batch Apply

    private func applyPFRules(_ rules: [String]) async -> StepResult {
        let ruleset = rules.joined(separator: "\n")

        // Dry-run first
        do {
            let dryResult = try await pfService.dryRun(rules: ruleset)
            if !dryResult.succeeded {
                return StepResult(
                    stepIndex: -1, stepType: "pf_batch",
                    success: false,
                    message: "Dry-run failed: \(dryResult.stderr)",
                    skipped: false, commandResult: dryResult
                )
            }
        } catch {
            return StepResult(
                stepIndex: -1, stepType: "pf_batch",
                success: false,
                message: "Dry-run error: \(error)",
                skipped: false, commandResult: nil
            )
        }

        // Apply to anchor
        do {
            let result = try await pfService.loadAnchorRules(ruleset)
            return StepResult(
                stepIndex: -1, stepType: "pf_batch",
                success: result.succeeded,
                message: result.succeeded ? "Applied \(rules.count) PF rules" : result.stderr,
                skipped: false, commandResult: result
            )
        } catch {
            return StepResult(
                stepIndex: -1, stepType: "pf_batch",
                success: false,
                message: "Apply error: \(error)",
                skipped: false, commandResult: nil
            )
        }
    }

    // MARK: - Helpers

    private func stringValue(_ value: StepValue?) -> String? {
        guard let v = value else { return nil }
        if case .string(let s) = v { return s }
        return nil
    }

    private func boolValue(_ value: StepValue?) -> Bool {
        guard let v = value else { return false }
        switch v {
        case .bool(let b): return b
        case .string(let s): return s.lowercased() == "true"
        case .int(let i): return i != 0
        default: return false
        }
    }
}
