import SwiftUI

struct ALFRulesView: View {
    @StateObject private var viewModel = FirewallViewModel()
    @State private var searchText = ""

    var filteredRules: [ALFAppRule] {
        guard let rules = viewModel.alfState?.appRules else { return [] }
        if searchText.isEmpty { return rules }
        let lowered = searchText.lowercased()
        return rules.filter {
            $0.path.lowercased().contains(lowered) ||
            $0.appName.lowercased().contains(lowered)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Application Layer Firewall")
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    Text("\(viewModel.alfState?.appRules.count ?? 0) app rules")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // ALF toggles
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: DS.Spacing.md) {
                        Circle()
                            .fill(viewModel.alfState?.enabled == true ? DS.Colors.success : DS.Colors.error)
                            .frame(width: 10, height: 10)
                        Text(viewModel.alfState?.enabled == true ? "ALF Enabled" : "ALF Disabled")
                            .font(DS.Fonts.detail)
                        Button(viewModel.alfState?.enabled == true ? "Disable" : "Enable") {
                            Task {
                                if viewModel.alfState?.enabled == true {
                                    await viewModel.disableALF()
                                } else {
                                    await viewModel.enableALF()
                                }
                            }
                        }
                        .controlSize(.small)
                    }

                    HStack(spacing: DS.Spacing.sm) {
                        if let alf = viewModel.alfState {
                            Label(
                                alf.stealthMode ? "Stealth On" : "Stealth Off",
                                systemImage: alf.stealthMode ? "eye.slash.fill" : "eye"
                            )
                            .font(DS.Fonts.badge)
                            .foregroundStyle(alf.stealthMode ? .purple : .secondary)

                            Label(
                                alf.blockAll ? "Block All" : "Selective",
                                systemImage: alf.blockAll ? "xmark.shield" : "checkmark.shield"
                            )
                            .font(DS.Fonts.badge)
                            .foregroundStyle(alf.blockAll ? .red : .secondary)
                        }
                    }
                }

                Divider().frame(height: 20)

                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Filter apps...", text: $searchText)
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

            // App rules table
            if viewModel.isLoading {
                ProgressView("Loading ALF state...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredRules) {
                    TableColumn("Status") { rule in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(rule.allowed ? DS.Colors.success : DS.Colors.error)
                                .frame(width: 8, height: 8)
                            Text(rule.allowed ? "Allow" : "Block")
                                .font(DS.Fonts.mono)
                        }
                    }
                    .width(min: 60, ideal: 80)

                    TableColumn("Application") { rule in
                        Text(rule.appName)
                            .font(DS.Fonts.body)
                            .fontWeight(.medium)
                    }
                    .width(min: 120, ideal: 200)

                    TableColumn("Path") { rule in
                        Text(rule.path)
                            .font(DS.Fonts.monoSmall)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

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
