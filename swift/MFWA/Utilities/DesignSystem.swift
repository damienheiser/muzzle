import SwiftUI

// MARK: - Design System (DS)
// Ported from MacGuts with mfwa-specific additions for firewall/outcome UI

enum DS {
    // MARK: - Fonts
    enum Fonts {
        static let pageTitle = Font.title
        static let sectionTitle = Font.title2
        static let cardTitle = Font.title3
        static let body = Font.body
        static let detail = Font.callout
        static let mono = Font.system(.body, design: .monospaced)
        static let monoSmall = Font.system(.callout, design: .monospaced)
        static let badge = Font.caption
        static let badgeSmall = Font.caption2
    }

    // MARK: - Icon Sizes
    enum Icons {
        static let sidebar: CGFloat = 24
        static let card: CGFloat = 20
        static let action: CGFloat = 18
        static let inline: CGFloat = 16
        static let outcomeCard: CGFloat = 32
    }

    // MARK: - Spacing
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: - Card
    enum Card {
        static let cornerRadius: CGFloat = 12
        static let padding: CGFloat = 16
        static let minHeight: CGFloat = 80
        static let shadow: CGFloat = 2
        static let outcomeMinHeight: CGFloat = 100
    }

    // MARK: - Sidebar
    enum Sidebar {
        static let collapsed: CGFloat = 64
        static let expanded: CGFloat = 260
        static let itemHeight: CGFloat = 36
    }

    // MARK: - Colors
    enum Colors {
        static let success = Color.green
        static let warning = Color.orange
        static let error = Color.red
        static let info = Color.blue
        static let accent = Color.accentColor

        static func usageColor(_ percent: Double) -> Color {
            switch percent {
            case ..<50: return .green
            case ..<75: return .yellow
            case ..<90: return .orange
            default: return .red
            }
        }

        static func riskColor(_ level: RiskLevel) -> Color {
            switch level {
            case .safe: return .green
            case .low: return .blue
            case .medium: return .orange
            case .high: return .red
            case .critical: return .purple
            }
        }

        static func categoryColor(_ category: OutcomeCategory) -> Color {
            switch category {
            case .security: return .blue
            case .telemetry: return .orange
            case .privacy: return .purple
            case .network: return .teal
            case .inspection: return .indigo
            case .emergency: return .red
            case .server: return .green
            case .apps: return .cyan
            case .scheduled: return .yellow
            case .vpn: return .mint
            case .location: return .brown
            case .services: return .pink
            }
        }
    }
}

// MARK: - Risk Level

enum RiskLevel: String, Codable, CaseIterable, Sendable {
    case safe, low, medium, high, critical
}

// MARK: - Module Brief Data

struct ModuleBrief {
    let title: String
    let icon: String
    let brief: String
    let details: [BriefItem]
}

struct BriefItem: Identifiable {
    let id = UUID()
    let icon: String
    let label: String
    let text: String
}
