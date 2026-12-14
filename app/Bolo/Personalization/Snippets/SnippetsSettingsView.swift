import SwiftUI
import UniformTypeIdentifiers

/// Settings › Snippets: say a short cue, get the full text. Matches `Settings-Snippets.dc.html`:
/// the list of cues on the left, an editor ("When you say" / "Bolo types" / "Works in") on the right.
struct SnippetsSettingsView: View {
    @Bindable var store: SnippetStore
    /// Off inside Settings, where the window's title bar already says "Snippets".
    var showsTitle = true

    @State private var selection: Snippet.ID?
    @State private var draft = Draft()
    @State private var error: String?
    @State private var importing = false
    @State private var exporting = false
    @State private var notice: String?

    /// The editor's working copy. `id == nil` is a new snippet.
    struct Draft: Equatable {
        var id: Snippet.ID?
        var cue = ""
        var text = ""
        var apps: [String] = []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            HStack(alignment: .top, spacing: 16) {
                sidebar.frame(width: 260)
                editor
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 460)
        .onAppear { if selection == nil { selection = store.snippets.first?.id; select(selection) } }
        .task { await InstalledAppsCache.preload() }
        .onChange(of: selection) { _, id in select(id) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            guard case .success(let url) = result else { return }
            do {
                let r = try store.importFile(at: url)
                notice = "Imported \(r.added) snippet\(r.added == 1 ? "" : "s")" + (r.skipped.isEmpty ? "." : ", skipped \(r.skipped.count) (duplicates or too long).")
            } catch {
                notice = error.localizedDescription
            }
        }
        .fileExporter(isPresented: $exporting, document: SnippetsDocument(data: (try? store.exportData()) ?? Data()),
                      contentType: .json, defaultFilename: "Bolo Snippets") { _ in }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            if showsTitle {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Snippets").font(.largeTitle.bold())
                    Text("Say a short cue, get the full text.").foregroundStyle(.secondary)
                }
            }
            Spacer()
            Menu {
                Button("Import…") { importing = true }
                Button("Export…") { exporting = true }.disabled(store.snippets.isEmpty)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .fixedSize()
            .help("Import or export snippets")
        }
    }

    // MARK: - List

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            List(selection: $selection) {
                ForEach(store.snippets) { snippet in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("“\(snippet.cue)”").fontWeight(.semibold)
                        Text(snippet.text.replacingOccurrences(of: "\n", with: " "))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .padding(.vertical, 4)
                    .tag(snippet.id)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .overlay {
                if store.snippets.isEmpty {
                    ContentUnavailableView("No snippets yet", systemImage: "text.badge.plus",
                                           description: Text("Try “my address” or “booking link”."))
                }
            }
            Button {
                selection = nil
                select(nil)
            } label: {
                Label("New snippet", systemImage: "plus")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            if let notice {
                Text(notice).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
            }
            if let loadError = store.loadError {
                Text(loadError).font(.caption).foregroundStyle(.red).padding(.horizontal, 12)
            }
        }
    }

    // MARK: - Editor

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("When you say").font(.caption).foregroundStyle(.secondary)
                TextField("booking link", text: $draft.cue)
                    .textFieldStyle(.roundedBorder)
                    .fontWeight(.semibold)
                    .onChange(of: draft.cue) { _, v in if v.count > Snippet.maxCueLength { draft.cue = String(v.prefix(Snippet.maxCueLength)) } }
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Bolo types").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(draft.text.count) / \(Snippet.maxTextLength)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(draft.text.count > Snippet.maxTextLength ? .red : .secondary)
                }
                TextEditor(text: $draft.text)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(minHeight: 110)
                    .background(.background.opacity(0.5), in: .rect(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
                Text("Add {date}, {time} or {day} to fill them in when Bolo types it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("Works in")
                Spacer()
                worksInMenu
            }
            if !draft.cue.trimmingCharacters(in: .whitespaces).isEmpty {
                let cue = draft.cue.trimmingCharacters(in: .whitespaces)
                Text("Say “\(cue)” on its own, or inside a sentence: “start with my \(cue)”.")
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.fill.quaternary, in: .rect(cornerRadius: 12))
            }
            SnippetTestField(snippets: previewSnippets)
            if let error {
                Text(error).font(.callout).foregroundStyle(.red)
            }
            Spacer(minLength: 0)
            HStack {
                if draft.id != nil {
                    Button("Delete", role: .destructive) { deleteSelected() }
                        .buttonStyle(.glass)
                        .tint(.red)
                }
                Spacer()
                Button("Save") { save() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(draft.cue.trimmingCharacters(in: .whitespaces).isEmpty || draft.text.isEmpty || !isDirty)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private var worksInMenu: some View {
        Menu {
            Button {
                draft.apps = []
            } label: {
                if draft.apps.isEmpty { Label("All apps", systemImage: "checkmark") } else { Text("All apps") }
            }
            if !draft.apps.isEmpty {
                Section("Only in") {
                    ForEach(draft.apps, id: \.self) { id in
                        Button {
                            draft.apps.removeAll { $0 == id }
                        } label: {
                            Label(AppCatalog.name(for: id), systemImage: "checkmark")
                        }
                    }
                }
            }
            Divider()
            Menu("Add an app") {
                AddAppMenuItems(excluding: Set(draft.apps)) { app in
                    draft.apps.append(app.bundleID)
                }
            }
        } label: {
            Text(worksInLabel).frame(width: 140, alignment: .leading)
        }
        .fixedSize()
    }

    private var worksInLabel: String {
        switch draft.apps.count {
        case 0: "All apps"
        case 1: AppCatalog.name(for: draft.apps[0])
        default: "\(draft.apps.count) apps"
        }
    }

    // MARK: - Actions

    /// The saved snippets with the draft in place of the one being edited, for the test field.
    private var previewSnippets: [Snippet] {
        var list = store.snippets.filter { $0.id != draft.id }
        if !draft.cue.isEmpty, !draft.text.isEmpty {
            list.append(Snippet(id: draft.id ?? UUID(), cue: draft.cue, text: draft.text, apps: nil))
        }
        return list
    }

    private var isDirty: Bool {
        guard let id = draft.id, let saved = store.snippet(id: id) else { return true }
        return saved.cue != draft.cue || saved.text != draft.text || (saved.apps ?? []) != draft.apps
    }

    private func select(_ id: Snippet.ID?) {
        error = nil
        if let id, let s = store.snippet(id: id) {
            draft = Draft(id: s.id, cue: s.cue, text: s.text, apps: s.apps ?? [])
        } else {
            draft = Draft()
        }
    }

    private func save() {
        do {
            if let id = draft.id, var s = store.snippet(id: id) {
                s.cue = draft.cue
                s.text = draft.text
                s.apps = draft.apps
                try store.update(s)
            } else {
                let s = try store.add(cue: draft.cue, text: draft.text, apps: draft.apps)
                selection = s.id
                draft.id = s.id
            }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func deleteSelected() {
        guard let id = draft.id else { return }
        store.delete(id: id)
        selection = store.snippets.first?.id
        select(selection)
    }
}

/// "Try it": type what you'd say and see what Bolo would type.
struct SnippetTestField: View {
    var snippets: [Snippet]
    @State private var phrase = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Try it").font(.caption).foregroundStyle(.secondary)
            TextField("Type what you'd say, e.g. “insert my booking link”", text: $phrase)
                .textFieldStyle(.roundedBorder)
            if !phrase.isEmpty {
                if let match = SnippetMatcher.match(phrase, in: snippets, bundleID: nil) {
                    Text(match.text())
                        .font(.callout)
                        .textSelection(.enabled)
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("No snippet. Bolo would type this as you said it.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Wraps exported JSON for `fileExporter`.
struct SnippetsDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
