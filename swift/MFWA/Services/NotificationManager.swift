import Foundation
import UserNotifications

/// Manages the outcome notification/ask system.
///
/// 4-tier notification model:
/// - Silent: `open` policy outcomes execute without asking
/// - Banner: Low-risk `ask` outcomes show a macOS notification
/// - Inline: Medium-risk `ask` outcomes show an in-app banner with timer
/// - Modal: `restricted` or `critical` outcomes require explicit confirmation
///
/// Auto-block: `ask` notifications auto-block after 15 seconds by default.
/// Decision memory: remembers user choices for repeated scenarios.
@MainActor
final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()

    @Published var pendingNotifications: [PendingNotification] = []
    @Published var recentDecisions: [DecisionRecord] = []

    private let defaultAutoBlockInterval: TimeInterval = 15

    // MARK: - Evaluate & Route

    /// Decide how to handle an outcome based on its policy and risk.
    func evaluateOutcome(_ outcome: Outcome, context: ExecutionContext) -> NotificationTier {
        // Check decision memory first
        if let remembered = findRememberedDecision(for: outcome) {
            return .remembered(remembered)
        }

        switch outcome.defaultPolicy {
        case .open:
            return .silent
        case .ask:
            switch outcome.risk {
            case .safe, .low:
                return .banner
            case .medium:
                return .inline
            case .high, .critical:
                return .modal
            }
        case .restricted:
            return .modal
        }
    }

    /// Queue a notification for user decision.
    func requestDecision(
        for outcome: Outcome,
        context: ExecutionContext
    ) {
        let notification = PendingNotification(
            outcome: outcome,
            context: context,
            createdAt: Date(),
            autoBlockAfter: defaultAutoBlockInterval
        )
        pendingNotifications.append(notification)
        startAutoBlockTimer(for: notification)
    }

    /// User made a decision on a pending notification.
    func resolveNotification(id: UUID, decision: NotificationDecision) {
        guard let index = pendingNotifications.firstIndex(where: { $0.id == id }) else { return }
        let notification = pendingNotifications.remove(at: index)

        let record = DecisionRecord(
            outcomeId: notification.outcome.id,
            outcomeName: notification.outcome.name,
            decision: decision,
            timestamp: Date(),
            remembered: false
        )
        recentDecisions.append(record)
    }

    /// Remember a decision for future encounters.
    func rememberDecision(for outcomeId: String, decision: NotificationDecision) {
        if let index = recentDecisions.lastIndex(where: { $0.outcomeId == outcomeId }) {
            recentDecisions[index] = DecisionRecord(
                outcomeId: recentDecisions[index].outcomeId,
                outcomeName: recentDecisions[index].outcomeName,
                decision: decision,
                timestamp: Date(),
                remembered: true
            )
        }
    }

    /// Clear all remembered decisions.
    func clearMemory() {
        recentDecisions.removeAll(where: { $0.remembered })
    }

    // MARK: - macOS Notification

    func sendBannerNotification(for outcome: Outcome) {
        let content = UNMutableNotificationContent()
        content.title = "mfwa"
        content.subtitle = outcome.name
        content.body = outcome.description
        content.sound = .default
        content.categoryIdentifier = "OUTCOME_ASK"

        let request = UNNotificationRequest(
            identifier: outcome.id,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error { print("Notification permission error: \(error)") }
        }
    }

    // MARK: - Private

    private func startAutoBlockTimer(for notification: PendingNotification) {
        Task {
            try? await Task.sleep(for: .seconds(notification.autoBlockAfter))
            // If still pending, auto-block
            if pendingNotifications.contains(where: { $0.id == notification.id }) {
                resolveNotification(id: notification.id, decision: .block)
            }
        }
    }

    private func findRememberedDecision(for outcome: Outcome) -> NotificationDecision? {
        recentDecisions
            .last(where: { $0.outcomeId == outcome.id && $0.remembered })
            .map(\.decision)
    }
}

// MARK: - Types

enum NotificationTier: Sendable {
    case silent                           // Execute immediately
    case banner                           // macOS notification banner
    case inline                           // In-app banner with timer
    case modal                            // Require explicit confirmation
    case remembered(NotificationDecision) // Use previous decision
}

struct DecisionRecord: Identifiable, Sendable {
    let id = UUID()
    let outcomeId: String
    let outcomeName: String
    let decision: NotificationDecision
    let timestamp: Date
    var remembered: Bool
}
