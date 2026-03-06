import SwiftUI

struct AtomicRuleEditorView: View {
    @State private var rule = AtomicPFRule()
    @State private var showPreview = true
    @State private var dryRunResult: String?
    @State private var dryRunSuccess: Bool?
    @State private var isApplying = false
    @State private var appliedRules: [AtomicPFRule] = []

    private let pfService = PfctlService()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Atomic Rule Editor")
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    Text("Build individual PF rules")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(DS.Spacing.lg)

            Divider()

            HSplitView {
                // Rule builder
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                        ruleBuilder
                        rulePreview
                        dryRunSection
                        actionButtons
                    }
                    .padding(DS.Spacing.xl)
                }
                .frame(minWidth: 400)

                // Applied rules list
                VStack(spacing: 0) {
                    HStack {
                        Text("Session Rules")
                            .font(DS.Fonts.sectionTitle)
                            .fontWeight(.semibold)
                        Spacer()
                        Text("\(appliedRules.count)")
                            .font(DS.Fonts.badge)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(DS.Spacing.lg)

                    Divider()

                    if appliedRules.isEmpty {
                        PlaceholderView(
                            title: "No Rules Yet",
                            icon: "list.bullet",
                            subtitle: "Build and apply rules on the left"
                        )
                    } else {
                        List {
                            ForEach(appliedRules) { applied in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(applied.ruleString)
                                        .font(DS.Fonts.mono)
                                    HStack(spacing: DS.Spacing.sm) {
                                        Text(applied.action.rawValue.uppercased())
                                            .font(DS.Fonts.badgeSmall)
                                            .fontWeight(.bold)
                                            .foregroundStyle(applied.action == .pass ? DS.Colors.success : DS.Colors.error)
                                        Text(applied.direction.displayName)
                                            .font(DS.Fonts.badgeSmall)
                                            .foregroundStyle(.secondary)
                                        if applied.proto != .any {
                                            Text(applied.proto.rawValue)
                                                .font(DS.Fonts.badgeSmall)
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
                .frame(minWidth: 300)
            }
        }
    }

    // MARK: - Rule Builder Form

    private var ruleBuilder: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Build Rule")
                .font(DS.Fonts.sectionTitle)
                .fontWeight(.semibold)

            // Action
            HStack {
                Text("Action")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                Picker("", selection: $rule.action) {
                    ForEach(PFAction.allCases, id: \.self) { action in
                        Text(action.rawValue.capitalized).tag(action)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Direction
            HStack {
                Text("Direction")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                Picker("", selection: $rule.direction) {
                    ForEach(PFDirection.allCases, id: \.self) { dir in
                        Text(dir.displayName).tag(dir)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Protocol
            HStack {
                Text("Protocol")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                Picker("", selection: $rule.proto) {
                    ForEach(PFProtocol.allCases, id: \.self) { proto in
                        Text(proto.rawValue).tag(proto)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Interface
            HStack {
                Text("Interface")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                TextField("e.g. en0, lo0 (optional)", text: Binding(
                    get: { rule.interface ?? "" },
                    set: { rule.interface = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
            }

            Divider()

            // From
            HStack {
                Text("From")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                TextField("any, IP, or CIDR", text: $rule.fromAddress)
                    .textFieldStyle(.roundedBorder)
                Text("port")
                    .font(DS.Fonts.badge)
                TextField("port", text: Binding(
                    get: { rule.fromPort ?? "" },
                    set: { rule.fromPort = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(width: 80)
            }

            // To
            HStack {
                Text("To")
                    .font(DS.Fonts.body)
                    .frame(width: 80, alignment: .leading)
                TextField("any, IP, or CIDR", text: $rule.toAddress)
                    .textFieldStyle(.roundedBorder)
                Text("port")
                    .font(DS.Fonts.badge)
                TextField("port", text: Binding(
                    get: { rule.toPort ?? "" },
                    set: { rule.toPort = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(width: 80)
            }

            // Options
            HStack(spacing: DS.Spacing.lg) {
                Toggle("Log", isOn: $rule.log)
                TextField("Flags (e.g. keep state)", text: Binding(
                    get: { rule.flags ?? "" },
                    set: { rule.flags = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
            }
        }
    }

    // MARK: - Preview

    private var rulePreview: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text("Rule Preview")
                .font(DS.Fonts.cardTitle)
                .fontWeight(.semibold)

            Text(rule.ruleString)
                .font(DS.Fonts.mono)
                .padding(DS.Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 8))
                .textSelection(.enabled)
        }
    }

    // MARK: - Dry Run

    private var dryRunSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if let result = dryRunResult {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: dryRunSuccess == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(dryRunSuccess == true ? DS.Colors.success : DS.Colors.error)
                    Text(dryRunSuccess == true ? "Syntax valid" : "Syntax error")
                        .font(DS.Fonts.detail)
                    Spacer()
                }

                if dryRunSuccess != true {
                    Text(result)
                        .font(DS.Fonts.monoSmall)
                        .foregroundStyle(DS.Colors.error)
                        .padding(DS.Spacing.sm)
                        .background(.red.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    // MARK: - Actions

    private var actionButtons: some View {
        HStack(spacing: DS.Spacing.md) {
            Button("Reset") {
                rule = AtomicPFRule()
                dryRunResult = nil
                dryRunSuccess = nil
            }

            Button("Dry Run") {
                Task { await dryRun() }
            }

            Spacer()

            Button {
                Task { await applyRule() }
            } label: {
                if isApplying {
                    ProgressView().controlSize(.small)
                    Text("Applying...")
                } else {
                    Label("Apply Rule", systemImage: "play.fill")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(rule.action == .pass ? DS.Colors.success : DS.Colors.error)
            .disabled(isApplying)
        }
    }

    // MARK: - Actions

    private func dryRun() async {
        do {
            let result = try await pfService.dryRun(rules: rule.ruleString)
            dryRunSuccess = result.succeeded
            dryRunResult = result.succeeded ? "Valid" : (result.stderr.isEmpty ? result.stdout : result.stderr)
        } catch {
            dryRunSuccess = false
            dryRunResult = error.localizedDescription
        }
    }

    private func applyRule() async {
        isApplying = true
        defer { isApplying = false }

        do {
            let existingRules = appliedRules.map(\.ruleString)
            let allRules = existingRules + [rule.ruleString]
            let ruleset = allRules.joined(separator: "\n")

            _ = try await pfService.loadAnchorRules(ruleset)
            appliedRules.append(rule)
            rule = AtomicPFRule() // Reset for next rule
            dryRunResult = nil
            dryRunSuccess = nil
        } catch {
            dryRunResult = "Apply failed: \(error.localizedDescription)"
            dryRunSuccess = false
        }
    }
}
