import SwiftUI

/// Bolo's colours. Accent is the system blue the mockups use; brand orange is for small
/// moments only (the privacy badge lock, "coming soon" chips).
extension Color {
    static let boloAccent = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)   // #0a84ff
    static let boloOrange = Color(red: 255 / 255, green: 138 / 255, blue: 76 / 255)   // #ff8a4c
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
