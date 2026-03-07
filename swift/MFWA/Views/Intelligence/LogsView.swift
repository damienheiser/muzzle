import SwiftUI

/// Unified log viewer showing proxy daemon logs, detection alerts,
/// and system events in a filterable, scrollable timeline.
struct LogsView: View {
    @StateObject private var viewModel = TrafficDashboardViewModel()
    @State private var logLevel: LogLevel = .all
    @State private var searchText = ""
    @State private var autoScroll = true

    enum LogLevel: String, CaseIterable {
        case all = "All"
        case detections = "Detections"
        case blocked = "Blocked"
        case errors = "Errors"
    }

    var filteredEntries: [TrafficLogEntry] {
        viewModel.entries.filter { entry in
            switch logLevel {
            case .all: return true
            case .detections: return entry.hasDetections
            case .blocked: return entry.blocked
            case .errors: return entry.statusCode >= 400
            }
        }.filter { entry in
            if searchText.isEmpty { return true }
            let q = searchText.lowercased()
            return entry.dstHost.lowercased().contains(q)
                || entry.url.lowercased().contains(q)
                || entry.serviceName.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                Text("Logs")
                    .font(DS.Fonts.title)

                Spacer()

                Picker("Level", selection: $logLevel) {
                    ForEach(LogLevel.allCases, id: \.self) { level in
                        Text(level.rawValue).tag(level)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)

                Toggle("Auto-scroll", isOn: $autoScroll)
                    .toggleStyle(.checkbox)
                    .font(.caption)

                Circle()
                    .fill(viewModel.isConnected ? .green : .red)
                    .frame(width: 8, height: 8)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search logs...", text: $searchText)
                    .textFieldStyle(.plain)
                Text("\(filteredEntries.count) entries")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)

            Divider()

            // Log entries
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(filteredEntries) { entry in
                            logLine(entry)
                                .id(entry.id)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.sm)
                }
                .onChange(of: filteredEntries.count) {
                    if autoScroll, let first = filteredEntries.first {
                        proxy.scrollTo(first.id, anchor: .top)
                    }
                }
            }
            .font(.system(.caption, design: .monospaced))
        }
        .task {
            await viewModel.connect()
            viewModel.startAutoRefresh(interval: 2)
        }
    }

    private func logLine(_ entry: TrafficLogEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(timestamp(entry.timestamp))
                .foregroundColor(.secondary)
                .frame(width: 70, alignment: .leading)

            // Severity indicator
            if let sev = entry.maxSeverity {
                Text(sevIcon(sev))
                    .frame(width: 14)
            } else if entry.blocked {
                Text("X")
                    .foregroundColor(.red)
                    .frame(width: 14)
            } else {
                Text(".")
                    .foregroundColor(.secondary)
                    .frame(width: 14)
            }

            // Method
            Text(entry.method.isEmpty ? "-" : entry.method)
                .foregroundColor(.blue)
                .frame(width: 40, alignment: .leading)

            // Status
            Text(entry.statusCode > 0 ? "\(entry.statusCode)" : "---")
                .foregroundColor(entry.statusCode >= 400 ? .red : .secondary)
                .frame(width: 30, alignment: .trailing)

            // Host + path
            Text(entry.dstHost)
                .foregroundColor(.primary)

            Text(truncatePath(entry.url))
                .foregroundColor(.secondary)
                .lineLimit(1)

            Spacer()

            // Service tag
            if !entry.serviceName.isEmpty {
                Text("[\(entry.serviceName)]")
                    .foregroundColor(.cyan)
            }

            // Detection count
            if entry.hasDetections {
                Text("!\(entry.detections.count)")
                    .foregroundColor(.orange)
                    .fontWeight(.bold)
            }
        }
        .padding(.vertical, 1)
        .background(
            entry.blocked ? Color.red.opacity(0.05) :
            entry.hasDetections ? Color.orange.opacity(0.03) :
            Color.clear
        )
    }

    private func timestamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private func sevIcon(_ sev: TrafficSeverity) -> String {
        switch sev {
        case .critical: return "C"
        case .high: return "H"
        case .medium: return "M"
        case .low: return "L"
        }
    }

    private func truncatePath(_ url: String) -> String {
        guard let urlObj = URL(string: url) else { return "" }
        let path = urlObj.path
        return path.count > 60 ? String(path.prefix(57)) + "..." : path
    }
}
