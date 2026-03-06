import SwiftUI

struct StatusBarView: View {
    @EnvironmentObject var appViewModel: AppViewModel

    var body: some View {
        HStack(spacing: DS.Spacing.lg) {
            // PF status
            statusBadge(
                icon: "flame.fill",
                label: "PF",
                active: appViewModel.pfState?.enabled ?? false
            )

            // ALF status
            statusBadge(
                icon: "app.badge.checkmark",
                label: "ALF",
                active: appViewModel.alfState?.enabled ?? false
            )

            Divider().frame(height: 12)

            // Rule count
            if let ruleCount = appViewModel.pfState?.rules.count {
                Label("\(ruleCount) rules", systemImage: "list.bullet")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }

            // State count
            if let stateCount = appViewModel.pfState?.stats.statesCount {
                Label("\(stateCount) states", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Services + Outcomes loaded
            Label("\(appViewModel.serviceCount) services", systemImage: "list.bullet.rectangle.portrait")
                .font(DS.Fonts.badge)
                .foregroundStyle(.secondary)

            Label("\(appViewModel.outcomeCount) outcomes", systemImage: "wand.and.stars")
                .font(DS.Fonts.badge)
                .foregroundStyle(.secondary)

            Divider().frame(height: 12)

            // Refresh button
            Button {
                Task { await appViewModel.refreshFirewallState() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: DS.Icons.inline))
            }
            .buttonStyle(.plain)
            .help("Refresh firewall state")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .frame(height: 28)
        .background(.bar)
    }

    private func statusBadge(icon: String, label: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
            Text(label)
                .font(DS.Fonts.badgeSmall)
            Circle()
                .fill(active ? DS.Colors.success : DS.Colors.error)
                .frame(width: 6, height: 6)
        }
        .foregroundStyle(active ? .primary : .secondary)
    }
}
