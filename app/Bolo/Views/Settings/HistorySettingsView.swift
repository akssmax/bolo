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
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: SettingsSection.history.title, subtitle: SettingsSection.history.subtitle) {
                Text("\(records.count) dictations")
            }
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search what you said", text: $query)
                        .textFieldStyle(.plain)
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .glassEffect(.regular, in: .rect(cornerRadius: 9))
                .frame(maxWidth: 300)
                Toggle("Show what you said", isOn: $showRaw)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Button("Clear all", role: .destructive) { confirmClear = true }
                    .buttonStyle(.glass)
                    .disabled(records.isEmpty)
            }
            if records.isEmpty {
                empty
            } else {
                HStack(alignment: .top, spacing: 14) {
                    list.frame(width: 300)
                    if let selected { detail(selected) }
                }
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
        VStack(spacing: 8) {
            IconTile("clock.arrow.circlepath", size: 44)
            Text("Nothing yet").font(.system(size: 15, weight: .semibold))
            Text("Hold \(model.hotkey.keyCaps.joined(separator: " ")) and speak. Your dictations show up here, kept only on this Mac.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
        .glassCard()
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
                        .background(isSelected ? Color.boloAccent.opacity(0.18) : Color.primary.opacity(0.05),
                                    in: .rect(cornerRadius: 10))
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.boloAccent.opacity(0.5))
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
            .padding(8)
        }
        .glassCard(cornerRadius: 16)
    }

    private func detail(_ record: DictationRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) in \(record.appName)")
                        .font(.system(size: 18, weight: .bold))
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
                .buttonStyle(.glass)
                Button(role: .destructive) {
                    delete(record)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.glass)
                .help("Delete")
            }
            quote("You said", record.rawText, italic: true)
            quote("Bolo typed", record.cleanedText, italic: false)
            Spacer(minLength: 0)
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
        .glassCard()
    }

    private func delete(_ record: DictationRecord) {
        if record.persistentModelID == selectedID { selectedID = nil }
        context.delete(record)
        try? context.save()
    }
}
