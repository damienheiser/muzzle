import SwiftUI

struct TrafficDashboardView: View {
    @StateObject private var viewModel = TrafficDashboardViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerBar

            Divider()

            if viewModel.isLoading {
                ProgressView("Connecting to proxy daemon...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !viewModel.isConnected {
                disconnectedView
            } else {
                HSplitView {
                    trafficList
                        .frame(minWidth: 500)

                    detailSidebar
                        .frame(minWidth: 280, idealWidth: 320)
                }
            }
        }
        .task {
            await viewModel.connect()
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "waveform.path.ecg")
                .font(.title2)
                .foregroundColor(.accentColor)

            Text("Traffic Monitor")
                .font(DS.Fonts.title)

            Spacer()

            // Stats pills
            if let stats = viewModel.stats {
                HStack(spacing: DS.Spacing.sm) {
                    statPill("Logged", "\(stats.totalLogged)", .blue)
                    statPill("Blocked", "\(stats.totalBlocked)", .red)
                    statPill("Detections", "\(stats.totalDetections)", .orange)
                    statPill("Rate", String(format: "%.1f/s", stats.entriesPerSecond), .green)
                }
            }

            // Connection indicator
            Circle()
                .fill(viewModel.isConnected ? .green : .red)
                .frame(width: 8, height: 8)

            Button(action: {
                Task {
                    if viewModel.isConnected {
                        await viewModel.disconnect()
                    } else {
                        await viewModel.connect()
                    }
                }
            }) {
                Image(systemName: viewModel.isConnected ? "stop.circle" : "play.circle")
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
    }

    // MARK: - Traffic List

    private var trafficList: some View {
        VStack(spacing: 0) {
            // Filter bar
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Filter hosts, URLs, services...", text: $viewModel.searchText)
                    .textFieldStyle(.plain)

                Divider().frame(height: 16)

                Toggle("Detections", isOn: $viewModel.showDetectionsOnly)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Toggle("Blocked", isOn: $viewModel.showBlockedOnly)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Spacer()

                Text("\(viewModel.filteredEntries.count) entries")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: { viewModel.clearEntries() }) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)

            Divider()

            // Column headers
            HStack(spacing: 0) {
                Text("Time").frame(width: 70, alignment: .leading)
                Text("Host").frame(minWidth: 150, alignment: .leading)
                Text("Method").frame(width: 50, alignment: .center)
                Text("Status").frame(width: 45, alignment: .center)
                Text("Size").frame(width: 60, alignment: .trailing)
                Text("Service").frame(width: 100, alignment: .leading)
                Text("Alerts").frame(width: 50, alignment: .center)
                Spacer()
            }
            .font(.caption.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, 4)

            Divider()

            // Entries
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.filteredEntries) { entry in
                        trafficRow(entry)
                        Divider().padding(.leading, DS.Spacing.md)
                    }
                }
            }
        }
    }

    private func trafficRow(_ entry: TrafficLogEntry) -> some View {
        HStack(spacing: 0) {
            Text(timeString(entry.timestamp))
                .font(.system(.caption, design: .monospaced))
                .frame(width: 70, alignment: .leading)

            Text(entry.dstHost)
                .font(.caption)
                .lineLimit(1)
                .frame(minWidth: 150, alignment: .leading)

            Text(entry.method)
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 50, alignment: .center)

            Text(entry.statusCode > 0 ? "\(entry.statusCode)" : "-")
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(statusColor(entry.statusCode))
                .frame(width: 45, alignment: .center)

            Text(formatBytes(entry.responseSize))
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .trailing)

            Text(entry.serviceName.isEmpty ? "-" : entry.serviceName)
                .font(.caption)
                .foregroundColor(entry.serviceName.isEmpty ? .secondary : .primary)
                .frame(width: 100, alignment: .leading)

            if entry.hasDetections {
                HStack(spacing: 2) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(severityColor(entry.maxSeverity ?? .low))
                    Text("\(entry.detections.count)")
                        .font(.caption2)
                }
                .frame(width: 50, alignment: .center)
            } else {
                Text("-")
                    .foregroundColor(.secondary)
                    .frame(width: 50, alignment: .center)
            }

            Spacer()

            if entry.blocked {
                Image(systemName: "nosign")
                    .font(.caption2)
                    .foregroundColor(.red)
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, 4)
        .background(entry.blocked ? Color.red.opacity(0.05) : Color.clear)
        .background(entry.hasDetections ? Color.orange.opacity(0.03) : Color.clear)
    }

    // MARK: - Detail Sidebar

    private var detailSidebar: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Recent Detections")
                .font(DS.Fonts.sectionTitle)
                .padding(.horizontal, DS.Spacing.md)

            if viewModel.detections.isEmpty {
                VStack(spacing: DS.Spacing.sm) {
                    Image(systemName: "checkmark.shield")
                        .font(.largeTitle)
                        .foregroundColor(.green)
                    Text("No detections")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: DS.Spacing.xs) {
                        ForEach(viewModel.detections) { detection in
                            detectionCard(detection)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.md)
                }
            }

            Divider()

            // Top hosts
            Text("Top Hosts")
                .font(DS.Fonts.sectionTitle)
                .padding(.horizontal, DS.Spacing.md)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(viewModel.topHosts, id: \.0) { host, count in
                        HStack {
                            Text(host)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Text("\(count)")
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, DS.Spacing.md)
                        .padding(.vertical, 2)
                    }
                }
            }
            .frame(maxHeight: 200)
        }
        .padding(.vertical, DS.Spacing.md)
    }

    // MARK: - Disconnected

    private var disconnectedView: some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: "antenna.radiowaves.left.and.right.slash")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("Proxy Daemon Not Connected")
                .font(DS.Fonts.title)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Text("Start the proxy daemon to monitor traffic:")
                .foregroundColor(.secondary)

            Text("mfwa-proxy --port 8080")
                .font(.system(.body, design: .monospaced))
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.sm)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(8)

            Button("Retry Connection") {
                Task { await viewModel.connect() }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Components

    private func statPill(_ label: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(.caption, design: .monospaced).weight(.medium))
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.1))
        .cornerRadius(4)
    }

    private func detectionCard(_ detection: TrafficDetection) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle()
                    .fill(severityColor(detection.severity))
                    .frame(width: 8, height: 8)
                Text(detection.ruleId)
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                Spacer()
                Text(detection.severity.rawValue.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(severityColor(detection.severity))
            }
            Text(detection.description)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .padding(DS.Spacing.sm)
        .background(Color.gray.opacity(0.08))
        .cornerRadius(6)
    }

    // MARK: - Helpers

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private func formatBytes(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes)B" }
        if bytes < 1024 * 1024 { return String(format: "%.1fK", Double(bytes) / 1024) }
        return String(format: "%.1fM", Double(bytes) / (1024 * 1024))
    }

    private func statusColor(_ code: Int) -> Color {
        switch code {
        case 200..<300: return .green
        case 300..<400: return .blue
        case 400..<500: return .orange
        case 500...: return .red
        default: return .secondary
        }
    }

    private func severityColor(_ severity: TrafficSeverity) -> Color {
        switch severity {
        case .low: return .blue
        case .medium: return .yellow
        case .high: return .orange
        case .critical: return .red
        }
    }
}
