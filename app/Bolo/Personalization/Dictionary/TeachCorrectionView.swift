import SwiftUI

/// History › "Teach a correction" (mockup: design/project/History.dc.html):
/// "Bolo heard X, always write Y", optionally fixing past dictations too.
struct TeachCorrectionView: View {
    let learner: CorrectionLearner
    /// Rewrites past dictations for a correction and returns how many changed. The app passes a
    /// closure over its SwiftData history (see `CorrectionLearner.rewrite(_:heard:write:)`).
    var fixPastDictations: ((HistoryCorrection) -> Int)?

    @State private var heard: String
    @State private var write = ""
    @State private var fixPast = true
    @State private var status: Status?

    private enum Status: Equatable {
        case saved(String)
        case failed(String)
    }

    /// - Parameter heard: Pre-fill, e.g. the word the user selected in "Bolo typed".
    init(learner: CorrectionLearner, heard: String = "", fixPastDictations: ((HistoryCorrection) -> Int)? = nil) {
        self.learner = learner
        self.fixPastDictations = fixPastDictations
        _heard = State(initialValue: heard)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Teach a correction").font(.headline)
            HStack(alignment: .bottom, spacing: 10) {
                labeled("Bolo heard", text: $heard, prompt: "Kubernets")
                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 9)
                labeled("Always write", text: $write, prompt: "Kubernetes")
            }
            Toggle("Also fix my past dictations", isOn: $fixPast)
                .disabled(fixPastDictations == nil)
            HStack {
                Group {
                    switch status {
                    case .saved(let text): Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .failed(let text): Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    case nil: Text("Saved to your Dictionary. Used by speech and cleanup.").foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
                Spacer()
                Button("Teach Bolo", action: teach)
                    .buttonStyle(.glassProminent)
                    .disabled(heard.trimmingCharacters(in: .whitespaces).isEmpty || write.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private func labeled(_ title: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(title, text: text, prompt: Text(prompt))
                .textFieldStyle(.roundedBorder)
                .onSubmit(teach)
        }
    }

    private func teach() {
        let correction = HistoryCorrection(heard: heard, write: write, fixPastDictations: fixPast)
        do {
            let entry = try learner.learn(from: correction)
            var text = "Bolo will write “\(entry.phrase)”."
            if fixPast, let fixPastDictations {
                let n = fixPastDictations(correction)
                if n > 0 { text += " Fixed \(n) past dictation\(n == 1 ? "" : "s")." }
            }
            status = .saved(text)
            write = ""
        } catch {
            status = .failed(error.localizedDescription)
        }
    }
}
