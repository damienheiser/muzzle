import SwiftUI

struct OutcomeBrowserView: View {
    @StateObject private var viewModel = OutcomeViewModel()
    @State private var selectedOutcome: Outcome?

    var body: some View {
        VStack(spacing: 0) {
            // Header with search and category filter
            headerBar

            Divider()

            // Outcome grid
            ScrollView {
                if viewModel.isLoading {
                    ProgressView("Loading outcomes...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.top, 100)
                } else if viewModel.filteredOutcomes.isEmpty {
                    PlaceholderView(
                        title: "No Outcomes Found",
                        icon: "magnifyingglass",
                        subtitle: "Try a different search or category filter"
                    )
                    .padding(.top, 100)
                } else {
                    LazyVStack(alignment: .leading, spacing: DS.Spacing.xl) {
                        ForEach(viewModel.categoryOutcomes, id: \.category) { group in
                            categorySection(group.category, outcomes: group.outcomes)
                        }
                    }
                    .padding(DS.Spacing.xl)
                }
            }
        }
        .task { await viewModel.load() }
        .sheet(item: $selectedOutcome) { outcome in
            OutcomeExecutionView(outcome: outcome)
        }
    }

    private var headerBar: some View {
        HStack(spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Outcomes")
                    .font(DS.Fonts.pageTitle)
                    .fontWeight(.bold)
                Text("\(viewModel.outcomes.count) compound actions")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Category filter pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Spacing.xs) {
                    categoryPill(nil, label: "All")
                    ForEach(OutcomeCategory.allCases, id: \.self) { cat in
                        categoryPill(cat, label: cat.rawValue.capitalized)
                    }
                }
            }

            // Search
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search outcomes...", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .frame(width: 180)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(DS.Spacing.lg)
    }

    private func categoryPill(_ category: OutcomeCategory?, label: String) -> some View {
        let isSelected = viewModel.selectedCategory == category
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                viewModel.selectedCategory = category
            }
        } label: {
            Text(label)
                .font(DS.Fonts.badge)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(
                    isSelected
                        ? AnyShapeStyle(categoryPillColor(category))
                        : AnyShapeStyle(.quaternary),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .primary : .secondary)
        }
        .buttonStyle(.plain)
    }

    private func categoryPillColor(_ category: OutcomeCategory?) -> Color {
        if let cat = category {
            return DS.Colors.categoryColor(cat).opacity(0.2)
        }
        return Color.blue.opacity(0.2)
    }

    private func categorySection(_ category: OutcomeCategory, outcomes: [Outcome]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.sm) {
                Circle()
                    .fill(DS.Colors.categoryColor(category))
                    .frame(width: 10, height: 10)
                Text(category.rawValue.capitalized)
                    .font(DS.Fonts.sectionTitle)
                    .fontWeight(.semibold)
                Text("(\(outcomes.count))")
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.tertiary)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Constants.UI.outcomeGridMinWidth, maximum: Constants.UI.outcomeGridMaxWidth))],
                spacing: DS.Spacing.md
            ) {
                ForEach(outcomes) { outcome in
                    OutcomeCardView(outcome: outcome) {
                        selectedOutcome = outcome
                    }
                }
            }
        }
    }
}

// MARK: - Outcome Card

struct OutcomeCardView: View {
    let outcome: Outcome
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack {
                    Image(systemName: outcome.icon)
                        .font(.system(size: DS.Icons.outcomeCard))
                        .foregroundStyle(DS.Colors.categoryColor(outcome.category))
                    Spacer()
                    riskBadge
                }

                Text(outcome.name)
                    .font(DS.Fonts.cardTitle)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                    .foregroundStyle(.primary)

                Text(outcome.description)
                    .font(DS.Fonts.badge)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)

                Spacer(minLength: 0)

                // Options indicator
                if let options = outcome.options, !options.isEmpty {
                    HStack(spacing: DS.Spacing.xs) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10))
                        Text("\(options.count) options")
                            .font(DS.Fonts.badgeSmall)
                    }
                    .foregroundStyle(.tertiary)
                }
            }
            .frame(minHeight: DS.Card.outcomeMinHeight)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }

    private var riskBadge: some View {
        Text(outcome.risk.rawValue.uppercased())
            .font(DS.Fonts.badgeSmall)
            .fontWeight(.bold)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                DS.Colors.riskColor(outcome.risk).opacity(0.15),
                in: Capsule()
            )
            .foregroundStyle(DS.Colors.riskColor(outcome.risk))
    }
}

// MARK: - Outcome Detail Sheet

struct OutcomeDetailSheet: View {
    let outcome: Outcome
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            // Header
            HStack {
                Image(systemName: outcome.icon)
                    .font(.system(size: DS.Icons.outcomeCard))
                    .foregroundStyle(DS.Colors.categoryColor(outcome.category))
                VStack(alignment: .leading) {
                    Text(outcome.name)
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    HStack(spacing: DS.Spacing.sm) {
                        Text(outcome.category.rawValue.capitalized)
                            .font(DS.Fonts.badge)
                            .foregroundStyle(.secondary)
                        Text(":")
                            .foregroundStyle(.tertiary)
                        Text(outcome.subcategory)
                            .font(DS.Fonts.badge)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("Close") { dismiss() }
            }

            Text(outcome.description)
                .font(DS.Fonts.body)

            if let warning = outcome.warning {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.Colors.warning)
                    Text(warning)
                        .font(DS.Fonts.detail)
                }
                .padding(DS.Spacing.md)
                .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            // Risk + Reversibility
            HStack(spacing: DS.Spacing.lg) {
                Label(outcome.risk.rawValue.capitalized, systemImage: "shield")
                    .foregroundStyle(DS.Colors.riskColor(outcome.risk))
                Label(
                    outcome.reversible ? "Reversible" : "Not reversible",
                    systemImage: outcome.reversible ? "arrow.uturn.backward" : "xmark"
                )
                .foregroundStyle(outcome.reversible ? DS.Colors.success : DS.Colors.error)
                Label(outcome.defaultPolicy.rawValue.capitalized, systemImage: "hand.raised")
                    .foregroundStyle(.secondary)
            }
            .font(DS.Fonts.detail)

            Divider()

            // Options
            if let options = outcome.options, !options.isEmpty {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    Text("Options")
                        .font(DS.Fonts.sectionTitle)
                        .fontWeight(.semibold)
                    ForEach(options) { option in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.label)
                                    .font(DS.Fonts.body)
                                if let desc = option.description {
                                    Text(desc)
                                        .font(DS.Fonts.badge)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(option.type.rawValue)
                                .font(DS.Fonts.monoSmall)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(DS.Spacing.sm)
                        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }

            // Steps
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                Text("Steps (\(outcome.steps.count))")
                    .font(DS.Fonts.sectionTitle)
                    .fontWeight(.semibold)
                ForEach(Array(outcome.steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: DS.Spacing.sm) {
                        Text("\(index + 1)")
                            .font(DS.Fonts.monoSmall)
                            .frame(width: 24, height: 24)
                            .background(.blue.opacity(0.15), in: Circle())
                        Text(step.type)
                            .font(DS.Fonts.mono)
                    }
                }
            }

            Spacer()

            // Execute button
            Button {
                // TODO: Wire up outcome execution in Phase 2
                dismiss()
            } label: {
                Label("Execute Outcome", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(DS.Colors.riskColor(outcome.risk))
        }
        .padding(DS.Spacing.xl)
        .frame(minWidth: 500, minHeight: 400)
    }
}

// Outcome already conforms to Identifiable via the model
