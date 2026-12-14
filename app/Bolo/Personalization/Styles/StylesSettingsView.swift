import SwiftUI

/// Settings › Language & style. Matches `Settings-Language.dc.html`: "Your English" (US / UK / Indian),
/// Hinglish and the default mode, then a per-app table of mode and style with "Add an app".
struct StylesSettingsView: View {
    @Bindable var store: StyleSettingsStore
    /// The app's global language (`AppModel.language`), shown as "Default mode".
    @Binding var defaultMode: DictationLanguage

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Picker("Spelling and phrasing", selection: $store.settings.variant) {
                        ForEach(EnglishVariant.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                } label: {
                    Text("Spelling and phrasing")
                    Text("Example: “\(store.settings.variant.example)”")
                }
            } header: {
                Text("Your English")
            }

            Section("Hinglish") {
                Toggle(isOn: $store.settings.hinglishEnabled) {
                    Text("Hinglish")
                    Text("Typed in Roman script, the way you'd text it. Never translated.")
                }
                LabeledContent {
                    Picker("Default mode", selection: $defaultMode) {
                        ForEach(DictationLanguage.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                } label: {
                    Text("Default mode")
                    Text("Auto picks per app, below.")
                }
            }

            Section {
                PerAppTable(settings: $store.settings)
            } header: {
                Text("Per-app styles")
            } footer: {
                HStack {
                    AddAppMenu(excluding: Set(store.settings.apps.map(\.bundleID))) { app in
                        let category = AppCategorizer.category(bundleID: app.bundleID)
                        store.settings.addApp(bundleID: app.bundleID, name: app.name, mode: nil,
                                              style: store.settings.style(for: category))
                    }
                    Spacer()
                }
                .padding(.top, 6)
            }

            Section {
                ForEach(AppCategory.allCases) { category in
                    Picker(selection: categoryBinding(category)) {
                        ForEach(Style.allCases) { style in
                            Text(style == category.defaultStyle ? "\(style.label) (default)" : style.label).tag(style)
                        }
                    } label: {
                        Label(category.label, systemImage: category.systemImage)
                    }
                }
                Toggle("Very casual starts personal messages in lower case", isOn: $store.settings.lowercaseVeryCasual)
            } header: {
                Text("Every other app")
            } footer: {
                Text("Apps not in the table use the style for their kind. In browsers Bolo looks at the site (Gmail, WhatsApp Web, ChatGPT, Google Docs…) to tell which kind it is. AI apps get your words as you said them; terminals and code editors get plain text with no capitals or full stop added.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 520, minHeight: 460)
    }

    private func categoryBinding(_ category: AppCategory) -> Binding<Style> {
        Binding(get: { store.settings.style(for: category) },
                set: { store.settings.setStyle($0, for: category) })
    }
}

/// App | Mode | Style rows, as in the mockup.
private struct PerAppTable: View {
    @Binding var settings: StyleSettings

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                Text("App")
                Text("Mode")
                Text("Style")
                Color.clear.frame(width: 1, height: 1)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            ForEach($settings.apps) { $row in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    HStack(spacing: 10) {
                        AppIconView(bundleID: row.bundleID, name: row.name)
                        Text(row.name).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Picker("Mode", selection: $row.mode) {
                        Text("Default").tag(DictationLanguage?.none)
                        Divider()
                        ForEach(DictationLanguage.allCases) { Text($0.label).tag(DictationLanguage?.some($0)) }
                    }
                    .labelsHidden()
                    .frame(width: 130)
                    .disabled(!settings.hinglishEnabled)
                    StylePicker(style: styleBinding($row))
                    Button {
                        settings.removeApp(bundleID: row.bundleID)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Remove \(row.name)")
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func styleBinding(_ row: Binding<AppStyleOverride>) -> Binding<Style> {
        Binding(get: {
            row.wrappedValue.style ?? settings.style(for: AppCategorizer.category(bundleID: row.wrappedValue.bundleID))
        }, set: { row.wrappedValue.style = $0 })
    }
}

/// Formal / Casual / Code as a segmented control, like the mockup, with the other styles one click away.
struct StylePicker: View {
    @Binding var style: Style
    static let primary: [Style] = [.formal, .casual, .code]

    var body: some View {
        HStack(spacing: 4) {
            Picker("Style", selection: $style) {
                ForEach(Self.primary) { Text($0.label).tag($0) }
                if !Self.primary.contains(style) { Text(style.label).tag(style) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Menu {
                ForEach(Style.allCases) { s in
                    Button {
                        style = s
                    } label: {
                        if s == style { Label(s.label, systemImage: "checkmark") } else { Text(s.label) }
                    }
                    .help(s.example)
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .fixedSize()
            .help("More styles: Very casual, Excited, Raw")
        }
    }
}
