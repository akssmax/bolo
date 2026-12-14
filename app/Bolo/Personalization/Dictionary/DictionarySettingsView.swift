import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Settings › Dictionary (mockup: design/project/Settings-Dictionary.dc.html).
/// Add words, see what Bolo learned, delete with undo, import/export a plain-text list.
struct DictionarySettingsView: View {
    var store: DictionaryStore = .shared
    /// Off inside Settings, where the window's title bar already says "Dictionary".
    var showsTitle = true
    /// Extra settings shown under "Learn from my corrections" (the app's engine switches).
    var accessory: AnyView?

    @Environment(\.undoManager) private var undoManager
    @State private var newPhrase = ""
    @State private var newSoundsLike = ""
    @State private var filter: DictionaryStore.Filter = .all
    @State private var query = ""
    @State private var error: String?
    @State private var editing: DictionaryEntry?
    @State private var undoBanner: UndoBanner?
    @FocusState private var phraseFocused: Bool

    private struct UndoBanner: Identifiable {
        let id = UUID()
        let text: String
        let removed: [(index: Int, entry: DictionaryEntry)]
    }

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 16) {
            header
            addBar
            learnToggle(isOn: $store.learnFromCorrections)
            if let accessory { accessory }
            filterBar
            table
            if let message = store.lastError {
                Text(message).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 440, alignment: .top)
        .overlay(alignment: .bottom) { undoOverlay }
        .animation(.snappy, value: undoBanner?.id)
        .sheet(item: $editing) { entry in
            EditEntrySheet(entry: entry) { updated in
                do { try store.update(updated); return nil } catch { return error.localizedDescription }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            if showsTitle {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dictionary").font(.title2.bold())
                    Text("Names and words Bolo should always get right.").foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                Button("Import list…", action: importList)
                Button("Export list…", action: exportList).disabled(store.entries.isEmpty)
                Divider()
                Button("Remove learned words", role: .destructive) { deleteWithUndo(store.entries.filter { $0.source == .learned }) }
                    .disabled(!store.entries.contains { $0.source == .learned })
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Import or export a plain-text list")
        }
    }

    // MARK: Add

    private var addBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 10) {
                field("Word or name", text: $newPhrase, prompt: "e.g. Kubernetes")
                    .focused($phraseFocused)
                field("Sounds like (optional)", text: $newSoundsLike, prompt: "e.g. cooper netties")
                Button("Add word", action: add)
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(newPhrase.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(title, text: text, prompt: Text(prompt))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .glassEffect(.regular, in: .rect(cornerRadius: 10))
                .onSubmit(add)
        }
    }

    private func add() {
        let sounds = newSoundsLike.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        do {
            try store.add(phrase: newPhrase, soundsLike: sounds, source: .added)
            newPhrase = ""
            newSoundsLike = ""
            error = nil
            phraseFocused = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: Learn toggle

    private func learnToggle(isOn: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Learn from my corrections").fontWeight(.semibold)
                Text("When you fix a word Bolo typed, or teach one in History, Bolo remembers it. Checked on this Mac only.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Learn from my corrections", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    // MARK: Filter and table

    private var filterBar: some View {
        HStack(spacing: 12) {
            Picker("Show", selection: $filter) {
                ForEach(DictionaryStore.Filter.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Text("Words help both speech and cleanup.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            TextField("Search", text: $query, prompt: Text("Search"))
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 160)
        }
    }

    private var rows: [DictionaryEntry] { store.search(query, filter: filter) }

    private var table: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Text("Word").frame(maxWidth: .infinity, alignment: .leading)
                Text("Bolo used to hear").frame(maxWidth: .infinity, alignment: .leading)
                Text("Source").frame(width: 190, alignment: .leading)
                Color.clear.frame(width: 28)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            if rows.isEmpty {
                Divider()
                Text(emptyText)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { entry in
                            Divider()
                            row(entry)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private var emptyText: String {
        if !query.isEmpty { return "No words match “\(query)”." }
        switch filter {
        case .learned: return "Nothing learned yet. Fix a word Bolo typed and it shows up here."
        default: return "Add names, brands and jargon Bolo should spell your way."
        }
    }

    private func row(_ entry: DictionaryEntry) -> some View {
        HStack(spacing: 16) {
            Text(entry.phrase)
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(entry.soundsLike.isEmpty ? "—" : entry.soundsLike.map { "“\($0)”" }.joined(separator: ", "))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            SourceBadge(source: entry.source)
                .frame(width: 190, alignment: .leading)
            Button {
                deleteWithUndo([entry])
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .frame(width: 28)
            .help("Delete “\(entry.phrase)”")
        }
        .padding(.horizontal, 16)
        .frame(height: 42)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { editing = entry }
        .contextMenu {
            Button("Edit…") { editing = entry }
            Button("Delete", role: .destructive) { deleteWithUndo([entry]) }
        }
    }

    // MARK: Delete with undo

    private func deleteWithUndo(_ entries: [DictionaryEntry]) {
        let removed = store.delete(ids: Set(entries.map(\.id)))
        guard !removed.isEmpty else { return }
        let store = self.store
        undoManager?.registerUndo(withTarget: store) { store in
            MainActor.assumeIsolated { store.restore(removed) }
        }
        undoManager?.setActionName(removed.count == 1 ? "Delete Word" : "Delete Words")
        let text = removed.count == 1 ? "Deleted “\(removed[0].entry.phrase)”" : "Deleted \(removed.count) words"
        let banner = UndoBanner(text: text, removed: removed)
        undoBanner = banner
        Task {
            try? await Task.sleep(for: .seconds(6))
            if undoBanner?.id == banner.id { undoBanner = nil }
        }
    }

    @ViewBuilder private var undoOverlay: some View {
        if let banner = undoBanner {
            HStack(spacing: 12) {
                Text(banner.text)
                Button("Undo") {
                    store.restore(banner.removed)
                    undoManager?.removeAllActions(withTarget: store)
                    undoBanner = nil
                }
                .buttonStyle(.glass)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Import and export (local files only)

    private func importList() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .text]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        let count = store.importPlainText(text)
        error = count == 0 ? "No words found in \(url.lastPathComponent)." : nil
    }

    private func exportList() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Bolo Dictionary.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.exportPlainText().write(to: url, atomically: true, encoding: .utf8)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// "Added by you" / "Learned from a correction".
struct SourceBadge: View {
    let source: DictionaryEntry.Source

    var body: some View {
        Text(source == .added ? "Added by you" : "Learned from a correction")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .glassEffect(source == .learned ? .regular.tint(.orange.opacity(0.45)) : .regular, in: .capsule)
            .fixedSize()
    }
}

/// Edit one entry's spelling and "sounds like" list.
private struct EditEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: DictionaryEntry
    /// Saves; returns an error message or nil.
    let save: (DictionaryEntry) -> String?
    @State private var phrase: String
    @State private var soundsLike: String
    @State private var error: String?

    init(entry: DictionaryEntry, save: @escaping (DictionaryEntry) -> String?) {
        self.entry = entry
        self.save = save
        _phrase = State(initialValue: entry.phrase)
        _soundsLike = State(initialValue: entry.soundsLike.joined(separator: ", "))
    }

    var body: some View {
        Form {
            TextField("Word or name", text: $phrase)
            TextField("Sounds like", text: $soundsLike, prompt: Text("Separate with commas"))
            if let error { Text(error).foregroundStyle(.red).font(.caption) }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    var updated = entry
                    updated.phrase = phrase
                    updated.soundsLike = soundsLike.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    if let message = save(updated) { error = message } else { dismiss() }
                }
            }
        }
    }
}
