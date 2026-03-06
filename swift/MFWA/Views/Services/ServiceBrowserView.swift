import SwiftUI

struct ServiceBrowserView: View {
    @StateObject private var viewModel = ServiceViewModel()
    @State private var selectedService: AppleService?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: DS.Spacing.lg) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Services")
                        .font(DS.Fonts.pageTitle)
                        .fontWeight(.bold)
                    Text("\(viewModel.services.count) macOS services cataloged")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Category filter
                Picker("Category", selection: $viewModel.selectedCategory) {
                    Text("All").tag(ServiceCategory?.none)
                    ForEach(ServiceCategory.allCases, id: \.self) { cat in
                        Text(cat.rawValue.capitalized).tag(ServiceCategory?.some(cat))
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 400)

                // Search
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search services...", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                        .frame(width: 160)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            }
            .padding(DS.Spacing.lg)

            Divider()

            if viewModel.isLoading {
                ProgressView("Loading services...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HSplitView {
                    // Service list
                    List(viewModel.filteredServices, selection: $selectedService) { service in
                        ServiceRowView(service: service)
                            .tag(service)
                    }
                    .listStyle(.sidebar)
                    .frame(minWidth: 300)

                    // Detail pane
                    if let service = selectedService {
                        ServiceDetailView(service: service)
                    } else {
                        PlaceholderView(
                            title: "Select a Service",
                            icon: "list.bullet.rectangle.portrait",
                            subtitle: "Choose a service to view its network requirements"
                        )
                    }
                }
            }
        }
        .task { await viewModel.load() }
    }
}

// MARK: - Service Row

struct ServiceRowView: View {
    let service: AppleService

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            categoryIcon
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(service.name)
                    .font(DS.Fonts.body)
                    .fontWeight(.medium)
                Text(service.binaryPaths.first ?? "")
                    .font(DS.Fonts.monoSmall)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer()

            if service.network.listens {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: DS.Icons.inline))
                    .foregroundStyle(.blue)
                    .help("Listens for connections")
            }
        }
        .padding(.vertical, 2)
    }

    private var categoryIcon: some View {
        Group {
            switch service.category {
            case .essential:
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(.green)
            case .telemetry:
                Image(systemName: "eye.slash.fill")
                    .foregroundStyle(.orange)
            case .optional:
                Image(systemName: "questionmark.circle.fill")
                    .foregroundStyle(.blue)
            case .userApp:
                Image(systemName: "person.fill")
                    .foregroundStyle(.purple)
            case .unknown:
                Image(systemName: "questionmark.diamond.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: DS.Icons.card))
    }
}

// MARK: - Service Detail

struct ServiceDetailView: View {
    let service: AppleService

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                // Name + Category
                HStack {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        Text(service.name)
                            .font(DS.Fonts.pageTitle)
                            .fontWeight(.bold)
                        HStack(spacing: DS.Spacing.sm) {
                            Text(service.category.rawValue.uppercased())
                                .font(DS.Fonts.badgeSmall)
                                .fontWeight(.bold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(categoryColor.opacity(0.15), in: Capsule())
                                .foregroundStyle(categoryColor)
                            if service.userInitiated {
                                Label("User-initiated", systemImage: "person")
                                    .font(DS.Fonts.badge)
                                    .foregroundStyle(.secondary)
                            } else {
                                Label("System daemon", systemImage: "gear")
                                    .font(DS.Fonts.badge)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer()
                }

                // Description
                Text(service.description)
                    .font(DS.Fonts.body)

                // Binary paths
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text("Binary Paths")
                        .font(DS.Fonts.cardTitle)
                        .fontWeight(.semibold)
                    ForEach(service.binaryPaths, id: \.self) { path in
                        Text(path)
                            .font(DS.Fonts.mono)
                            .padding(DS.Spacing.sm)
                            .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
                    }
                }

                // Network requirements
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text("Network Requirements")
                        .font(DS.Fonts.cardTitle)
                        .fontWeight(.semibold)

                    HStack(spacing: DS.Spacing.lg) {
                        Label(
                            service.network.requiresNetwork ? "Requires network" : "No network needed",
                            systemImage: service.network.requiresNetwork ? "wifi" : "wifi.slash"
                        )
                        Label(
                            service.network.listens ? "Accepts connections" : "Outbound only",
                            systemImage: service.network.listens ? "antenna.radiowaves.left.and.right" : "arrow.up.right"
                        )
                    }
                    .font(DS.Fonts.detail)

                    // Ports
                    if let ports = service.network.ports, !ports.isEmpty {
                        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                            Text("Ports:")
                                .font(DS.Fonts.detail)
                                .fontWeight(.medium)
                            ForEach(Array(ports.enumerated()), id: \.offset) { _, port in
                                HStack {
                                    Text("\(port.port)/\(port.protocol)")
                                        .font(DS.Fonts.mono)
                                    Text(port.direction)
                                        .font(DS.Fonts.badge)
                                        .foregroundStyle(.secondary)
                                    Text("- \(port.purpose)")
                                        .font(DS.Fonts.detail)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    // Destinations
                    if let dests = service.network.destinations, !dests.isEmpty {
                        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                            Text("Destinations:")
                                .font(DS.Fonts.detail)
                                .fontWeight(.medium)
                            ForEach(dests, id: \.self) { dest in
                                Text(dest)
                                    .font(DS.Fonts.mono)
                            }
                        }
                    }
                }

                // Notes
                if let notes = service.notes {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text("Notes")
                            .font(DS.Fonts.cardTitle)
                            .fontWeight(.semibold)
                        Text(notes)
                            .font(DS.Fonts.detail)
                            .foregroundStyle(.secondary)
                    }
                }

                // References
                if let refs = service.references, !refs.isEmpty {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text("References")
                            .font(DS.Fonts.cardTitle)
                            .fontWeight(.semibold)
                        ForEach(refs, id: \.self) { ref in
                            Link(ref, destination: URL(string: ref)!)
                                .font(DS.Fonts.detail)
                        }
                    }
                }
            }
            .padding(DS.Spacing.xl)
        }
    }

    private var categoryColor: Color {
        switch service.category {
        case .essential: return .green
        case .telemetry: return .orange
        case .optional: return .blue
        case .userApp: return .purple
        case .unknown: return .secondary
        }
    }
}

// MARK: - Hashable conformance for List selection

extension AppleService: Hashable {
    static func == (lhs: AppleService, rhs: AppleService) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
