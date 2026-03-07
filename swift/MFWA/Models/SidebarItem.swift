import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    // Overview
    case dashboard = "Dashboard"

    // Firewall
    case outcomes = "Outcomes"
    case ruleEditor = "Rule Editor"
    case pfRules = "PF Rules"
    case alfRules = "ALF Rules"
    case activeConnections = "Connections"

    // Intelligence
    case services = "Services"
    case telemetry = "Telemetry"
    case trafficMonitor = "Traffic"
    case aiAnalyzer = "AI Analyzer"
    case driftMonitor = "Drift Monitor"
    case adBlocker = "Ad Blocker"

    // Network
    case vpn = "VPN"
    case locations = "Locations"

    // Meta
    case settings = "Settings"
    case logs = "Logs"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "shield.checkered"
        case .outcomes: return "wand.and.stars"
        case .ruleEditor: return "hammer.fill"
        case .pfRules: return "flame.fill"
        case .alfRules: return "app.badge.checkmark"
        case .activeConnections: return "point.3.connected.trianglepath.dotted"
        case .services: return "list.bullet.rectangle.portrait"
        case .telemetry: return "eye.slash.fill"
        case .trafficMonitor: return "waveform.path.ecg"
        case .aiAnalyzer: return "brain"
        case .driftMonitor: return "exclamationmark.arrow.triangle.2.circlepath"
        case .adBlocker: return "shield.lefthalf.filled"
        case .vpn: return "lock.shield"
        case .locations: return "location.fill"
        case .settings: return "gear"
        case .logs: return "doc.text.magnifyingglass"
        }
    }

    var category: SidebarCategory {
        switch self {
        case .dashboard:
            return .overview
        case .outcomes, .ruleEditor, .pfRules, .alfRules, .activeConnections:
            return .firewall
        case .services, .telemetry, .trafficMonitor, .aiAnalyzer, .driftMonitor, .adBlocker:
            return .intelligence
        case .vpn, .locations:
            return .network
        case .settings, .logs:
            return .meta
        }
    }
}

enum SidebarCategory: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case firewall = "Firewall"
    case intelligence = "Intelligence"
    case network = "Network"
    case meta = "Meta"

    var id: String { rawValue }

    var items: [SidebarItem] {
        SidebarItem.allCases.filter { $0.category == self }
    }

    var icon: String {
        switch self {
        case .overview: return "shield.checkered"
        case .firewall: return "flame.fill"
        case .intelligence: return "brain"
        case .network: return "network"
        case .meta: return "gear"
        }
    }

    var shortDescription: String? {
        switch self {
        case .overview: return "at a glance"
        case .firewall: return "rules & outcomes"
        case .intelligence: return "services & traffic"
        case .network: return "VPN & locations"
        case .meta: return "config & logs"
        }
    }
}
