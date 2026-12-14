import SwiftUI

/// Settings › Dictionary: the dictionary module's view, plus the switches that hand the
/// dictionary to the speech engines (AppModel.useDictionaryWith…).
struct DictionarySectionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        DictionarySettingsView(showsTitle: false, accessory: AnyView(DictionaryEngineHints()))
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
