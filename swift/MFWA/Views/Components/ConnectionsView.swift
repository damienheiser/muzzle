import SwiftUI

struct ConnectionsView: View {
    @StateObject private var viewModel = FirewallViewModel()
    @State private var searchText = ""
    @State private var autoRefresh = false
    @State private var refreshTask: Task<Void, Never>?

    var filteredConnections: [ActiveConnection] {
        if searchText.isEmpty { return viewModel.connections }
        let lowered = searchText.lowercased()
        return viewModel.connections.filter {
            $0.destIP.contains(lowered) ||
            $0.destPort.contains(lowered) ||
            $0.sourceIP.contains(lowered) ||
            $0.proto.lowercased().contains(lowered) ||
            $0.state.lowercased().contains(lowered)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Active Connections")
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    Text("\(viewModel.connections.count) live connections")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Traffic stats
                if viewModel.trafficStats.bytesIn > 0 || viewModel.trafficStats.bytesOut > 0 {
                    HStack(spacing: DS.Spacing.md) {
                        Label(
                            formatBytes(viewModel.trafficStats.bytesIn),
                            systemImage: "arrow.down"
                        )
                        .foregroundStyle(.green)
                        Label(
                            formatBytes(viewModel.trafficStats.bytesOut),
                            systemImage: "arrow.up"
                        )
                        .foregroundStyle(.blue)
                    }
                    .font(DS.Fonts.detail)

                    Divider().frame(height: 20)
                }

                Toggle("Auto-refresh", isOn: $autoRefresh)
                    .toggleStyle(.switch)
                    .controlSize(.small)

                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Filter...", text: $searchText)
                        .textFieldStyle(.plain)
                        .frame(width: 140)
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

            // Connection table
            if viewModel.isLoading && viewModel.connections.isEmpty {
                ProgressView("Loading connections...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredConnections) {
                    TableColumn("Proto") { conn in
                        Text(conn.proto.uppercased())
                            .font(DS.Fonts.mono)
                            .fontWeight(.medium)
                    }
                    .width(min: 40, ideal: 50)

                    TableColumn("Source") { conn in
                        Text("\(conn.sourceIP):\(conn.sourcePort)")
                            .font(DS.Fonts.monoSmall)
                    }
                    .width(min: 120, ideal: 180)

                    TableColumn("Destination") { conn in
                        Text("\(conn.destIP):\(conn.destPort)")
                            .font(DS.Fonts.monoSmall)
                    }
                    .width(min: 120, ideal: 180)

                    TableColumn("State") { conn in
                        Text(conn.state)
                            .font(DS.Fonts.badge)
                            .foregroundStyle(stateColor(conn.state))
                    }
                    .width(min: 80, ideal: 120)

                    TableColumn("Age") { conn in
                        Text(conn.age.isEmpty ? "-" : conn.age)
                            .font(DS.Fonts.monoSmall)
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 50, ideal: 70)
                }
            }
        }
        .task { await viewModel.refresh() }
        .onChange(of: autoRefresh) { _, isOn in
            if isOn {
                refreshTask = Task {
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(Constants.Daemon.pollInterval))
                        await viewModel.refresh()
                    }
                }
            } else {
                refreshTask?.cancel()
                refreshTask = nil
            }
        }
        .onDisappear {
            refreshTask?.cancel()
        }
    }

    private func stateColor(_ state: String) -> Color {
        switch state.uppercased() {
        case "ESTABLISHED": return .green
        case "SYN_SENT", "SYN_RCVD": return .blue
        case "FIN_WAIT", "FIN_WAIT_1", "FIN_WAIT_2", "CLOSING": return .orange
        case "TIME_WAIT", "CLOSE_WAIT", "LAST_ACK": return .secondary
        case "SINGLE", "NO_TRAFFIC": return .secondary
        default: return .primary
        }
    }

    private func formatBytes(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .binary
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
