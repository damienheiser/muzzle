import SwiftUI

@MainActor
final class OutcomeViewModel: ObservableObject {
    @Published var outcomes: [Outcome] = []
    @Published var outcomesByCategory: [OutcomeCategory: [Outcome]] = [:]
    @Published var searchText = ""
    @Published var selectedCategory: OutcomeCategory?
    @Published var isLoading = false

    private let loader = OutcomeLoader.shared

    var filteredOutcomes: [Outcome] {
        var result = outcomes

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

    var categoryOutcomes: [(category: OutcomeCategory, outcomes: [Outcome])] {
        let filtered = filteredOutcomes
        let grouped = Dictionary(grouping: filtered, by: \.category)
        return OutcomeCategory.allCases.compactMap { cat in
            guard let items = grouped[cat], !items.isEmpty else { return nil }
            return (category: cat, outcomes: items)
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        outcomes = await loader.allOutcomes
        outcomesByCategory = await loader.outcomesByCategory()
    }
}
