import SwiftUI

@MainActor
final class ServiceViewModel: ObservableObject {
    @Published var services: [AppleService] = []
    @Published var searchText = ""
    @Published var selectedCategory: ServiceCategory?
    @Published var isLoading = false

    private let serviceDB = ServiceDatabase.shared

    var filteredServices: [AppleService] {
        var result = services

        if let cat = selectedCategory {
            result = result.filter { $0.category == cat }
        }

        if !searchText.isEmpty {
            let lowered = searchText.lowercased()
            result = result.filter {
                $0.name.lowercased().contains(lowered) ||
                $0.description.lowercased().contains(lowered)
            }
        }

        return result
    }

    var servicesByCategory: [(category: ServiceCategory, services: [AppleService])] {
        let filtered = filteredServices
        let grouped = Dictionary(grouping: filtered, by: \.category)
        return ServiceCategory.allCases.compactMap { cat in
            guard let items = grouped[cat], !items.isEmpty else { return nil }
            return (category: cat, services: items)
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let alreadyLoaded = await serviceDB.isLoaded
        if !alreadyLoaded {
            do {
                try await serviceDB.loadServices()
            } catch {
                print("Failed to load services: \(error)")
            }
        }

        services = await serviceDB.allServices
    }
}
