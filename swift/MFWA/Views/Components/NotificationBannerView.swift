import SwiftUI

/// In-app notification banner for "ask" policy outcomes.
/// Shows a countdown timer and auto-blocks when timer expires.
struct NotificationBannerView: View {
    let notification: PendingNotification
    let onAllow: () -> Void
    let onBlock: () -> Void
    let onDismiss: () -> Void

    @State private var timeRemaining: TimeInterval

    init(
        notification: PendingNotification,
        onAllow: @escaping () -> Void,
        onBlock: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.notification = notification
        self.onAllow = onAllow
        self.onBlock = onBlock
        self.onDismiss = onDismiss
        self._timeRemaining = State(initialValue: notification.autoBlockAfter)
    }

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon + Risk
            Image(systemName: notification.outcome.icon)
                .font(.system(size: DS.Icons.outcomeCard))
                .foregroundStyle(DS.Colors.riskColor(notification.outcome.risk))

            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(notification.outcome.name)
                    .font(DS.Fonts.cardTitle)
                    .fontWeight(.semibold)
                Text(notification.outcome.description)
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            // Timer
            VStack(spacing: 2) {
                Text(String(format: "%.0fs", max(0, timeRemaining)))
                    .font(DS.Fonts.mono)
                    .fontWeight(.bold)
                    .foregroundStyle(timeRemaining <= 5 ? DS.Colors.error : .primary)
                Text("auto-block")
                    .font(DS.Fonts.badgeSmall)
                    .foregroundStyle(.tertiary)
            }

            // Timer progress ring
            ZStack {
                Circle()
                    .stroke(.quaternary, lineWidth: 3)
                    .frame(width: 36, height: 36)
                Circle()
                    .trim(from: 0, to: max(0, timeRemaining / notification.autoBlockAfter))
                    .stroke(
                        timeRemaining <= 5 ? DS.Colors.error : DS.Colors.info,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .frame(width: 36, height: 36)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: timeRemaining)
            }

            // Action buttons
            VStack(spacing: DS.Spacing.xs) {
                Button("Allow") { onAllow() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .tint(.green)

                Button("Block") { onBlock() }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .tint(.red)
            }

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: DS.Icons.inline))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(DS.Spacing.lg)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius))
        .shadow(radius: 8)
        .onAppear { startTimer() }
    }

    private func startTimer() {
        Task {
            while timeRemaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                timeRemaining = max(0, timeRemaining - 1)
            }
        }
    }
}

// MARK: - Notification Overlay

/// Overlay that shows stacked notification banners at the top of the app.
struct NotificationOverlay: View {
    @ObservedObject var manager: NotificationManager

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            ForEach(manager.pendingNotifications) { notification in
                NotificationBannerView(
                    notification: notification,
                    onAllow: {
                        manager.resolveNotification(id: notification.id, decision: .allow)
                    },
                    onBlock: {
                        manager.resolveNotification(id: notification.id, decision: .block)
                    },
                    onDismiss: {
                        manager.resolveNotification(id: notification.id, decision: .dismiss)
                    }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: manager.pendingNotifications.count)
        .padding(DS.Spacing.lg)
    }
}
