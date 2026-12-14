import SwiftUI

/// Bolo's colours. The accent is the user's choice in Settings › General › Appearance (blue
/// by default); brand orange is for small moments only (the privacy badge lock, "coming soon").
extension Color {
    /// The accent the user picked. Reading it inside a view's body keeps the view in step.
    /// Main thread only (views and their default arguments).
    static var boloAccent: Color { MainActor.assumeIsolated { AccentTheme.store.color } }
    static let boloOrange = Color(red: 255 / 255, green: 138 / 255, blue: 76 / 255)   // #ff8a4c

    /// From "#rrggbb" or "rrggbb". Nil for anything else.
    init?(hex: String) {
        let digits = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xff) / 255, green: Double((value >> 8) & 0xff) / 255,
                  blue: Double(value & 0xff) / 255)
    }

    /// "#rrggbb" in sRGB.
    var hexString: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .systemBlue
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }
}

/// The accent colour choice: a few presets or a custom colour.
///
/// **Rebranding a fork:** change `defaultHex` below, or set `BoloAccentColor` (e.g. "#ff8a4c") in
/// Info.plist (`app/project.yml` › info › properties). That colour becomes "Default" for everyone
/// who hasn't picked another.
enum AccentTheme: String, CaseIterable, Identifiable {
    case standard, orange, green, purple, pink, graphite, custom

    /// Bolo's default accent, #0a84ff (the system blue the mockups use).
    static let defaultHex = "#0a84ff"

    @MainActor static let store = AccentThemeStore()

    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: "Default"
        case .orange: "Orange"
        case .green: "Green"
        case .purple: "Purple"
        case .pink: "Pink"
        case .graphite: "Graphite"
        case .custom: "Custom"
        }
    }

    /// The preset's colour; nil for `.custom`.
    var presetHex: String? {
        switch self {
        case .standard: Self.bundleDefaultHex
        case .orange: "#ff8a4c"
        case .green: "#30b158"
        case .purple: "#8e5cf7"
        case .pink: "#f2477e"
        case .graphite: "#7c7c84"
        case .custom: nil
        }
    }

    /// `BoloAccentColor` from Info.plist if it's a valid colour, else `defaultHex`.
    static var bundleDefaultHex: String {
        if let hex = Bundle.main.object(forInfoDictionaryKey: "BoloAccentColor") as? String, Color(hex: hex) != nil {
            return hex
        }
        return defaultHex
    }
}

/// Saves the accent choice in UserDefaults ("accentTheme", "accentCustomHex").
@MainActor
@Observable
final class AccentThemeStore {
    var theme: AccentTheme {
        didSet { defaults.set(theme.rawValue, forKey: "accentTheme") }
    }
    var customHex: String {
        didSet { defaults.set(customHex, forKey: "accentCustomHex") }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = AccentTheme(rawValue: defaults.string(forKey: "accentTheme") ?? "") ?? .standard
        customHex = defaults.string(forKey: "accentCustomHex") ?? AccentTheme.bundleDefaultHex
    }

    var color: Color {
        Color(hex: theme.presetHex ?? customHex) ?? Color(hex: AccentTheme.defaultHex)!
    }

    /// For the ColorPicker: picking a colour switches to Custom.
    var customColor: Binding<Color> {
        Binding(get: { Color(hex: self.customHex) ?? .blue },
                set: { self.customHex = $0.hexString; self.theme = .custom })
    }
}

extension View {
    /// Tints system controls (switches, prominent buttons, pickers) with the user's accent.
    /// Applied at the root of every Bolo window and panel.
    func boloTint() -> some View { modifier(BoloTint()) }
}

private struct BoloTint: ViewModifier {
    func body(content: Content) -> some View {
        content.tint(Color.boloAccent)
    }
}

/// Settings › General › Appearance: preset swatches plus a custom colour.
struct AccentThemePicker: View {
    @Bindable var store: AccentThemeStore = AccentTheme.store

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AccentTheme.allCases.filter { $0 != .custom }) { theme in
                swatch(theme, color: Color(hex: theme.presetHex!)!)
            }
            ColorPicker("Custom colour", selection: store.customColor, supportsOpacity: false)
                .labelsHidden()
                .help("Custom colour")
                .overlay { if store.theme == .custom { selectionRing } }
        }
    }

    private func swatch(_ theme: AccentTheme, color: Color) -> some View {
        Button {
            store.theme = theme
        } label: {
            Circle()
                .fill(color)
                .frame(width: 18, height: 18)
                .overlay { if store.theme == theme { selectionRing } }
                .padding(3)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(theme.label)
        .accessibilityLabel(theme.label)
        .accessibilityAddTraits(store.theme == theme ? .isSelected : [])
    }

    private var selectionRing: some View {
        Circle().strokeBorder(.primary.opacity(0.7), lineWidth: 2).padding(-3)
    }
}

/// The soft colour field behind Settings and Onboarding, so the glass has something to
/// refract — a quieter version of the mockups' wallpaper. Low opacity in light mode.
struct GlassBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            Rectangle().fill(.background)
            LinearGradient(colors: dark
                           ? [Color(red: 0.07, green: 0.14, blue: 0.37), Color(red: 0.11, green: 0.31, blue: 0.56), Color(red: 0.16, green: 0.5, blue: 0.66)]
                           : [Color(red: 0.9, green: 0.94, blue: 1), Color(red: 0.93, green: 0.96, blue: 1), Color(red: 0.92, green: 0.98, blue: 0.98)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .opacity(dark ? 0.55 : 1)
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                blob(.boloOrange, size: w * 0.7).position(x: -w * 0.05, y: h * 0.95).opacity(dark ? 0.35 : 0.22)
                blob(Color(red: 0.37, green: 0.84, blue: 0.78), size: w * 0.6).position(x: w * 1.0, y: -h * 0.05).opacity(dark ? 0.3 : 0.25)
                blob(Color(red: 0.56, green: 0.42, blue: 1), size: w * 0.5).position(x: w * 0.7, y: h * 1.05).opacity(dark ? 0.3 : 0.18)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func blob(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
    }
}
