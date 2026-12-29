import AppKit
import Observation
import SwiftData

/// The whole dictation loop: hotkey → record → transcribe → clean up → insert → history.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    enum Phase: Equatable {
        case idle
        case recording(handsFree: Bool)
        case transcribing
        /// A short note in the pill, e.g. "Copied — press ⌘V".
        case message(String)
    }

    // MARK: Settings (saved in UserDefaults)

    var language: DictationLanguage {
        didSet { defaults.set(language.rawValue, forKey: "language"); prepareHinglishIfNeeded() }
    }
    var aiCleanup: Bool {
        didSet { defaults.set(aiCleanup, forKey: "aiCleanup") }
    }
    /// How much cleanup changes what you said: None, Light (default) or Medium.
    var cleanupLevel: CleanupLevel {
        didSet { defaults.set(cleanupLevel.rawValue, forKey: "cleanupLevel") }
    }
    var hotkey: HotkeyChoice {
        didSet { defaults.set(hotkey.rawValue, forKey: "hotkey"); monitor.choice = hotkey; machine = HotkeyMachine() }
    }
    var accent: AppleAccent {
        didSet {
            defaults.set(accent.rawValue, forKey: "accent")
            apple = AppleSpeechTranscriber(accent: accent)
            prepareApple()
        }
    }
    var englishEngine: SpeechEngine {
        didSet { defaults.set(englishEngine.rawValue, forKey: "englishEngine") }
    }
    /// Bias Apple Speech towards dictionary words. Off by default: the only Apple module that
    /// takes hints recognises worse overall (see AppleSpeechTranscriber.vocabulary).
    var useDictionaryWithApple: Bool {
        didSet { defaults.set(useDictionaryWithApple, forKey: "useDictionaryWithApple"); refreshVocabulary() }
    }
    /// Bias Parakeet towards dictionary words with FluidAudio's CTC rescoring. Needs the 98 MB
    /// CTC model, downloaded only when the user asks (`downloadParakeetVocabularyModel`).
    var useDictionaryWithParakeet: Bool {
        didSet { defaults.set(useDictionaryWithParakeet, forKey: "useDictionaryWithParakeet"); refreshVocabulary() }
    }
    /// Download progress of the CTC model, 0…1, while downloading.
    private(set) var parakeetVocabularyProgress: Double?
    private(set) var parakeetVocabularyDownloaded = ParakeetVocabulary.isModelDownloaded

    /// Show words in the pill while you speak. The pasted text is still the cleaned version.
    var livePreview: Bool {
        didSet { defaults.set(livePreview, forKey: "livePreview") }
    }

    // MARK: State

    private(set) var phase: Phase = .idle
    private(set) var levels: [Float] = Array(repeating: 0, count: 28)
    private(set) var recordingStarted: Date?
    /// Live words for the pill: settled text, and the last few words still being worked out.
    private(set) var liveSettled = ""
    private(set) var liveVolatile = ""
    private(set) var appleStatus = "Setting up…"
    private(set) var appleReady = false
    private(set) var parakeetReady = false
    private(set) var parakeetProgress: Double?
    private(set) var parakeetStatus = ParakeetTranscriber.isDownloaded ? "Downloaded" : "Not downloaded"
    private(set) var hotkeyActive = false
    private(set) var micStatus = Permissions.microphone
    private(set) var accessibilityStatus = Permissions.accessibility
    /// Bolo's memory footprint (as Activity Monitor shows it), refreshed every second.
    private(set) var appMemory: UInt64?
    /// Apple's speech service, which runs outside Bolo.
    private(set) var appleServiceMemory: UInt64 = 0
    /// How much loading Parakeet added to Bolo's footprint.
    private(set) var parakeetMemory: UInt64?
    /// The last thing typed, shown in the menu's "You said / Typed as" preview.
    private(set) var lastRaw: String?
    /// The last text Bolo typed, for ⌃⌘V.
    @ObservationIgnored private var lastInserted: String?

    let container: ModelContainer
    let isTesting: Bool

    // MARK: Parts

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let recorder = AudioRecorder()
    @ObservationIgnored private let monitor = HotkeyMonitor()
    @ObservationIgnored private let inserter = Inserter()
    /// The personal dictionary (Personalization/Dictionary).
    @ObservationIgnored let dictionary = DictionaryStore.shared
    /// Voice shortcuts ("my address"). Saved in Application Support.
    let snippets = SnippetStore()
    /// Language & style: spelling variant, per-category and per-app styles and modes.
    let styles = StyleSettingsStore()
    /// The app and (for browsers) the site being dictated into, read off the main thread while
    /// you speak.
    @ObservationIgnored private var contextTask: Task<AppContext, Never>?
    /// The language for the current dictation: the app's own mode in Language & style, else the menu's.
    @ObservationIgnored private var recordingLanguage: DictationLanguage = .english
    /// The last dictation's cleanup, kept for "Undo AI edit" (`undoText`).
    @ObservationIgnored private(set) var lastCleanup: CleanupOutcome?
    /// Learns dictionary words from the user's own fixes after Bolo types.
    @ObservationIgnored lazy var learner: CorrectionLearner = {
        let learner = CorrectionLearner(store: dictionary)
        learner.onLearn = { [weak self] entries in
            guard let self, !entries.isEmpty else { return }
            self.refreshVocabulary()
            // Don't interrupt a dictation with it.
            if case .idle = self.phase {
                self.show(message: "Learned " + entries.map { "“\($0.phrase)”" }.joined(separator: ", "))
            }
        }
        return learner
    }()
    @ObservationIgnored private let parakeetVocabulary = ParakeetVocabulary()
    @ObservationIgnored private lazy var commandMode = CommandMode(inserter: inserter) { [weak self] in self?.show(message: $0) }
    @ObservationIgnored private var machine = HotkeyMachine()
    @ObservationIgnored private var apple: AppleSpeechTranscriber
    @ObservationIgnored private var hinglishApple: AppleSpeechTranscriber?
    @ObservationIgnored private let parakeet = ParakeetTranscriber()
    @ObservationIgnored private var active: Transcriber?
    @ObservationIgnored private var beginTask: Task<Bool, Never>?
    @ObservationIgnored private var fed = 0
    @ObservationIgnored private var sessionOpen = false
    /// When Parakeet does the real transcription, Apple Speech runs alongside only for the live text.
    @ObservationIgnored private var preview: AppleSpeechTranscriber?
    @ObservationIgnored private var previewFed = 0
    @ObservationIgnored private var previewOpen = false
    @ObservationIgnored private var session = 0
    /// Set while the microphone is opening (usually ~0.1 s, longer for Bluetooth): the session it's for.
    @ObservationIgnored private var starting: Int?
    @ObservationIgnored private var startHandsFree = false
    @ObservationIgnored private var target: NSRunningApplication?
    @ObservationIgnored private var messageTask: Task<Void, Never>?
    @ObservationIgnored private var poller: ActivityPoller?
    @ObservationIgnored lazy var pill = PillController(model: self)

    private init() {
        let env = ProcessInfo.processInfo.environment
        isTesting = env["XCTestConfigurationFilePath"] != nil || env["XCTestBundlePath"] != nil
        language = DictationLanguage(rawValue: defaults.string(forKey: "language") ?? "") ?? .english
        aiCleanup = defaults.object(forKey: "aiCleanup") as? Bool ?? true
        cleanupLevel = CleanupLevel(rawValue: defaults.string(forKey: "cleanupLevel") ?? "") ?? .light
        hotkey = HotkeyChoice(rawValue: defaults.string(forKey: "hotkey") ?? "") ?? .fn
        let accent = AppleAccent(rawValue: defaults.string(forKey: "accent") ?? "") ?? .systemDefault
        self.accent = accent
        englishEngine = SpeechEngine(rawValue: defaults.string(forKey: "englishEngine") ?? "") ?? .apple
        livePreview = defaults.object(forKey: "livePreview") as? Bool ?? true
        useDictionaryWithApple = defaults.bool(forKey: "useDictionaryWithApple")
        useDictionaryWithParakeet = defaults.bool(forKey: "useDictionaryWithParakeet")
        apple = AppleSpeechTranscriber(accent: accent)
        container = isTesting
            ? try! ModelContainer(for: DictationRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            : HistoryStore.makeContainer()
    }

    // MARK: - Launch

    func launch() {
        guard !isTesting else { return }
        #if DEBUG
        if commandMode.runDemoIfRequested() { return }
        #endif
        Updater.shared.start()
        monitor.choice = hotkey
        monitor.pasteKeyCode = Int64(Inserter.keyCode(for: "v") ?? 9)
        monitor.onEvent = { [weak self] event in self?.handle(event) }
        recorder.onChunk = { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.feed() } }
        }
        recorder.onLevel = { [weak self] level in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.push(level: level) } }
        }
        refreshPermissions()
        // Poll permissions so the onboarding window and hotkey react as soon as they're granted,
        // and the memory readout while a window shows it. Nothing runs at idle once set up.
        poller = ActivityPoller(
            needsPolling: { [weak self] in
                guard let self else { return false }
                return micStatus != .granted || accessibilityStatus != .granted || !hotkeyActive
            },
            tick: { [weak self] in
                self?.refreshPermissions()
                self?.refreshMemory()
            })
        poller?.start()
        prepareApple()
        prepareHinglishIfNeeded()
        if englishEngine == .parakeet || ParakeetTranscriber.isDownloaded {
            loadParakeet()
        }
        if !Permissions.allGranted || !defaults.bool(forKey: "onboarded") {
            WindowManager.shared.showOnboarding()
        }
    }

    func refreshPermissions() {
        // Only assign on change: every assignment re-renders the views that read it.
        let mic = Permissions.microphone, ax = Permissions.accessibility
        if mic != micStatus { micStatus = mic }
        if ax != accessibilityStatus { accessibilityStatus = ax }
        if accessibilityStatus == .granted, !monitor.isRunning {
            hotkeyActive = monitor.start()
        }
    }

    func refreshMemory() {
        let app = MemoryUsage.current(), service = MemoryUsage.appleSpeechService()
        // Activity Monitor resolution (1 MB): smaller changes would only cause re-renders.
        if app.map({ $0 >> 20 }) != appMemory.map({ $0 >> 20 }) { appMemory = app }
        if service >> 20 != appleServiceMemory >> 20 { appleServiceMemory = service }
    }

    func finishOnboarding() {
        defaults.set(true, forKey: "onboarded")
    }

    // MARK: - Engines

    private func prepareApple() {
        dictionary.onPacksChanged = { [weak self] in self?.refreshVocabulary() }
        refreshVocabulary() // before prepare, so the first pre-warmed session has the words
        appleReady = false
        appleStatus = "Setting up…"
        let apple = self.apple
        Task {
            do {
                try await apple.prepare { [weak self] fraction, status in
                    self?.appleStatus = fraction < 1 ? "\(status) \(Int(fraction * 100))%" : status
                }
                if apple === self.apple { appleReady = true; appleStatus = "Ready" }
            } catch {
                if apple === self.apple { appleStatus = error.localizedDescription }
            }
        }
    }

    private func prepareHinglishIfNeeded() {
        // Needed when the menu says Hinglish or Auto, or when an app is set to dictate in Hinglish.
        let perApp = styles.settings.hinglishEnabled && styles.settings.apps.contains { $0.mode == .hinglish || $0.mode == .auto }
        guard !isTesting, language != .english || perApp, accent != .india, hinglishApple == nil else { return }
        let t = AppleSpeechTranscriber(accent: .india)
        hinglishApple = t
        Task { try? await t.prepare { _, _ in } }
    }

    func loadParakeet() {
        guard parakeetProgress == nil, !parakeet.isReady else { return }
        parakeetProgress = 0
        Task {
            do {
                let before = MemoryUsage.current() ?? 0
                try await parakeet.prepare { [weak self] fraction, status in
                    self?.parakeetProgress = fraction
                    self?.parakeetStatus = status
                }
                if let after = MemoryUsage.current(), after > before {
                    parakeetMemory = after - before
                }
                parakeetReady = true
                parakeetStatus = "Ready"
                englishEngine = .parakeet
            } catch {
                parakeetStatus = "Download failed: \(error.localizedDescription)"
            }
            parakeetProgress = nil
        }
    }

    func deleteParakeet() {
        guard phase == .idle else { return }
        try? ParakeetTranscriber.deleteModel()
        englishEngine = .apple
        parakeetReady = false
        parakeetMemory = nil
        parakeetStatus = "Not downloaded"
    }

    /// The engine for the next dictation.
    private var chosenTranscriber: Transcriber { transcriber(for: language) }

    private func transcriber(for language: DictationLanguage) -> Transcriber {
        switch language {
        case .hinglish:
            if accent == .india { return apple }
            return hinglishApple?.isReady == true ? hinglishApple! : apple
        case .english, .auto:
            if englishEngine == .parakeet, parakeet.isReady { return parakeet }
            return apple
        }
    }

    var engineName: String {
        if englishEngine == .parakeet, parakeetReady, language != .hinglish { return "Parakeet v2" }
        return language == .hinglish ? "Apple Speech (en-IN)" : "Apple Speech (\(accent.rawValue))"
    }

    /// One line for the menu, e.g. "Bolo 140 MB, incl. Parakeet ~85 MB".
    var memoryLine: String? {
        guard let app = appMemory else { return nil }
        var line = "Bolo \(MemoryUsage.format(app))"
        if engineName == "Parakeet v2", let p = parakeetMemory {
            line += ", incl. Parakeet ~\(MemoryUsage.format(p))"
        } else if appleServiceMemory > 0, engineName != "Parakeet v2" {
            line += " · Apple speech service \(MemoryUsage.format(appleServiceMemory))"
        }
        return line
    }

    var statusLine: String {
        if micStatus != .granted || accessibilityStatus != .granted { return "Needs permissions · open Settings" }
        switch phase {
        case .recording: return "Listening…"
        case .transcribing: return "Typing…"
        default: break
        }
        if !appleReady && !(englishEngine == .parakeet && parakeetReady) { return "Apple Speech: \(appleStatus)" }
        return "Ready · \(engineName) · on this Mac"
    }

    // MARK: - Hotkey

    private func handle(_ event: HotkeyMonitor.Event) {
        if event == .pasteLast {
            pasteLastDictation()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let input: HotkeyMachine.Input = switch event {
        case .down: .down(now)
        case .up: .up(now)
        case .space: .space
        case .otherKey: .otherKey
        case .escape: .escape
        case .pasteLast: .otherKey // handled above
        }
        switch machine.handle(input) {
        case .none: break
        case .start: startRecording(handsFree: false)
        case .startHandsFree: startRecording(handsFree: true)
        case .lockHandsFree:
            if starting != nil { startHandsFree = true }
            if case .recording = phase { phase = .recording(handsFree: true) }
        case .stop: stopRecording()
        case .cancel, .discardTap: cancelRecording()
        }
    }

    // MARK: - Recording

    func startRecording(handsFree: Bool) {
        guard starting == nil else { return }
        switch phase {
        case .recording, .transcribing:
            return
        default: break
        }
        switch Permissions.microphone {
        case .granted: break
        case .notAsked:
            machine.reset()
            Task { _ = await Permissions.requestMicrophone(); refreshPermissions() }
            return
        case .denied:
            machine.reset()
            show(message: "Allow the microphone in System Settings")
            WindowManager.shared.showOnboarding()
            return
        }

        let frontmost = NSWorkspace.shared.frontmostApplication
        let mode = styles.settings.language(for: frontmost?.bundleIdentifier, default: language)
        let transcriber = transcriber(for: mode)
        guard transcriber.isReady else {
            machine.reset()
            show(message: "Speech model is still setting up…")
            return
        }
        session += 1
        let id = session
        starting = id
        startHandsFree = handsFree
        monitor.listening = true // so Esc cancels while the microphone opens
        Task {
            // Say so if the microphone is slow, instead of looking dead.
            try? await Task.sleep(for: .milliseconds(600))
            if starting == id { show(message: "Starting the microphone…") }
        }
        Task {
            do {
                try await recorder.start()
            } catch {
                guard starting == id else { return }
                starting = nil
                machine.reset()
                monitor.listening = false
                show(message: error.localizedDescription)
                return
            }
            guard starting == id else { return }
            starting = nil
            recordingDidStart(id, handsFree: startHandsFree, transcriber: transcriber, mode: mode, frontmost: frontmost)
        }
    }

    /// The microphone is running: open the transcriber and show the pill.
    private func recordingDidStart(_ id: Int, handsFree: Bool, transcriber: Transcriber, mode: DictationLanguage,
                                   frontmost: NSRunningApplication?) {
        commandMode.close()
        learner.dictationWillStart()
        fed = 0
        sessionOpen = false
        active = transcriber
        target = frontmost
        recordingLanguage = mode
        if let frontmost {
            let pid = frontmost.processIdentifier, bundleID = frontmost.bundleIdentifier, name = frontmost.localizedName
            contextTask = Task.detached { AppContextReader.read(pid: pid, bundleID: bundleID, appName: name) }
        } else {
            contextTask = nil
        }
        messageTask?.cancel()
        levels = Array(repeating: 0, count: levels.count)
        recordingStarted = .now
        liveSettled = ""
        liveVolatile = ""
        startLivePreview(for: transcriber, session: id)
        phase = .recording(handsFree: handsFree)
        pill.show()
        // Load the cleanup model while the user speaks: a cold model adds ~1.3 s after key up.
        // Uses this recording's language (the app's own mode in Language & style, else the menu's).
        if aiCleanup, cleanupLevel != .none, mode != .hinglish {
            AICleaner.prewarm(CleanupRequest(level: cleanupLevel, variant: styles.settings.variant))
        }
        PerfSignposts.event("Recording started")

        beginTask = Task { [weak self] in
            do {
                try await transcriber.begin()
                guard let self, self.session == id else { return false }
                self.sessionOpen = true
                self.feed()
                return true
            } catch {
                return false
            }
        }
    }

    private func startLivePreview(for transcriber: Transcriber, session id: Int) {
        let handler: @MainActor (String, String) -> Void = { [weak self] settled, volatile in
            guard let self, self.session == id, case .recording = self.phase else { return }
            self.liveSettled = settled
            self.liveVolatile = volatile
        }
        for t in [apple, hinglishApple].compactMap({ $0 }) { t.onPartial = nil }
        guard livePreview else { return }
        if let appleMain = transcriber as? AppleSpeechTranscriber {
            appleMain.onPartial = handler
            return
        }
        guard apple.isReady else { return }
        let preview = apple
        preview.onPartial = handler
        self.preview = preview
        previewFed = 0
        previewOpen = false
        Task { [weak self] in
            guard (try? await preview.begin()) != nil, let self, self.session == id, self.preview === preview else { return }
            self.previewOpen = true
            self.feed()
        }
    }

    private func stopLivePreview() {
        preview?.cancel()
        preview?.onPartial = nil
        preview = nil
        previewOpen = false
    }

    /// Sends newly recorded audio to the transcriber once its session is open.
    /// Until then, audio waits in the recorder.
    private func feed() {
        guard case .recording = phase else { return }
        if previewOpen, let preview {
            let new = recorder.samples(from: previewFed)
            previewFed += new.count
            preview.append(new)
        }
        guard sessionOpen, let active else { return }
        let new = recorder.samples(from: fed)
        guard !new.isEmpty else { return }
        fed += new.count
        active.append(new)
    }

    private func push(level: Float) {
        guard case .recording = phase else { return }
        // Speech sits around 0.02–0.2 RMS; map to 0…1 on a rough log scale.
        let db = 20 * log10(max(level, 1e-4))
        let norm = Float(min(max((db + 55) / 45, 0), 1))
        levels.removeFirst()
        levels.append(norm)
    }

    func stopRecording() {
        if starting != nil {
            // Released before the microphone was running, so nothing was heard.
            cancelRecording()
            show(message: "The microphone wasn't ready yet")
            return
        }
        guard case .recording = phase, let transcriber = active else { return }
        machine.reset()
        recorder.stop()
        monitor.listening = false
        stopLivePreview()
        phase = .transcribing
        let id = session
        let duration = recorder.duration
        let peak = recorder.peak
        let target = self.target
        let language = recordingLanguage
        let contextTask = self.contextTask
        let isCommand = monitor.controlWithTrigger

        Task {
            // Silence or a stray tap: nothing to type.
            if duration < 0.3 || peak < 0.004 {
                transcriber.cancel()
                finish(id, message: "Didn't hear anything")
                return
            }
            guard await beginTask?.value == true, session == id else {
                transcriber.cancel()
                finish(id, message: "Speech model isn't ready")
                return
            }
            feedRemaining(to: transcriber)
            let raw: String
            do {
                raw = try await PerfSignposts.measure("Transcribe") {
                    try await withTimeout(.seconds(15)) { try await transcriber.finish() }
                }
            } catch {
                transcriber.cancel()
                finish(id, message: error.localizedDescription)
                return
            }
            guard session == id else { return }
            guard !raw.isEmpty else {
                finish(id, message: "Didn't catch any words")
                return
            }
            if isCommand {
                let message = await commandMode.run(instruction: raw, target: target)
                finish(id, message: message)
                return
            }

            let bundleID = target?.bundleIdentifier
            let context = await contextTask?.value
                ?? AppContext(bundleID: bundleID, appName: target?.localizedName, url: nil, windowTitle: nil,
                              category: AppCategorizer.category(bundleID: bundleID), source: nil)
            let result = await PerfSignposts.measure("Cleanup") { await process(raw: raw, language: language, context: context) }
            guard session == id, !result.text.isEmpty else {
                finish(id, message: "Didn't catch any words")
                return
            }
            let cleaned = result.text
            lastCleanup = result.cleanup
            let outcome = await PerfSignposts.measure("Insert") { await inserter.insert(cleaned) }
            lastRaw = raw
            lastInserted = cleaned
            save(raw: raw, cleaned: cleaned, target: target, engine: transcriber.displayName, duration: duration,
                 fixedByDictionary: result.fixedByDictionary)
            if result.snippet == nil, outcome == .pasted || outcome == .pastedUnverified {
                learner.observeInsertion(text: cleaned, app: target)
            }
            finish(id, message: outcome.message)
            refreshVocabulary()
        }
    }

    struct ProcessedText {
        var text: String
        /// The snippet that fired, if any. Its text was typed as saved, with no cleanup.
        var snippet: Snippet?
        var cleanup: CleanupOutcome?
        var fixedByDictionary = false
    }

    /// From what the transcriber heard to what gets typed, in this order:
    /// snippet → cleanup (rules, then Apple's model for English) → style rules → dictionary.
    func process(raw: String, language: DictationLanguage, context: AppContext) async -> ProcessedText {
        await Self.process(raw: raw, language: language, context: context, level: cleanupLevel, aiCleanup: aiCleanup,
                           snippets: snippets, styles: styles, dictionary: dictionary)
    }

    /// The same, with every input passed in, for tests.
    static func process(raw: String, language: DictationLanguage, context: AppContext,
                        level: CleanupLevel, aiCleanup: Bool,
                        snippets: SnippetStore, styles: StyleSettingsStore, dictionary: DictionaryStore,
                        now: Date = .now) async -> ProcessedText {
        let resolved = styles.resolve(for: context)

        // 1. Snippets: the saved text is typed exactly as is; only the words around it are cleaned.
        if let match = SnippetMatcher.match(raw, in: snippets.snippets, bundleID: context.bundleID, now: now) {
            let text = match.text(cleaningSurroundingsWith: {
                TextCleaner.clean($0, options: TextCleaner.Options(level: level, variant: resolved.variant))
            })
            snippets.recordUse(id: match.snippet.id)
            return ProcessedText(text: text, snippet: match.snippet)
        }

        // 2. Cleanup. Hinglish never goes to Apple's model (it has no Hindi), and no local model
        //    ships yet, so Hinglish gets the rules only. Code and raw styles skip the AI too.
        let hinglish = language == .hinglish || (language == .auto && LanguageGuess.isHinglish(raw))
        // Apple's en-IN recogniser puts a comma after every Hindi word it doesn't know.
        let heard = hinglish ? HinglishCommas.fix(raw) : raw
        let cleanup = await CleanupPipeline.run(
            raw: heard, language: hinglish ? .hinglish : .english, level: level, variant: resolved.variant,
            style: StylePrompt.instructions(for: resolved),
            vocabulary: dictionary.entries.map(\.phrase),
            local: nil, useAI: aiCleanup && !hinglish && resolved.style.allowsAIRewrite)

        // 3. Style rules: casual or formal, spelling variant.
        let styled = StyleRules.apply(cleanup.final, resolved)

        // 4. The dictionary goes last, so its words win.
        let final = dictionary.apply(to: styled, hinglish: hinglish)
        return ProcessedText(text: final, cleanup: cleanup, fixedByDictionary: final != styled)
    }

    private func feedRemaining(to transcriber: Transcriber) {
        let new = recorder.samples(from: fed)
        fed += new.count
        transcriber.append(new)
    }

    func cancelRecording() {
        if starting != nil {
            starting = nil
            session += 1
            machine.reset()
            recorder.stop()
            monitor.listening = false
            messageTask?.cancel()
            phase = .idle
            pill.hide()
            return
        }
        guard case .recording = phase else {
            if case .message = phase { return }
            return
        }
        session += 1
        machine.reset()
        recorder.stop()
        monitor.listening = false
        stopLivePreview()
        active?.cancel()
        active = nil
        sessionOpen = false
        phase = .idle
        pill.hide()
    }

    private func finish(_ id: Int, message: String?) {
        guard session == id else { return }
        active = nil
        sessionOpen = false
        if let message {
            show(message: message)
        } else {
            phase = .idle
            pill.hide()
        }
    }

    func show(message: String) {
        phase = .message(message)
        pill.show()
        messageTask?.cancel()
        messageTask = Task {
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled, case .message = phase else { return }
            phase = .idle
            pill.hide()
        }
    }

    // MARK: - History

    private func save(raw: String, cleaned: String, target: NSRunningApplication?, engine: String, duration: Double,
                      fixedByDictionary: Bool = false) {
        let record = DictationRecord(rawText: raw, cleanedText: cleaned,
                                     appName: target?.localizedName ?? "Unknown app",
                                     appBundleID: target?.bundleIdentifier,
                                     engine: engine, duration: duration, fixedByDictionary: fixedByDictionary)
        container.mainContext.insert(record)
        try? container.mainContext.save()
    }

    // MARK: - Dictionary hints for the speech engines

    /// Hands the dictionary to the engines that are switched on for it. Cheap when nothing
    /// changed; called at launch, after each dictation, when a word is learned and when a
    /// setting changes. Apple's pre-warmed session is rebuilt only if its words changed.
    func refreshVocabulary() {
        guard !isTesting else { return }
        apple.vocabulary = useDictionaryWithApple ? dictionary.vocabularyHints(for: .apple) : []
        // The Hinglish transcriber never gets hints: the hint-capable module writes Devanagari.
        let hints = useDictionaryWithParakeet ? dictionary.vocabularyHints(for: .parakeet) : []
        parakeet.vocabulary = hints.isEmpty ? nil : parakeetVocabulary
        let vocabulary = parakeetVocabulary
        Task {
            do { try await vocabulary.configure(hints: hints) } catch { vocabulary.unload() }
            if hints.isEmpty { vocabulary.unload() }
        }
    }

    /// Downloads FluidAudio's CTC model (~98 MB) for Parakeet dictionary boosting. Only ever
    /// called from the user's button.
    func downloadParakeetVocabularyModel() {
        guard parakeetVocabularyProgress == nil, !ParakeetVocabulary.isModelDownloaded else { return }
        parakeetVocabularyProgress = 0
        Task {
            do {
                try await ParakeetVocabulary.downloadModel { p in
                    Task { @MainActor in AppModel.shared.parakeetVocabularyProgress = p }
                }
                parakeetVocabularyDownloaded = ParakeetVocabulary.isModelDownloaded
                if parakeetVocabularyDownloaded { useDictionaryWithParakeet = true }
            } catch {
                show(message: "Couldn't download the dictionary model: \(error.localizedDescription)")
            }
            parakeetVocabularyProgress = nil
        }
    }

    /// ⌃⌘V: types the last dictation again, wherever the cursor is now.
    func pasteLastDictation() {
        switch phase {
        case .recording, .transcribing: return
        default: break
        }
        var text = lastInserted
        if text == nil {
            var latest = FetchDescriptor<DictationRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
            latest.fetchLimit = 1
            text = (try? container.mainContext.fetch(latest))?.first?.cleanedText
        }
        guard let text, !text.isEmpty else {
            show(message: "Nothing dictated yet")
            return
        }
        Task {
            let outcome = await inserter.insert(text)
            if let message = outcome.message { show(message: message) }
        }
    }

    func copyToClipboard(_ text: String) {
        inserter.copy(text)
    }
}

/// Runs `operation`, throwing `TranscriberError.timedOut` if it takes longer than `limit`.
@MainActor
func withTimeout<T: Sendable>(_ limit: Duration, _ operation: @escaping @MainActor () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { @MainActor in try await operation() }
        group.addTask {
            try await Task.sleep(for: limit)
            throw TranscriberError.timedOut
        }
        let first = try await group.next()!
        group.cancelAll()
        return first
    }
}

#if DEBUG
// MARK: - UI harness (Debug builds only)

extension AppModel {
    /// Shows the pill with fake live text instead of starting normally, for screenshots:
    /// `BOLO_PILL_DEMO=longword|words100|hinglish|emoji|meter|handsfree|typing|message`.
    /// Words arrive one at a time, like real partial results, then the last frame stays up.
    func runPillDemoIfRequested() -> Bool {
        guard let demo = ProcessInfo.processInfo.environment["BOLO_PILL_DEMO"] else { return false }
        let text: String
        switch demo {
        case "longword":
            text = "Supercalifragilisticexpialidocious-pneumonoultramicroscopicsilicovolcanoconiosis-antidisestablishmentarianism"
        case "words100":
            text = (1...100).map { "word\($0)" }.joined(separator: " ")
        case "hinglish":
            text = "haan bhai kal 4 baje milte hain, matlab office ke paas wala cafe, aur haan Priya ko bhi bol dena ki deck ready rakhe"
        case "emoji":
            text = "ship it 🚀 tonight 🎉🎉 and then 🍕 for everyone 👩🏽‍💻👨🏻‍🚀 thanks team 🙏🏼 मिलते हैं कल"
        case "typing":
            phase = .transcribing; pill.show(); return true
        case "message":
            phase = .message("Copied. Press ⌘V to paste."); pill.show(); return true
        default:
            text = ""
        }
        recordingStarted = .now
        phase = .recording(handsFree: demo == "handsfree")
        pill.show()
        let words = text.split(separator: " ").map(String.init)
        Task { @MainActor in
            for i in 0..<max(words.count, 1) {
                levels = levels.indices.map { _ in Float.random(in: 0.05...0.9) }
                if !words.isEmpty {
                    let all = words[0...i]
                    liveSettled = all.dropLast(2).joined(separator: " ")
                    liveVolatile = all.suffix(2).joined(separator: " ")
                }
                try? await Task.sleep(for: .milliseconds(words.count > 40 ? 40 : 180))
            }
        }
        return true
    }
}
#endif
