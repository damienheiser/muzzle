import SwiftUI

/// Ad Blocker management view — controls the DNS blocking daemon,
/// manages blocklists, whitelist, and displays blocking statistics.
struct AdBlockerView: View {
    @State private var isEnabled = false
    @State private var isLoading = false
    @State private var totalBlocked = 0
    @State private var totalDomains = 0
    @State private var blockRate = "0%"
    @State private var whitelistDomain = ""
    @State private var whitelist: [String] = []
    @State private var errorMessage: String?

    private let ipc = ProxyIPCClient.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.title2)
                    .foregroundColor(.purple)
                Text("Ad Blocker")
                    .font(DS.Fonts.title)

                Spacer()

                // Stats pills
                HStack(spacing: DS.Spacing.sm) {
                    statPill("Domains", "\(totalDomains)", .blue)
                    statPill("Blocked", "\(totalBlocked)", .red)
                    statPill("Block Rate", blockRate, .green)
                }

                Toggle("Enabled", isOn: $isEnabled)
                    .toggleStyle(.switch)
                    .onChange(of: isEnabled) {
                        // Toggle DNS blocking daemon
                    }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)

            Divider()

            HSplitView {
                // Left: Blocklist sources
                blocklistSourcesView
                    .frame(minWidth: 400)

                // Right: Whitelist + controls
                whitelistView
                    .frame(minWidth: 260, idealWidth: 300)
            }
        }
    }

    private var blocklistSourcesView: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Blocklist Sources")
                .font(DS.Fonts.sectionTitle)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.md)

            ScrollView {
                LazyVStack(spacing: DS.Spacing.xs) {
                    sourceRow("StevenBlack Unified", "ads", true, "~80K domains")
                    sourceRow("AdGuard DNS", "ads", true, "~60K domains")
                    sourceRow("Peter Lowe's List", "ads", true, "~3K domains")
                    sourceRow("Malware Domains", "malware", true, "~20K domains")
                    sourceRow("NoTracking", "tracking", true, "~30K domains")
                    sourceRow("EasyPrivacy", "tracking", true, "~15K domains")
                    sourceRow("Dan Pollock's hosts", "ads", true, "~15K domains")
                    sourceRow("OISD Basic", "ads", true, "~100K domains")
                    sourceRow("URLhaus Malware", "malware", true, "~10K domains")
                    sourceRow("Phishing Army", "malware", true, "~5K domains")
                }
                .padding(.horizontal, DS.Spacing.md)
            }

            Divider()

            // Update button
            HStack {
                Button("Update All Lists") {
                    // Trigger blocklist update
                }
                .buttonStyle(.borderedProminent)

                Spacer()

                Text("Last updated: Never")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(DS.Spacing.md)
        }
    }

    private func sourceRow(_ name: String, _ category: String, _ enabled: Bool, _ count: String) -> some View {
        HStack {
            Toggle("", isOn: .constant(enabled))
                .toggleStyle(.checkbox)
                .labelsHidden()

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.callout)
                Text(count)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Text(category)
                .font(.system(size: 9, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(categoryColor(category).opacity(0.15))
                .foregroundColor(categoryColor(category))
                .cornerRadius(3)
        }
        .padding(.vertical, 4)
    }

    private var whitelistView: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("Whitelist")
                .font(DS.Fonts.sectionTitle)
                .padding(.top, DS.Spacing.md)

            HStack {
                TextField("domain.com", text: $whitelistDomain)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)

                Button("Add") {
                    if !whitelistDomain.isEmpty {
                        whitelist.append(whitelistDomain)
                        whitelistDomain = ""
                    }
                }
                .controlSize(.small)
            }

            if whitelist.isEmpty {
                Text("No whitelisted domains")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, DS.Spacing.lg)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(whitelist, id: \.self) { domain in
                            HStack {
                                Text(domain)
                                    .font(.system(.caption, design: .monospaced))
                                Spacer()
                                Button(action: {
                                    whitelist.removeAll { $0 == domain }
                                }) {
                                    Image(systemName: "xmark.circle")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }

            Spacer()

            // Block page info
            GroupBox("Block Page") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("When a domain is blocked, users see a custom block page with:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("  Light/dark mode support")
                        .font(.caption)
                    Text("  Temporary unblock controls")
                        .font(.caption)
                    Text("  Blocking statistics")
                        .font(.caption)
                    Text("  Noscript fallback")
                        .font(.caption)
                }
                .padding(.vertical, DS.Spacing.xs)
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.bottom, DS.Spacing.md)
    }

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

    private func categoryColor(_ category: String) -> Color {
        switch category {
        case "ads": return .orange
        case "tracking": return .purple
        case "malware": return .red
        case "social": return .blue
        default: return .gray
        }
    }
}
