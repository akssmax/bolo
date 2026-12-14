import SwiftUI

/// One keyboard key, like the mockups' "fn" and "⌘" chips.
struct KeyCap: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary.opacity(0.9))
            .padding(.horizontal, 7)
            .frame(minWidth: 26, minHeight: 24)
            .background(.primary.opacity(0.08), in: .rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.18)))
            .shadow(color: .black.opacity(0.12), radius: 0, y: 1)
    }
}

/// A row of key caps, e.g. ⌃ ⌘ V.
struct KeyCaps: View {
    let keys: [String]
    init(_ keys: [String]) { self.keys = keys }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(keys.enumerated()), id: \.offset) { KeyCap($0.element) }
        }
        .accessibilityElement()
        .accessibilityLabel(keys.joined(separator: " "))
    }
}
