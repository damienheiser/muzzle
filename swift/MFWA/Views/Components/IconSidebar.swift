import SwiftUI

struct IconSidebar: View {
    @EnvironmentObject var appViewModel: AppViewModel
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(spacing: 0) {
            headerButton
            Divider()
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(SidebarCategory.allCases) { category in
                        if category == .meta {
                            Divider().padding(.vertical, DS.Spacing.xs)
                        }
                        categorySection(category)
                    }
                }
                .padding(.vertical, DS.Spacing.sm)
            }
            Divider()
            bottomStatus
        }
        .frame(width: isExpanded ? DS.Sidebar.expanded : DS.Sidebar.collapsed)
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
    }

    private var headerButton: some View {
        Button {
            withAnimation { isExpanded.toggle() }
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "shield.checkered")
                    .font(.title2)
                    .foregroundStyle(.primary)
                if isExpanded {
                    Text("mfwa")
                        .font(DS.Fonts.cardTitle)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "sidebar.leading")
                        .font(.system(size: DS.Icons.inline))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, isExpanded ? DS.Spacing.lg : 0)
            .frame(height: 48)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .help(isExpanded ? "Collapse sidebar" : "Expand sidebar")
    }

    private func categorySection(_ category: SidebarCategory) -> some View {
        VStack(spacing: 1) {
            if isExpanded {
                HStack {
                    Text(category.rawValue.uppercased())
                        .font(DS.Fonts.badgeSmall)
                        .fontWeight(.semibold)
                        .foregroundStyle(.tertiary)
                    if let desc = category.shortDescription {
                        Text("- \(desc)")
                            .font(DS.Fonts.badgeSmall)
                            .foregroundStyle(.quaternary)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
                .padding(.bottom, 2)
            }

            ForEach(category.items) { item in
                sidebarButton(item)
            }
        }
    }

    private func sidebarButton(_ item: SidebarItem) -> some View {
        let isSelected = appViewModel.selectedItem == item
        return Button {
            appViewModel.selectedItem = item
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: item.icon)
                    .font(.system(size: DS.Icons.sidebar))
                    .frame(width: 28)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                if isExpanded {
                    Text(item.rawValue)
                        .font(DS.Fonts.detail)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .lineLimit(1)
                    Spacer()
                }
            }
            .padding(.horizontal, isExpanded ? DS.Spacing.lg : 0)
            .frame(height: DS.Sidebar.itemHeight)
            .frame(maxWidth: .infinity)
            .background(
                isSelected ? AnyShapeStyle(.blue) : AnyShapeStyle(.clear),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .padding(.horizontal, DS.Spacing.xs)
        }
        .buttonStyle(.plain)
        .help(item.rawValue)
    }

    private var bottomStatus: some View {
        VStack(spacing: DS.Spacing.xs) {
            HStack(spacing: DS.Spacing.sm) {
                Circle()
                    .fill(appViewModel.pfState?.enabled == true ? DS.Colors.success : DS.Colors.error)
                    .frame(width: 8, height: 8)
                if isExpanded {
                    Text(appViewModel.pfState?.enabled == true ? "PF Active" : "PF Inactive")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Circle()
                        .fill(appViewModel.alfState?.enabled == true ? DS.Colors.success : DS.Colors.error)
                        .frame(width: 8, height: 8)
                    Text(appViewModel.alfState?.enabled == true ? "ALF Active" : "ALF Off")
                        .font(DS.Fonts.badge)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, isExpanded ? DS.Spacing.lg : 0)
            .frame(height: DS.Sidebar.itemHeight)
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, DS.Spacing.sm)
    }
}
