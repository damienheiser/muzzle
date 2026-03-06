import SwiftUI

struct PFRulesView: View {
    @StateObject private var viewModel = FirewallViewModel()
    @State private var searchText = ""

    var filteredRules: [FirewallRule] {
        guard let rules = viewModel.pfState?.rules else { return [] }
        if searchText.isEmpty { return rules }
        let lowered = searchText.lowercased()
        return rules.filter { $0.rawLine.lowercased().contains(lowered) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("PF Firewall Rules")
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    Text("\(viewModel.pfState?.rules.count ?? 0) rules loaded")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // PF toggle
                HStack(spacing: DS.Spacing.md) {
                    Circle()
                        .fill(viewModel.pfState?.enabled == true ? DS.Colors.success : DS.Colors.error)
                        .frame(width: 10, height: 10)
                    Text(viewModel.pfState?.enabled == true ? "PF Enabled" : "PF Disabled")
                        .font(DS.Fonts.detail)

                    Button(viewModel.pfState?.enabled == true ? "Disable" : "Enable") {
                        Task {
                            if viewModel.pfState?.enabled == true {
                                await viewModel.disablePF()
                            } else {
                                await viewModel.enablePF()
                            }
                        }
                    }
                    .controlSize(.small)
                }

                Divider().frame(height: 20)

                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Filter rules...", text: $searchText)
                        .textFieldStyle(.plain)
                        .frame(width: 180)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

                Button {
                    Task { await viewModel.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh")
            }
            .padding(DS.Spacing.lg)

            Divider()

            // Rules table
            if viewModel.isLoading {
                ProgressView("Loading rules...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredRules) {
                    TableColumn("Action") { rule in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(rule.action == "pass" ? DS.Colors.success : DS.Colors.error)
                                .frame(width: 8, height: 8)
                            Text(rule.displayAction)
                                .font(DS.Fonts.mono)
                        }
                    }
                    .width(min: 60, ideal: 80)

                    TableColumn("Dir") { rule in
                        Text(rule.displayDirection)
                            .font(DS.Fonts.detail)
                    }
                    .width(min: 60, ideal: 80)

                    TableColumn("Proto") { rule in
                        Text(rule.proto)
                            .font(DS.Fonts.mono)
                    }
                    .width(min: 40, ideal: 60)

                    TableColumn("From") { rule in
                        Text(rule.from)
                            .font(DS.Fonts.monoSmall)
                            .lineLimit(1)
                    }
                    .width(min: 80, ideal: 120)

                    TableColumn("To") { rule in
                        Text(rule.to)
                            .font(DS.Fonts.monoSmall)
                            .lineLimit(1)
                    }
                    .width(min: 80, ideal: 120)

                    TableColumn("Port") { rule in
                        Text(rule.port ?? "-")
                            .font(DS.Fonts.mono)
                    }
                    .width(min: 50, ideal: 70)

                    TableColumn("Raw Rule") { rule in
                        Text(rule.rawLine)
                            .font(DS.Fonts.monoSmall)
                            .lineLimit(1)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Error
            if let error = viewModel.lastError {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.Colors.warning)
                    Text(error)
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(DS.Spacing.md)
                .background(.red.opacity(0.05))
            }
        }
        .task { await viewModel.refresh() }
    }
}
