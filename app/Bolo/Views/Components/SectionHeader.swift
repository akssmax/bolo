import SwiftUI

/// The big title and one-line subtitle at the top of each Settings section.
struct SectionHeader<Accessory: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            accessory
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 4)
    }
}

extension SectionHeader where Accessory == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Small caps label above a card, e.g. "SHORTCUTS".
struct CardLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .kerning(0.4)
            .foregroundStyle(.secondary)
            .padding(.leading, 2)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}
