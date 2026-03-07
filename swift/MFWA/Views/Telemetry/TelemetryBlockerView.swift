import SwiftUI

/// Dedicated telemetry blocker view with quick-execute buttons
/// and status tracking for all telemetry outcomes.
struct TelemetryBlockerView: View {
    @StateObject private var viewModel = TelemetryViewModel()
    @State private var selectedOutcome: Outcome?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                    statusBanner

                    if viewModel.isLoading {
                        ProgressView("Loading telemetry outcomes...")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                    } else {
                        if !viewModel.appleOutcomes.isEmpty {
                            outcomeSection("Apple Telemetry", icon: "apple.logo", outcomes: viewModel.appleOutcomes)
                        }
                        if !viewModel.thirdPartyOutcomes.isEmpty {
                            outcomeSection("Third-Party Tracking", icon: "globe", outcomes: viewModel.thirdPartyOutcomes)
                        }
                    }

                    if let error = viewModel.lastError {
                        errorBanner(error)
                    }
                }
                .padding(DS.Spacing.xl)
            }
        }
        .task { await viewModel.load() }
        .sheet(item: $selectedOutcome) { outcome in
            OutcomeExecutionView(outcome: outcome)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Telemetry Blocker")
                    .font(DS.Fonts.pageTitle)
                    .fontWeight(.bold)
                Text("\(viewModel.telemetryOutcomes.count) blocking presets")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Active blocks counter
            if viewModel.activeBlockCount > 0 {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "shield.checkered")
                        .foregroundStyle(DS.Colors.success)
                    Text("\(viewModel.activeBlockCount) active")
                        .font(DS.Fonts.badge)
                        .fontWeight(.semibold)
                        .foregroundStyle(DS.Colors.success)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(Color.green.opacity(0.1), in: Capsule())
            }
        }
        .padding(DS.Spacing.lg)
    }

    // MARK: - Status Banner

    private var statusBanner: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: viewModel.activeBlockCount > 0 ? "eye.slash.fill" : "eye.fill")
                .font(.system(size: DS.Icons.outcomeCard))
                .foregroundStyle(viewModel.activeBlockCount > 0 ? DS.Colors.success : .secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.activeBlockCount > 0 ? "Telemetry Blocking Active" : "No Blocks Active")
                    .font(DS.Fonts.cardTitle)
                    .fontWeight(.semibold)
                Text(viewModel.activeBlockCount > 0
                    ? "\(viewModel.activeBlockCount) telemetry endpoint group\(viewModel.activeBlockCount == 1 ? "" : "s") blocked this session"
                    : "Use the buttons below to block telemetry endpoints")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(DS.Spacing.lg)
        .background(
            (viewModel.activeBlockCount > 0 ? Color.green : Color.gray).opacity(0.08),
            in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius)
        )
    }

    // MARK: - Outcome Section

    private func outcomeSection(_ title: String, icon: String, outcomes: [Outcome]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(DS.Fonts.sectionTitle)
                    .fontWeight(.semibold)
                Text("(\(outcomes.count))")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.tertiary)
            }

            ForEach(outcomes) { outcome in
                telemetryRow(outcome)
            }
        }
    }

    private func telemetryRow(_ outcome: Outcome) -> some View {
        let isApplied = viewModel.isApplied(outcome)
        let isExecuting = viewModel.executingOutcomeId == outcome.id
        let hasOptions = outcome.options != nil && !(outcome.options?.isEmpty ?? true)

        return HStack(spacing: DS.Spacing.md) {
            // Icon
            Image(systemName: outcome.icon)
                .font(.system(size: DS.Icons.card))
                .foregroundStyle(isApplied ? DS.Colors.success : DS.Colors.categoryColor(outcome.category))
                .frame(width: 32)

            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(outcome.name)
                    .font(DS.Fonts.body)
                    .fontWeight(.medium)
                Text(outcome.description)
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            // Risk badge
            Text(outcome.risk.rawValue.uppercased())
                .font(DS.Fonts.badgeSmall)
                .fontWeight(.bold)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(DS.Colors.riskColor(outcome.risk).opacity(0.15), in: Capsule())
                .foregroundStyle(DS.Colors.riskColor(outcome.risk))

            // Customize button (for outcomes with options)
            if hasOptions {
                Button {
                    selectedOutcome = outcome
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: DS.Icons.inline))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Customize options before executing")
            }

            // Quick execute / remove button
            if isApplied {
                Button {
                    Task { await viewModel.removeBlock(outcome) }
                } label: {
                    Label("Remove", systemImage: "xmark")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.red)
            } else {
                Button {
                    Task { await viewModel.quickExecute(outcome) }
                } label: {
                    if isExecuting {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Block", systemImage: "shield.slash")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(DS.Colors.riskColor(outcome.risk))
                .disabled(isExecuting)
            }
        }
        .padding(DS.Spacing.md)
        .background(
            isApplied ? Color.green.opacity(0.05) : Color.clear,
            in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Card.cornerRadius)
                .stroke(isApplied ? Color.green.opacity(0.2) : Color.gray.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - Error

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(DS.Colors.error)
            Text(message)
                .font(DS.Fonts.detail)
            Spacer()
            Button("Dismiss") {
                viewModel.lastError = nil
            }
            .controlSize(.small)
        }
        .padding(DS.Spacing.md)
        .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}
