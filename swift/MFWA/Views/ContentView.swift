import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appViewModel: AppViewModel

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                IconSidebar(isExpanded: $appViewModel.sidebarExpanded)
                    .environmentObject(appViewModel)

                Divider()

                VStack(spacing: 0) {
                    detailView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    StatusBarView()
                        .environmentObject(appViewModel)
                }
            }

            // Notification banners overlay
            NotificationOverlay(manager: NotificationManager.shared)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // Toast overlay
            if let toast = appViewModel.toastMessage {
                ToastView(message: toast, isError: appViewModel.toastIsError)
            }

            // Command palette overlay
            if appViewModel.showCommandPalette {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        appViewModel.showCommandPalette = false
                    }

                CommandPaletteView(isPresented: $appViewModel.showCommandPalette)
                    .environmentObject(appViewModel)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 80)
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch appViewModel.selectedItem {
        case .dashboard:
            DashboardView()
        case .outcomes:
            OutcomeBrowserView()
        case .ruleEditor:
            AtomicRuleEditorView()
        case .pfRules:
            PFRulesView()
        case .alfRules:
            ALFRulesView()
        case .activeConnections:
            ConnectionsView()
        case .services:
            ServiceBrowserView()
        case .telemetry:
            TelemetryBlockerView()
        case .trafficMonitor:
            PlaceholderView(title: "Traffic Monitor", icon: "waveform.path.ecg", subtitle: "Coming in Phase 3")
        case .adBlocker:
            PlaceholderView(title: "Ad Blocker", icon: "shield.lefthalf.filled", subtitle: "Coming in Phase 5")
        case .vpn:
            PlaceholderView(title: "VPN Manager", icon: "lock.shield", subtitle: "Coming in Phase 5")
        case .locations:
            PlaceholderView(title: "Location Profiles", icon: "location.fill", subtitle: "Coming in Phase 5")
        case .settings:
            PlaceholderView(title: "Settings", icon: "gear", subtitle: "Coming in Phase 6")
        case .logs:
            PlaceholderView(title: "Logs", icon: "doc.text.magnifyingglass", subtitle: "Coming in Phase 4")
        case nil:
            PlaceholderView(
                title: "mfwa",
                icon: "shield.checkered",
                subtitle: "Select a tool from the sidebar or press \u{2318}K"
            )
        }
    }
}
