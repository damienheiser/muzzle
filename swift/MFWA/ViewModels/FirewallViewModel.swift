import SwiftUI

@MainActor
final class FirewallViewModel: ObservableObject {
    @Published var pfState: FirewallState?
    @Published var alfState: ALFState?
    @Published var connections: [ActiveConnection] = []
    @Published var trafficStats: TrafficStats = .zero
    @Published var isLoading = false
    @Published var lastError: String?

    private let pfService = PfctlService()
    private let alfService = ALFService()

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        do {
            async let pf = pfService.getState()
            async let alf = alfService.getState()
            async let conns = pfService.getActiveConnections()
            async let stats = pfService.getTrafficStats()

            pfState = try await pf
            alfState = try await alf
            connections = try await conns
            trafficStats = try await stats
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - PF Actions

    func enablePF() async {
        do {
            _ = try await pfService.enable()
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func disablePF() async {
        do {
            _ = try await pfService.disable()
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - ALF Actions

    func enableALF() async {
        do {
            _ = try await alfService.enable()
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func disableALF() async {
        do {
            _ = try await alfService.disable()
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func setStealthMode(_ enabled: Bool) async {
        do {
            _ = try await alfService.setStealthMode(enabled: enabled)
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }
}
