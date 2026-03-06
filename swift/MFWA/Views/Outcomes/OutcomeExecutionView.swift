import SwiftUI

/// Full-screen execution flow: configure options -> confirm -> execute -> results.
struct OutcomeExecutionView: View {
    let outcome: Outcome
    @StateObject private var viewModel = OutcomeExecutionViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            header

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                    // Description + Warning
                    descriptionSection

                    // Options (if any)
                    if let options = outcome.options, !options.isEmpty {
                        optionsSection(options)
                    }

                    // Parameters (if any)
                    if let params = outcome.parameters, !params.isEmpty {
                        parametersSection(params)
                    }

                    // Steps preview
                    stepsPreview

                    // Execution result
                    if let result = viewModel.lastResult {
                        resultSection(result)
                    }
                }
                .padding(DS.Spacing.xl)
            }

            Divider()

            // Action bar
            actionBar
        }
        .frame(minWidth: 550, minHeight: 500)
        .onAppear { viewModel.prepareOutcome(outcome) }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: outcome.icon)
                .font(.system(size: DS.Icons.outcomeCard))
                .foregroundStyle(DS.Colors.categoryColor(outcome.category))

            VStack(alignment: .leading, spacing: 2) {
                Text(outcome.name)
                    .font(DS.Fonts.pageTitle)
                    .fontWeight(.bold)
                HStack(spacing: DS.Spacing.sm) {
                    riskBadge
                    if outcome.reversible {
                        Label("Reversible", systemImage: "arrow.uturn.backward")
                            .font(DS.Fonts.badge)
                            .foregroundStyle(DS.Colors.success)
                    }
                    Text(outcome.category.rawValue.capitalized)
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.Spacing.lg)
    }

    private var riskBadge: some View {
        Text(outcome.risk.rawValue.uppercased())
            .font(DS.Fonts.badgeSmall)
            .fontWeight(.bold)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(DS.Colors.riskColor(outcome.risk).opacity(0.15), in: Capsule())
            .foregroundStyle(DS.Colors.riskColor(outcome.risk))
    }

    // MARK: - Description

    private var descriptionSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text(outcome.description)
                .font(DS.Fonts.body)

            if let warning = outcome.warning {
                HStack(alignment: .top, spacing: DS.Spacing.sm) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.Colors.warning)
                    Text(warning)
                        .font(DS.Fonts.detail)
                }
                .padding(DS.Spacing.md)
                .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - Options

    private func optionsSection(_ options: [OutcomeOption]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Options")
                .font(DS.Fonts.sectionTitle)
                .fontWeight(.semibold)

            ForEach(options) { option in
                optionRow(option)
            }
        }
    }

    @ViewBuilder
    private func optionRow(_ option: OutcomeOption) -> some View {
        switch option.type {
        case .toggle:
            toggleOption(option)
        case .picker:
            pickerOption(option)
        case .slider:
            // Slider not yet implemented — show as picker
            pickerOption(option)
        }
    }

    private func toggleOption(_ option: OutcomeOption) -> some View {
        let binding = Binding<Bool>(
            get: { viewModel.optionValues[option.key]?.boolValue ?? option.default.boolValue },
            set: { viewModel.setOption(option.key, value: .bool($0)) }
        )

        return Toggle(isOn: binding) {
            VStack(alignment: .leading, spacing: 2) {
                Text(option.label)
                    .font(DS.Fonts.body)
                if let desc = option.description {
                    Text(desc)
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(DS.Spacing.sm)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
    }

    private func pickerOption(_ option: OutcomeOption) -> some View {
        let binding = Binding<String>(
            get: { viewModel.optionValues[option.key]?.stringValue ?? option.default.stringValue },
            set: { viewModel.setOption(option.key, value: .string($0)) }
        )

        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(option.label)
                .font(DS.Fonts.body)
            if let desc = option.description {
                Text(desc)
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }
            if let choices = option.options {
                Picker("", selection: binding) {
                    ForEach(choices) { choice in
                        Text(choice.label).tag(choice.value)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(DS.Spacing.sm)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Parameters

    private func parametersSection(_ params: [OutcomeParameter]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Parameters")
                .font(DS.Fonts.sectionTitle)
                .fontWeight(.semibold)

            ForEach(params) { param in
                parameterRow(param)
            }
        }
    }

    @ViewBuilder
    private func parameterRow(_ param: OutcomeParameter) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(param.label)
                .font(DS.Fonts.body)

            switch param.type {
            case .textInput:
                TextField(
                    param.label,
                    text: Binding(
                        get: { viewModel.parameterValues[param.name] ?? "" },
                        set: { viewModel.setParameter(param.name, value: $0) }
                    )
                )
                .textFieldStyle(.roundedBorder)

            case .picker:
                if let choices = param.options {
                    Picker("", selection: Binding(
                        get: { viewModel.parameterValues[param.name] ?? "" },
                        set: { viewModel.setParameter(param.name, value: $0) }
                    )) {
                        ForEach(choices) { choice in
                            Text(choice.label).tag(choice.value)
                        }
                    }
                    .pickerStyle(.segmented)
                }

            case .toggle:
                Toggle(
                    param.label,
                    isOn: Binding(
                        get: { viewModel.parameterValues[param.name] == "true" },
                        set: { viewModel.setParameter(param.name, value: $0 ? "true" : "false") }
                    )
                )

            case .appPicker:
                TextField(
                    "App path (e.g. /Applications/Foo.app)",
                    text: Binding(
                        get: { viewModel.parameterValues[param.name] ?? "" },
                        set: { viewModel.setParameter(param.name, value: $0) }
                    )
                )
                .textFieldStyle(.roundedBorder)
            }
        }
        .padding(DS.Spacing.sm)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Steps Preview

    private var stepsPreview: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Text("Steps (\(outcome.steps.count))")
                    .font(DS.Fonts.sectionTitle)
                    .fontWeight(.semibold)
                Spacer()
                Text("Will execute in order")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.tertiary)
            }

            ForEach(Array(outcome.steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: DS.Spacing.sm) {
                    Text("\(index + 1)")
                        .font(DS.Fonts.monoSmall)
                        .frame(width: 24, height: 24)
                        .background(.blue.opacity(0.15), in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.type.replacingOccurrences(of: "_", with: " "))
                            .font(DS.Fonts.mono)
                            .fontWeight(.medium)

                        // Show key details
                        let details = stepDetails(step)
                        if !details.isEmpty {
                            Text(details)
                                .font(DS.Fonts.monoSmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }

                    Spacer()

                    // Conditional indicator
                    if step.extra["conditional"] != nil {
                        Image(systemName: "questionmark.circle")
                            .foregroundStyle(.orange)
                            .help("Conditional step — depends on option values")
                    }
                }
            }
        }
    }

    private func stepDetails(_ step: OutcomeStep) -> String {
        var parts: [String] = []
        for (key, value) in step.extra where key != "conditional" {
            switch value {
            case .string(let s): parts.append("\(key): \(s)")
            case .bool(let b): parts.append("\(key): \(b)")
            case .int(let i): parts.append("\(key): \(i)")
            case .array(let a): parts.append("\(key): [\(a.prefix(3).joined(separator: ", "))\(a.count > 3 ? "..." : "")]")
            }
        }
        return parts.joined(separator: "  ")
    }

    // MARK: - Result

    private func resultSection(_ result: ExecutionResult) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack {
                Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(result.success ? DS.Colors.success : DS.Colors.error)
                    .font(.title2)
                Text(result.success ? "Execution Complete" : "Execution Failed")
                    .font(DS.Fonts.sectionTitle)
                    .fontWeight(.semibold)
                Spacer()
                Text(String(format: "%.2fs", result.duration))
                    .font(DS.Fonts.mono)
                    .foregroundStyle(.secondary)
            }

            ForEach(result.stepResults) { step in
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: step.skipped ? "minus.circle" : (step.success ? "checkmark.circle.fill" : "xmark.circle.fill"))
                        .foregroundStyle(step.skipped ? .secondary : (step.success ? DS.Colors.success : DS.Colors.error))
                        .font(.system(size: DS.Icons.inline))

                    Text(step.stepType)
                        .font(DS.Fonts.mono)
                        .frame(width: 120, alignment: .leading)

                    Text(step.message)
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(
            (viewModel.lastResult?.success == true ? Color.green : Color.red).opacity(0.05),
            in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius)
        )
    }

    // MARK: - Action Bar

    private var actionBar: some View {
        HStack(spacing: DS.Spacing.lg) {
            if viewModel.lastResult != nil {
                Button("Dismiss") { dismiss() }
                    .controlSize(.large)

                if outcome.reversible {
                    Button {
                        Task { await viewModel.rollbackLast() }
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                    }
                    .controlSize(.large)
                }
            } else {
                Button("Cancel") { dismiss() }
                    .controlSize(.large)
            }

            Spacer()

            if viewModel.lastResult == nil {
                Button {
                    viewModel.executeOutcome(outcome)
                    viewModel.confirmExecution()
                } label: {
                    if viewModel.isExecuting {
                        ProgressView()
                            .controlSize(.small)
                            .padding(.trailing, 4)
                        Text("Executing...")
                    } else {
                        Label("Execute", systemImage: "play.fill")
                    }
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .tint(DS.Colors.riskColor(outcome.risk))
                .disabled(viewModel.isExecuting)
            }
        }
        .padding(DS.Spacing.lg)
    }
}
