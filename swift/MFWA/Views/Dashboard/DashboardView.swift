import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appViewModel: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Text("Dashboard")
                            .font(DS.Fonts.pageTitle)
                            .fontWeight(.bold)
                        Text("Firewall status at a glance")
                            .font(DS.Fonts.detail)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await appViewModel.refreshFirewallState() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .disabled(appViewModel.isLoading)
                }

                // Status Cards
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: DS.Spacing.lg),
                    GridItem(.flexible(), spacing: DS.Spacing.lg),
                    GridItem(.flexible(), spacing: DS.Spacing.lg),
                    GridItem(.flexible(), spacing: DS.Spacing.lg),
                ], spacing: DS.Spacing.lg) {
                    StatusCard(
                        title: "PF Firewall",
                        icon: "flame.fill",
                        value: appViewModel.pfState?.enabled == true ? "Active" : "Inactive",
                        color: appViewModel.pfState?.enabled == true ? .green : .red
                    )

                    StatusCard(
                        title: "ALF Firewall",
                        icon: "app.badge.checkmark",
                        value: appViewModel.alfState?.enabled == true ? "Active" : "Inactive",
                        color: appViewModel.alfState?.enabled == true ? .green : .red
                    )

                    StatusCard(
                        title: "PF Rules",
                        icon: "list.bullet",
                        value: "\(appViewModel.pfState?.rules.count ?? 0)",
                        color: .blue
                    )

                    StatusCard(
                        title: "Active States",
                        icon: "point.3.connected.trianglepath.dotted",
                        value: "\(appViewModel.pfState?.stats.statesCount ?? 0)",
                        color: .teal
                    )
                }

                // ALF Details
                if let alf = appViewModel.alfState {
                    VStack(alignment: .leading, spacing: DS.Spacing.md) {
                        Text("Application Layer Firewall")
                            .font(DS.Fonts.sectionTitle)
                            .fontWeight(.semibold)

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: DS.Spacing.lg),
                            GridItem(.flexible(), spacing: DS.Spacing.lg),
                            GridItem(.flexible(), spacing: DS.Spacing.lg),
                        ], spacing: DS.Spacing.lg) {
                            StatusCard(
                                title: "Stealth Mode",
                                icon: "eye.slash.fill",
                                value: alf.stealthMode ? "On" : "Off",
                                color: alf.stealthMode ? .purple : .secondary
                            )
                            StatusCard(
                                title: "Block All",
                                icon: "xmark.shield.fill",
                                value: alf.blockAll ? "On" : "Off",
                                color: alf.blockAll ? .red : .secondary
                            )
                            StatusCard(
                                title: "App Rules",
                                icon: "app.badge",
                                value: "\(alf.appRules.count)",
                                color: .orange
                            )
                        }
                    }
                }

                // Quick Actions
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    Text("Quick Actions")
                        .font(DS.Fonts.sectionTitle)
                        .fontWeight(.semibold)

                    LazyVGrid(columns: [
                        GridItem(.flexible(), spacing: DS.Spacing.md),
                        GridItem(.flexible(), spacing: DS.Spacing.md),
                        GridItem(.flexible(), spacing: DS.Spacing.md),
                    ], spacing: DS.Spacing.md) {
                        QuickActionCard(
                            title: "Browse Outcomes",
                            icon: "wand.and.stars",
                            subtitle: "\(appViewModel.outcomeCount) available",
                            color: .purple
                        ) {
                            appViewModel.selectedItem = .outcomes
                        }

                        QuickActionCard(
                            title: "View Services",
                            icon: "list.bullet.rectangle.portrait",
                            subtitle: "\(appViewModel.serviceCount) cataloged",
                            color: .blue
                        ) {
                            appViewModel.selectedItem = .services
                        }

                        QuickActionCard(
                            title: "Active Connections",
                            icon: "point.3.connected.trianglepath.dotted",
                            subtitle: "Live connection table",
                            color: .teal
                        ) {
                            appViewModel.selectedItem = .activeConnections
                        }
                    }
                }

                // Error display
                if let error = appViewModel.lastError {
                    HStack(spacing: DS.Spacing.sm) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(DS.Colors.warning)
                        Text(error)
                            .font(DS.Fonts.detail)
                            .foregroundStyle(.secondary)
                    }
                    .padding(DS.Spacing.md)
                    .background(.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(DS.Spacing.xl)
        }
    }
}

// MARK: - Status Card

struct StatusCard: View {
    let title: String
    let icon: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: DS.Icons.card))
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(DS.Fonts.sectionTitle)
                .fontWeight(.bold)
            Text(title)
                .font(DS.Fonts.badge)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }
}

// MARK: - Quick Action Card

struct QuickActionCard: View {
    let title: String
    let icon: String
    let subtitle: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: DS.Icons.outcomeCard))
                    .foregroundStyle(color)
                Text(title)
                    .font(DS.Fonts.cardTitle)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }
}
