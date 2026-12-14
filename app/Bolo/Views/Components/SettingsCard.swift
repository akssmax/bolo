import SwiftUI

/// A rounded glass card that stacks rows with hairline dividers between them.
///
///     SettingsCard("Shortcuts") {
///         SettingsRow("Talk", subtitle: "Hold to dictate") { KeyCaps(["fn"]) }
///         SettingsRow("Hands-free") { … }
///     }
struct SettingsCard<Content: View>: View {
    var label: String?
    var footer: String?
    @ViewBuilder var content: Content

    init(_ label: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.label = label
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let label { CardLabel(label) }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 {
                            Divider().padding(.leading, 16)
                        }
                        row
                    }
                }
            }
            .glassCard()
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

extension View {
    /// The card surface: Liquid Glass in a 14 pt rounded rectangle.
    func glassCard(cornerRadius: CGFloat = 14, tint: Color? = nil) -> some View {
        glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
    }
}

/// One line in a card: optional icon tile, title, subtitle, and a trailing control.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var icon: String?
    var iconTint: Color = .boloAccent
    @ViewBuilder var trailing: Trailing

    init(_ title: String, subtitle: String? = nil, icon: String? = nil, iconTint: Color = .boloAccent,
         @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.iconTint = iconTint
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            if let icon { IconTile(icon, tint: iconTint) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, subtitle == nil ? 11 : 10)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, icon: String? = nil, iconTint: Color = .boloAccent) {
        self.init(title, subtitle: subtitle, icon: icon, iconTint: iconTint) { EmptyView() }
    }
}

/// A row whose trailing side is a plain value, like `LabeledContent`.
struct ValueRow: View {
    let title: String
    let value: String
    var subtitle: String?
    var icon: String?

    var body: some View {
        SettingsRow(title, subtitle: subtitle, icon: icon) {
            Text(value)
                .font(.system(size: 13.5).monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// A rounded square holding an SF Symbol, for rows and model cards.
struct IconTile: View {
    let symbol: String
    var tint: Color = .boloAccent
    var size: CGFloat = 28

    init(_ symbol: String, tint: Color = .boloAccent, size: CGFloat = 28) {
        self.symbol = symbol
        self.tint = tint
        self.size = size
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.14), in: .rect(cornerRadius: size * 0.28))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28).strokeBorder(.primary.opacity(0.08)))
            .accessibilityHidden(true)
    }
}
