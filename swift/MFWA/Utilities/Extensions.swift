import SwiftUI

extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    var shortFormatted: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter.string(from: self)
    }
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .padding(DS.Card.padding)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: DS.Card.cornerRadius))
            .shadow(radius: DS.Card.shadow)
    }
}
