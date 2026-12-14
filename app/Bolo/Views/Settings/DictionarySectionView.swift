import SwiftUI

/// Settings › Dictionary: the dictionary module's view, plus the switches that hand the
/// dictionary to the speech engines (AppModel.useDictionaryWith…).
struct DictionarySectionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        DictionarySettingsView(showsTitle: false, accessory: AnyView(
            VStack(alignment: .leading, spacing: 16) {
                DictionaryStarterPacks(store: model.dictionary)
                DictionaryEngineHints()
            }))
    }
}

/// "Starter packs": bundled word lists (Personalization/Dictionary/Packs/*.json), each with a
/// switch and a "See words" list. Off until switched on; never mixed into the user's own words.
struct DictionaryStarterPacks: View {
    let store: DictionaryStore
    /// Packs whose word list is open.
    @State private var expanded: Set<String> = []

    var body: some View {
        if !store.availablePacks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Starter packs")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(Array(store.availablePacks.enumerated()), id: \.element.id) { index, pack in
                    if index > 0 { Divider() }
                    packRow(pack)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
        }
    }

    private func packRow(_ pack: DictionaryPack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pack.name).fontWeight(.semibold)
                    Text("\(pack.entries.count) words. \(pack.summary) Words you add win over these.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle(pack.name, isOn: Binding(
                    get: { store.isPackEnabled(pack.id) },
                    set: { store.setPack(pack.id, enabled: $0) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
            DisclosureGroup("See words", isExpanded: Binding(
                get: { expanded.contains(pack.id) },
                set: { if $0 { expanded.insert(pack.id) } else { expanded.remove(pack.id) } })) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(pack.groups, id: \.name) { group in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.name).font(.caption.weight(.semibold))
                            Text(group.items.map(\.phrase).joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.caption)
        }
    }
}

/// "Use my dictionary with Apple Speech / Parakeet", styled like the module's own toggle card.
struct DictionaryEngineHints: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 10) {
            row(title: "Use my dictionary with Apple Speech",
                subtitle: "Lowers overall accuracy today: Apple's only module that takes word lists recognises less well. Your words are still fixed after speech either way. English only.") {
                Toggle("Use my dictionary with Apple Speech", isOn: $model.useDictionaryWithApple)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
            Divider()
            row(title: "Use my dictionary with Parakeet",
                subtitle: model.parakeetVocabularyDownloaded
                    ? "Checks your words against the audio with a small extra model (+0.1 s, +80 MB while on)."
                    : "Needs a 98 MB model, downloaded once from Hugging Face. Then it works offline.") {
                if model.parakeetVocabularyDownloaded {
                    Toggle("Use my dictionary with Parakeet", isOn: $model.useDictionaryWithParakeet)
                        .toggleStyle(.switch)
                        .labelsHidden()
                } else if let progress = model.parakeetVocabularyProgress {
                    ProgressView(value: progress)
                        .frame(width: 120)
                } else {
                    Button("Download (98 MB)") { model.downloadParakeetVocabularyModel() }
                        .buttonStyle(.glass)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private func row<Trailing: View>(title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            trailing()
        }
    }
}
