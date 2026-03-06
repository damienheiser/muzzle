import SwiftUI

struct PlaceholderView: View {
    let title: String
    let icon: String
    let subtitle: String

    var body: some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(DS.Fonts.pageTitle)
                .foregroundStyle(.secondary)
            Text(subtitle)
                .font(DS.Fonts.detail)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
