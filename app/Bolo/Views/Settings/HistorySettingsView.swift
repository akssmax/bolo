import SwiftData
import SwiftUI

/// Settings › History (mockup: History.dc.html): a list of dictations on the left, the
/// selected one on the right with what you said and what Bolo typed.
struct HistorySettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query(sort: \DictationRecord.date, order: .reverse) private var records: [DictationRecord]
    @State private var showRaw = false
    @State private var query = ""
    @State private var selectedID: PersistentIdentifier?
    @State private var confirmClear = false

    private var filtered: [DictationRecord] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return records }
        return records.filter {
            $0.cleanedText.localizedCaseInsensitiveContains(q) || $0.rawText.localizedCaseInsensitiveContains(q)
                || $0.appName.localizedCaseInsensitiveContains(q)
        }
    }

    private var selected: DictationRecord? {
        records.first { $0.persistentModelID == selectedID } ?? filtered.first
    }

    var body: some View {
        Group {
            if records.isEmpty {
                empty
            } else {
                HStack(alignment: .top, spacing: 16) {
                    list
                        .frame(minWidth: 220, idealWidth: 280, maxWidth: 300)
                        .frame(minHeight: 0, maxHeight: .infinity)
                    if let selected {
                        ScrollView { detail(selected) }
                            .frame(minHeight: 0, maxHeight: .infinity)
                    }
                }
                .padding(20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .searchable(text: $query, placement: .toolbar, prompt: "Search what you said")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: $showRaw) {
                    Label("Show what you said", systemImage: "text.quote")
                }
                .help("Show what you said under each dictation")
                Button(role: .destructive) {
                    confirmClear = true
                } label: {
                    Label("Clear all", systemImage: "trash")
                }
                .help("Delete all \(records.count) dictations")
                .disabled(records.isEmpty)
            }
        }
        .confirmationDialog("Delete all \(records.count) dictations?", isPresented: $confirmClear) {
            Button("Delete All", role: .destructive) {
                try? context.delete(model: DictationRecord.self)
                try? context.save()
            }
        } message: {
            Text("They're only stored on this Mac. This can't be undone.")
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("Nothing yet", systemImage: "clock.arrow.circlepath")
        } description: {
            Text("Hold \(model.hotkey.keyCaps.joined(separator: " ")) and speak. Your dictations show up here, kept only on this Mac.")
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(filtered) { record in
                    let isSelected = record.persistentModelID == selected?.persistentModelID
                    Button {
                        selectedID = record.persistentModelID
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text("\(record.date.formatted(date: .omitted, time: .shortened)) · \(record.appName)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if record.engine.localizedCaseInsensitiveContains("hinglish") {
                                    StatusPill("Hinglish")
                                }
                            }
                            Text(record.cleanedText)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(showRaw ? 3 : 1)
                            if showRaw, record.rawText != record.cleanedText {
                                Text("Said: \(record.rawText)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSelected ? Color.accentColor.opacity(0.18) : .clear,
                                    in: .rect(cornerRadius: 8))
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor.opacity(0.5))
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Copy") { model.copyToClipboard(record.cleanedText) }
                        Button("Delete", role: .destructive) { delete(record) }
                    }
                }
            }
            .padding(6)
        }
        .background(.background.secondary, in: .rect(cornerRadius: 12))
    }

    private func detail(_ record: DictationRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) in \(record.appName)")
                        .font(.title3.bold())
                    Text("\(record.engine) · \(Int(record.duration.rounded())) seconds")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    model.copyToClipboard(record.cleanedText)
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                Button(role: .destructive) {
                    delete(record)
                } label: {
                    Image(systemName: "trash")
                }
                .help("Delete")
            }
            quote("You said", record.rawText, italic: true)
            quote("Bolo typed", record.cleanedText, italic: false)
            TeachCorrectionView(learner: model.learner) { correction in
                fixPast(correction)
            }
            .id(record.persistentModelID) // fresh fields for each dictation
            .padding(14)
            .background(.background.secondary, in: .rect(cornerRadius: 12))
            Text("Kept only on this Mac. Right-click a dictation to copy or delete it.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func quote(_ label: String, _ text: String, italic: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .kerning(0.4)
                .foregroundStyle(.secondary)
            Text(italic ? "“\(text)”" : text)
                .font(.system(size: 14.5))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
    }

    /// "Also fix my past dictations": rewrites what Bolo typed in every saved dictation.
    private func fixPast(_ correction: HistoryCorrection) -> Int {
        var changed = 0
        for record in records {
            if let fixed = CorrectionLearner.rewrite(record.cleanedText, heard: correction.heard, write: correction.write),
               fixed != record.cleanedText {
                record.cleanedText = fixed
                changed += 1
            }
        }
        if changed > 0 { try? context.save() }
        return changed
    }

    private func delete(_ record: DictationRecord) {
        if record.persistentModelID == selectedID { selectedID = nil }
        context.delete(record)
        try? context.save()
    }
}
