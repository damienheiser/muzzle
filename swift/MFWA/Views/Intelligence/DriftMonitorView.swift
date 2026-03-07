import SwiftUI

/// Drift Monitor — detects when firewall state diverges from expected
/// configuration. Tracks PF rules, ALF settings, and network config
/// for unauthorized changes.
struct DriftMonitorView: View {
    @State private var driftEvents: [DriftEvent] = []
    @State private var isMonitoring = false
    @State private var lastCheck: Date?
    @State private var checkInterval: TimeInterval = 60

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                    .font(.title2)
                    .foregroundColor(.orange)
                Text("Drift Monitor")
                    .font(DS.Fonts.title)

                Spacer()

                if isMonitoring {
                    HStack(spacing: 4) {
                        Circle().fill(.green).frame(width: 8, height: 8)
                        Text("Monitoring")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if let last = lastCheck {
                    Text("Last check: \(timeAgo(last))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Button(isMonitoring ? "Stop" : "Start") {
                    isMonitoring.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(isMonitoring ? .red : .green)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            if driftEvents.isEmpty {
                VStack(spacing: DS.Spacing.lg) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    Text("No Drift Detected")
                        .font(DS.Fonts.title)
                    Text("The drift monitor watches for unauthorized changes\nto your firewall rules, ALF settings, and network configuration.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)

                    // What's monitored
                    GroupBox("Monitored Components") {
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                            monitoredItem("PF Rules", "Packet filter rule set changes")
                            monitoredItem("ALF Settings", "Application firewall state changes")
                            monitoredItem("Stealth Mode", "Stealth mode enable/disable")
                            monitoredItem("Network Config", "DNS, gateway, interface changes")
                            monitoredItem("Active Anchors", "PF anchor rule modifications")
                            monitoredItem("Proxy State", "MITM proxy daemon status")
                        }
                        .padding(.vertical, DS.Spacing.xs)
                    }
                    .frame(maxWidth: 400)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: DS.Spacing.sm) {
                        ForEach(driftEvents) { event in
                            driftCard(event)
                        }
                    }
                    .padding(DS.Spacing.lg)
                }
            }
        }
    }

    private func monitoredItem(_ title: String, _ description: String) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.caption)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout.weight(.medium))
                Text(description).font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func driftCard(_ event: DriftEvent) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: event.severity == .critical ? "exclamationmark.triangle.fill" : "arrow.triangle.2.circlepath")
                .foregroundColor(event.severity == .critical ? .red : .orange)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(event.component)
                        .font(.headline)
                    Text(event.severity.rawValue.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(event.severity == .critical ? Color.red : Color.orange)
                        .cornerRadius(3)
                    Spacer()
                    Text(timeAgo(event.timestamp))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text(event.description)
                    .font(.callout)

                if let expected = event.expected, let actual = event.actual {
                    HStack(spacing: DS.Spacing.md) {
                        VStack(alignment: .leading) {
                            Text("Expected").font(.caption2).foregroundColor(.secondary)
                            Text(expected).font(.system(.caption, design: .monospaced))
                        }
                        VStack(alignment: .leading) {
                            Text("Actual").font(.caption2).foregroundColor(.secondary)
                            Text(actual)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.red)
                        }
                    }
                }

                HStack {
                    Button("Restore") {
                        // Restore expected state
                    }
                    .controlSize(.small)

                    Button("Acknowledge") {
                        driftEvents.removeAll { $0.id == event.id }
                    }
                    .controlSize(.small)
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(Color.orange.opacity(0.05))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(0.2), lineWidth: 1)
        )
    }

    private func timeAgo(_ date: Date) -> String {
        let seconds = Int(-date.timeIntervalSinceNow)
        if seconds < 60 { return "\(seconds)s ago" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        return "\(seconds / 3600)h ago"
    }
}

// MARK: - Models

struct DriftEvent: Identifiable {
    let id = UUID()
    let timestamp: Date
    let component: String
    let description: String
    let severity: DriftSeverity
    let expected: String?
    let actual: String?

    enum DriftSeverity: String {
        case warning
        case critical
    }
}
