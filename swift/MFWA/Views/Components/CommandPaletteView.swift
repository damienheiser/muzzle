import SwiftUI

struct CommandPaletteView: View {
    @EnvironmentObject var appViewModel: AppViewModel
    @Binding var isPresented: Bool
    @State private var query = ""
    @FocusState private var isFocused: Bool

    private var filteredItems: [SidebarItem] {
        if query.isEmpty { return SidebarItem.allCases.map { $0 } }
        let lowered = query.lowercased()
        return SidebarItem.allCases.filter {
            $0.rawValue.lowercased().contains(lowered) ||
            $0.category.rawValue.lowercased().contains(lowered)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Type a command...", text: $query)
                    .textFieldStyle(.plain)
                    .font(DS.Fonts.body)
                    .focused($isFocused)
                    .onSubmit {
                        if let first = filteredItems.first {
                            appViewModel.selectedItem = first
                            isPresented = false
                        }
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DS.Spacing.lg)

            Divider()

            // Results
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(filteredItems) { item in
                        Button {
                            appViewModel.selectedItem = item
                            isPresented = false
                        } label: {
                            HStack(spacing: DS.Spacing.md) {
                                Image(systemName: item.icon)
                                    .font(.system(size: DS.Icons.action))
                                    .frame(width: 24)
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.rawValue)
                                        .font(DS.Fonts.body)
                                    Text(item.category.rawValue)
                                        .font(DS.Fonts.badge)
                                        .foregroundStyle(.tertiary)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.vertical, DS.Spacing.sm)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, DS.Spacing.sm)
            }
            .frame(maxHeight: 400)
        }
        .frame(width: 500)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius))
        .shadow(radius: 20)
        .onAppear { isFocused = true }
        .onExitCommand { isPresented = false }
    }
}
