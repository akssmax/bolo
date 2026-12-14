import SwiftUI

/// Bolo's colours. The accent is the user's choice in Settings › General › Appearance (blue
/// by default); brand orange is for small moments only (the privacy badge lock, "coming soon").
extension Color {
    /// The accent the user picked. Reading it inside a view's body keeps the view in step.
    /// Main thread only (views and their default arguments).
    static var boloAccent: Color { MainActor.assumeIsolated { AccentTheme.store.color } }
    /// Black or white, whichever reads better on the accent (WCAG contrast, at least 4.5:1 for
    /// every preset).
    static var onBoloAccent: Color { boloAccent.readableLabel }
    static let boloOrange = Color(red: 255 / 255, green: 138 / 255, blue: 76 / 255)   // #ff8a4c

    /// From "#rrggbb" or "rrggbb". Nil for anything else.
    init?(hex: String) {
        let digits = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xff) / 255, green: Double((value >> 8) & 0xff) / 255,
                  blue: Double(value & 0xff) / 255)
    }

    private var srgb: NSColor { NSColor(self).usingColorSpace(.sRGB) ?? .systemBlue }

    /// "#rrggbb" in sRGB.
    var hexString: String {
        let c = srgb
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }

    /// WCAG relative luminance, 0 (black) to 1 (white).
    var relativeLuminance: Double {
        let c = srgb
        func linear(_ v: CGFloat) -> Double {
            let v = Double(min(max(v, 0), 1))
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
    }

    /// WCAG contrast ratio between two colours, 1…21.
    static func contrast(_ a: Color, _ b: Color) -> Double {
        let la = a.relativeLuminance, lb = b.relativeLuminance
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// For icons on this colour (3:1 is enough for graphics and large text): white where it
    /// reads, else black, so the usual white glyph stays on blue but not on teal.
    var readableGlyph: Color {
        Color.contrast(self, .white) >= 3 ? .white : .black
    }

    /// Black or white, whichever contrasts more with this colour.
    var readableLabel: Color {
        Color.contrast(self, .white) >= Color.contrast(self, .black) ? .white : .black
    }
}

/// The accent colour choice: the system accent, a preset, or a custom colour.
///
/// **Rebranding a fork:** change `defaultHex` below, or set `BoloAccentColor` (e.g. "#ff8a4c") in
/// Info.plist (`app/project.yml` › info › properties). That colour becomes the first swatch and the
/// default for everyone who hasn't picked another.
enum AccentTheme: String, CaseIterable, Identifiable {
    case blue, orange, teal, violet, red, green, custom, system

    /// Bolo's default accent, #0a84ff.
    static let defaultHex = "#0a84ff"

    @MainActor static let store = AccentThemeStore()

    /// The swatches, in order. Custom (the rainbow) and System are shown separately.
    static let presets: [AccentTheme] = [.blue, .orange, .teal, .violet, .red, .green]

    var id: String { rawValue }

    var label: String {
        switch self {
        case .blue: Self.bundleDefaultHex == Self.defaultHex ? "Blue" : "Default"
        case .orange: "Orange"
        case .teal: "Teal"
        case .violet: "Violet"
        case .red: "Red"
        case .green: "Green"
        case .custom: "Custom"
        case .system: "System accent colour"
        }
    }

    /// The preset's colour; nil for `.custom` and `.system`.
    var presetHex: String? {
        switch self {
        case .blue: Self.bundleDefaultHex
        case .orange: "#ff8a4c"
        case .teal: "#5fd6c8"
        case .violet: "#8f6bff"
        case .red: "#ff453a"
        case .green: "#30d158"
        case .custom, .system: nil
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

/// Saves the accent choice in UserDefaults: "accentTheme" (a preset, "custom" or "system") and
/// "accentCustomHex".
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
        theme = AccentTheme(rawValue: defaults.string(forKey: "accentTheme") ?? "") ?? .blue
        customHex = defaults.string(forKey: "accentCustomHex") ?? AccentTheme.bundleDefaultHex
    }

    var usesSystemAccent: Bool {
        get { theme == .system }
        set { theme = newValue ? .system : (Color(hex: customHex) != nil && !matchesPreset(customHex) ? .custom : .blue) }
    }

    var color: Color {
        if theme == .system { return Color(nsColor: .controlAccentColor) }
        return Color(hex: theme.presetHex ?? customHex) ?? Color(hex: AccentTheme.defaultHex)!
    }

    /// The colour shown in the hex field.
    var hex: String { color.hexString }

    /// Sets a colour from the hex field or the colour panel. A preset's colour selects that preset.
    /// Returns false (and changes nothing) for text that isn't a colour.
    @discardableResult
    func setHex(_ text: String) -> Bool {
        guard let c = Color(hex: text) else { return false }
        let hex = c.hexString
        if let preset = AccentTheme.presets.first(where: { $0.presetHex?.lowercased() == hex }) {
            theme = preset
        } else {
            customHex = hex
            theme = .custom
        }
        return true
    }

    private func matchesPreset(_ hex: String) -> Bool {
        AccentTheme.presets.contains { $0.presetHex?.lowercased() == hex.lowercased() }
    }

    /// For the ColorPicker: picking a colour switches to Custom.
    var customColor: Binding<Color> {
        Binding(get: { self.color }, set: { self.setHex($0.hexString) })
    }
}

extension View {
    /// The prominent (filled) button in the accent, with a black or white label that stays
    /// readable on any accent.
    func boloProminentButton() -> some View {
        buttonStyle(.glassProminent).foregroundStyle(Color.onBoloAccent)
    }

    /// Tints system controls (switches, prominent buttons, pickers, links, selection) with the
    /// user's accent. Applied at the root of every Bolo window and panel. With "Use system accent
    /// colour" on, controls keep the system's own accent.
    func boloTint() -> some View { modifier(BoloTint()) }
}

private struct BoloTint: ViewModifier {
    func body(content: Content) -> some View {
        let store = AccentTheme.store
        content.tint(store.theme == .system ? nil : store.color)
    }
}

/// Settings › General › Appearance › Accent colour: swatches, a rainbow swatch for any colour,
/// and the current colour as an editable hex value.
struct AccentThemePicker: View {
    @Bindable var store: AccentThemeStore = AccentTheme.store
    @State private var hexText = ""
    @FocusState private var hexFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AccentTheme.presets) { theme in
                swatch(theme)
            }
            rainbow
            Divider().frame(height: 18).padding(.horizontal, 4)
            hexField
        }
        .disabled(store.usesSystemAccent)
        .opacity(store.usesSystemAccent ? 0.45 : 1)
        .onAppear { hexText = store.hex }
        .onChange(of: store.hex) { _, new in if !hexFocused { hexText = new } }
    }

    private func swatch(_ theme: AccentTheme) -> some View {
        let selected = store.theme == theme
        return Button {
            store.theme = theme
        } label: {
            Circle()
                .fill(Color(hex: theme.presetHex!)!)
                .frame(width: 20, height: 20)
                .overlay { if selected { ring } }
                .padding(4)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(theme.label)
        .accessibilityLabel(theme.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The rainbow swatch: opens the system colour panel.
    private var rainbow: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(colors: [.red, .orange, .yellow, .green, .teal, .blue, .purple, .pink, .red],
                                      center: .center))
                .frame(width: 20, height: 20)
                .overlay { if store.theme == .custom { ring } }
                .allowsHitTesting(false)
            ColorPicker("Custom colour", selection: store.customColor, supportsOpacity: false)
                .labelsHidden()
                .opacity(0.02)
                .frame(width: 20, height: 20)
                .clipShape(Circle())
        }
        .padding(4)
        .help("Any colour…")
        .accessibilityLabel("Custom colour")
        .accessibilityAddTraits(store.theme == .custom ? .isSelected : [])
    }

    private var hexField: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4)
                .fill(store.color)
                .frame(width: 16, height: 16)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(0.15)))
                .accessibilityHidden(true)
            TextField("Hex colour", text: $hexText)
                .font(.system(size: 12, design: .monospaced))
                .textFieldStyle(.plain)
                .labelsHidden()
                .frame(width: 62)
                .focused($hexFocused)
                .onSubmit(commitHex)
                .onChange(of: hexFocused) { _, focused in if !focused { commitHex() } }
                .accessibilityLabel("Accent colour hex value")
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 6))
    }

    private func commitHex() {
        let text = hexText.hasPrefix("#") ? hexText : "#" + hexText
        if !store.setHex(text) { hexText = store.hex }
    }

    private var ring: some View {
        Circle().strokeBorder(.primary.opacity(0.85), lineWidth: 2.5).padding(-4)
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
