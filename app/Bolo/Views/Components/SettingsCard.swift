import SwiftUI

/// One group of settings: a `Section` of a grouped `Form`, with an optional header and footer.
/// The Form draws the rounded box and the dividers, as in System Settings.
///
///     SettingsCard("Shortcuts") {
///         SettingsRow("Talk", subtitle: "Hold to dictate") { KeyCaps(["fn"]) }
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
        Section {
            content
        } header: {
            if let label { Text(label) }
        } footer: {
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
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
    var iconTint: Color = .gray

    var body: some View {
        SettingsRow(title, subtitle: subtitle, icon: icon, iconTint: iconTint) {
            Text(value)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// A filled rounded square holding a white SF Symbol, like System Settings' row icons.
struct IconTile: View {
    let symbol: String
    var tint: Color = .boloAccent
    var size: CGFloat = 22

    init(_ symbol: String, tint: Color = .boloAccent, size: CGFloat = 22) {
        self.symbol = symbol
        self.tint = tint
        self.size = size
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(tint.readableGlyph)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.26))
            .accessibilityHidden(true)
    }
}
