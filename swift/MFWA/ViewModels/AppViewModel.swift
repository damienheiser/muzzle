import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedItem: SidebarItem? = .dashboard
    @Published var searchText = ""
    @Published var isSearchFocused = false
    @Published var toastMessage: String?
    @Published var toastIsError = false
    @Published var showCommandPalette = false
    @Published var sidebarExpanded = false

    // Firewall state (refreshed periodically)
    @Published var pfState: FirewallState?
    @Published var alfState: ALFState?
    @Published var isLoading = false
    @Published var lastError: String?

    // Data counts for dashboard
    @Published var serviceCount = 0
    @Published var outcomeCount = 0

    private let pfService = PfctlService()
    private let alfService = ALFService()
    private let serviceDB = ServiceDatabase.shared
    private let outcomeLoader = OutcomeLoader.shared

    init() {
        Task { await loadInitialData() }
    }

    func loadInitialData() async {
        isLoading = true
        defer { isLoading = false }

        // Load services and outcomes in parallel
        async let servicesTask: () = loadServices()
        async let outcomesTask: () = loadOutcomes()
        async let firewallTask: () = refreshFirewallState()

        _ = await (servicesTask, outcomesTask, firewallTask)
    }

    func refreshFirewallState() async {
        do {
            async let pf = pfService.getState()
            async let alf = alfService.getState()
            pfState = try await pf
            alfState = try await alf
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func loadServices() async {
        do {
            try await serviceDB.loadServices()
            serviceCount = await serviceDB.serviceCount
        } catch {
            print("Warning: failed to load services: \(error)")
        }
    }

    private func loadOutcomes() async {
        do {
            try await outcomeLoader.loadOutcomes()
            outcomeCount = await outcomeLoader.outcomeCount
        } catch {
            print("Warning: failed to load outcomes: \(error)")
        }
    }

    // MARK: - Toast

    func showToast(_ message: String, isError: Bool = false) {
        toastMessage = message
        toastIsError = isError

        Task {
            try? await Task.sleep(for: .seconds(Constants.UI.toastDuration))
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }
}
