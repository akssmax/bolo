import SwiftUI

/// A small coloured capsule: "Installed", "Built in", "Ready", "Coming soon".
struct StatusPill: View {
    enum Tone {
        case good, warning, info, neutral, brand

        var color: Color {
            switch self {
            case .good: .green
            case .warning: .orange
            case .info: .boloAccent
            case .neutral: .secondary
            case .brand: .boloOrange
            }
        }
    }

    let text: String
    var tone: Tone = .neutral
    var icon: String?

    init(_ text: String, tone: Tone = .neutral, icon: String? = nil) {
        self.text = text
        self.tone = tone
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 9.5, weight: .bold)) }
            Text(text)
        }
        .font(.system(size: 11, weight: .semibold))
        .lineLimit(1)
        .foregroundStyle(tone == .neutral ? AnyShapeStyle(.secondary) : AnyShapeStyle(tone.color))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tone.color.opacity(tone == .neutral ? 0.12 : 0.16), in: .capsule)
        .overlay(Capsule().strokeBorder(tone.color.opacity(0.35), lineWidth: 0.5))
    }
}

/// Kept for older call sites: a status pill that's green when `ok`, orange otherwise.
struct StatusBadge: View {
    let text: String
    let ok: Bool

    var body: some View {
        StatusPill(text, tone: ok ? .good : .warning)
    }
}

/// A glass segmented control like the mockups' "English · Hinglish · Auto".
struct SegmentedGlass<T: Hashable>: View {
    @Binding var selection: T
    let options: [T]
    var compact = false
    let label: (T) -> String
    @Namespace private var ns

    init(selection: Binding<T>, options: [T], compact: Bool = false, label: @escaping (T) -> String) {
        _selection = selection
        self.options = options
        self.compact = compact
        self.label = label
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? Color.black.opacity(0.85) : Color.primary)
                        .padding(.horizontal, compact ? 12 : 8)
                        .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 26 : 30)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(.white)
                                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "sel", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.primary.opacity(0.07), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.08)))
        .fixedSize(horizontal: compact, vertical: false)
    }
}

/// "Nothing leaves your Mac · Speech and cleanup run on this Mac."
struct PrivacyBadge: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label {
                Text("Nothing leaves your Mac").font(.system(size: 12, weight: .semibold))
            } icon: {
                Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Color.boloOrange)
            }
            Text("Speech and cleanup run on this Mac.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}
