import SwiftUI

@main
struct MFWAApp: App {
    @StateObject private var appViewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appViewModel)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Navigation") {
                Button("Dashboard") {
                    appViewModel.selectedItem = .dashboard
                }
                .keyboardShortcut("0", modifiers: .command)

                Button("Outcomes") {
                    appViewModel.selectedItem = .outcomes
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("PF Rules") {
                    appViewModel.selectedItem = .pfRules
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("ALF Rules") {
                    appViewModel.selectedItem = .alfRules
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Services") {
                    appViewModel.selectedItem = .services
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("Traffic") {
                    appViewModel.selectedItem = .trafficMonitor
                }
                .keyboardShortcut("5", modifiers: .command)

                Divider()

                Button("Command Palette") {
                    appViewModel.showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)

                Button("Toggle Sidebar") {
                    withAnimation { appViewModel.sidebarExpanded.toggle() }
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

                Button("Search") {
                    appViewModel.isSearchFocused = true
                }
                .keyboardShortcut("f", modifiers: .command)
            }
        }
    }
}
