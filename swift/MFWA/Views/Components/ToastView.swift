import SwiftUI

struct ToastView: View {
    let message: String
    let isError: Bool

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(isError ? DS.Colors.error : DS.Colors.success)
                Text(message)
                    .font(DS.Fonts.detail)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 10))
            .shadow(radius: 4)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(duration: 0.3), value: message)
    }
}
