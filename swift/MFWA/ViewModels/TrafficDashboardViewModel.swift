import Foundation

/// ViewModel for the real-time Traffic Dashboard.
/// Connects to the proxy daemon via IPC and streams traffic entries.
@MainActor
final class TrafficDashboardViewModel: ObservableObject {
    @Published var entries: [TrafficLogEntry] = []
    @Published var detections: [TrafficDetection] = []
    @Published var stats: TrafficBufferStats?
    @Published var isConnected = false
    @Published var isLoading = false
    @Published var errorMessage: String?

    // Filters
    @Published var searchText = ""
    @Published var filterSeverity: TrafficSeverity?
    @Published var showDetectionsOnly = false
    @Published var showBlockedOnly = false

    private let ipc = ProxyIPCClient.shared
    private var refreshTimer: Timer?

    var filteredEntries: [TrafficLogEntry] {
        entries.filter { entry in
            if showDetectionsOnly && !entry.hasDetections { return false }
            if showBlockedOnly && !entry.blocked { return false }
            if let sev = filterSeverity,
               let max = entry.maxSeverity, max < sev { return false }
            if !searchText.isEmpty {
                let q = searchText.lowercased()
                return entry.dstHost.lowercased().contains(q)
                    || entry.url.lowercased().contains(q)
                    || entry.serviceName.lowercased().contains(q)
            }
            return true
        }
    }

    var topHosts: [(String, Int)] {
        var counts: [String: Int] = [:]
        for entry in entries {
            counts[entry.dstHost, default: 0] += 1
        }
        return counts.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }
    }

    var severityCounts: [TrafficSeverity: Int] {
        var counts: [TrafficSeverity: Int] = [:]
        for entry in entries {
            for d in entry.detections {
                counts[d.severity, default: 0] += 1
            }
        }
        return counts
    }

    func connect() async {
        isLoading = true
        errorMessage = nil
        do {
            try await ipc.connect()
            isConnected = true
            await ipc.onNotification { [weak self] method, data in
                if method == "traffic.entry" {
                    if let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        let entry = TrafficLogEntry.from(dict: dict)
                        Task { @MainActor in
                            self?.entries.insert(entry, at: 0)
                            if self?.entries.count ?? 0 > 500 {
                                self?.entries.removeLast()
                            }
                        }
                    }
                } else if method == "detection.alert" {
                    if let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        let detection = TrafficDetection.from(dict: dict)
                        Task { @MainActor in
                            self?.detections.insert(detection, at: 0)
                            if self?.detections.count ?? 0 > 200 {
                                self?.detections.removeLast()
                            }
                        }
                    }
                }
            }
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func disconnect() async {
        await ipc.disconnect()
        isConnected = false
        stopAutoRefresh()
    }

    func refresh() async {
        do {
            let recentDicts = try await ipc.recentTraffic(count: 200)
            entries = recentDicts.map { TrafficLogEntry.from(dict: $0) }

            let statsDict = try await ipc.trafficStats()
            stats = TrafficBufferStats.from(dict: statsDict)

            let detectionDicts = try await ipc.recentDetections(limit: 100)
            detections = detectionDicts.map { TrafficDetection.from(dict: $0) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startAutoRefresh(interval: TimeInterval = 5) {
        stopAutoRefresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    func stopAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func clearEntries() {
        entries.removeAll()
        detections.removeAll()
    }
}
