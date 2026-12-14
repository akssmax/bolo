import AVFoundation
import Speech

/// On-device transcription with Apple's SpeechAnalyzer (macOS 26+). No download beyond the
/// system's own language asset. Adapted from Steady's LiveTranscriber.
///
/// Each dictation needs a fresh analyser, so after one finishes the next is set up in the
/// background; pressing the key then only has to start feeding audio.
@MainActor
final class AppleSpeechTranscriber: Transcriber {
    let accent: AppleAccent
    private(set) var isReady = false
    private var locale: Locale?

    /// A started analyser waiting for audio.
    /// Delivers words as they're heard: (settled text, words still being worked out).
    final class PartialSink: @unchecked Sendable {
        private let lock = NSLock()
        private var _handler: (@MainActor (String, String) -> Void)?
        var handler: (@MainActor (String, String) -> Void)? {
            get { lock.withLock { _handler } }
            set { lock.withLock { _handler = newValue } }
        }
        func send(_ settled: String, _ volatile: String) {
            guard let handler else { return }
            Task { @MainActor in handler(settled, volatile) }
        }
    }

    /// Set before `begin()` to get live words for the next session; cleared after it ends.
    var onPartial: (@MainActor (String, String) -> Void)?

    private struct Session {
        let partials: PartialSink
        let analyzer: SpeechAnalyzer
        let continuation: AsyncStream<AnalyzerInput>.Continuation
        let results: Task<String, Error>
        let format: AVAudioFormat
        let converter: AVAudioConverter?
    }

    private var ready: Session?
    private var current: Session?
    private var preparing: Task<Session, Error>?

    private static let inputFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!

    init(accent: AppleAccent) {
        self.accent = accent
    }

    var displayName: String { "Apple Speech (\(accent.rawValue))" }

    func prepare(progress: @escaping @MainActor (Double, String) -> Void) async throws {
        let wanted = Locale(identifier: accent.rawValue)
        guard let supported = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) else {
            throw TranscriberError.unsupportedLocale(accent.rawValue)
        }
        locale = supported
        let probe = makeModule(locale: supported)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [probe]) {
            progress(0, "Downloading Apple speech model…")
            let watcher = Task { @MainActor in
                while !Task.isCancelled {
                    progress(request.progress.fractionCompleted, "Downloading Apple speech model…")
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
            defer { watcher.cancel() }
            try await request.downloadAndInstall()
        }
        isReady = true
        progress(1, "Ready")
        warmUp()
    }

    /// Sets up the next session in the background.
    func warmUp() {
        guard isReady, ready == nil, preparing == nil, let locale else { return }
        preparing = Task { try await Self.makeSession(module: makeModule(locale: locale)) }
    }

    func begin() async throws {
        guard isReady else { throw TranscriberError.notReady }
        cancel()
        if let ready {
            current = ready
            self.ready = nil
            ready.partials.handler = onPartial
        } else {
            warmUp()
            guard let task = preparing else { throw TranscriberError.notReady }
            current = try await task.value
            current?.partials.handler = onPartial
        }
        preparing = nil
    }

    func append(_ samples: [Float]) {
        guard let session = current, !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: Self.inputFormat, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            buffer.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        if let converter = session.converter {
            let ratio = session.format.sampleRate / Self.inputFormat.sampleRate
            guard let out = AVAudioPCMBuffer(pcmFormat: session.format,
                                             frameCapacity: AVAudioFrameCount(Double(samples.count) * ratio) + 64) else { return }
            var consumed = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if consumed {
                    status.pointee = .noDataNow
                    return nil
                }
                consumed = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, out.frameLength > 0 {
                session.continuation.yield(AnalyzerInput(buffer: out))
            }
        } else {
            session.continuation.yield(AnalyzerInput(buffer: buffer))
        }
    }

    func finish() async throws -> String {
        guard let session = current else { throw TranscriberError.notReady }
        current = nil
        session.partials.handler = nil
        session.continuation.finish()
        defer { warmUp() }
        try await session.analyzer.finalizeAndFinishThroughEndOfInput()
        return try await session.results.value
    }

    func cancel() {
        guard let session = current else { return }
        current = nil
        session.partials.handler = nil
        session.continuation.finish()
        session.results.cancel()
        Task { await session.analyzer.cancelAndFinishNow() }
        warmUp()
    }

    // MARK: - Setup

    private func makeModule(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
    }

    private nonisolated static func makeSession(module: SpeechTranscriber) async throws -> Session {
        let analyzer = SpeechAnalyzer(modules: [module])
        let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) ?? inputFormat
        try await analyzer.prepareToAnalyze(in: format)
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        let partials = PartialSink()
        let results = Task<String, Error> {
            var pieces: [String] = []
            for try await result in module.results {
                let text = String(result.text.characters).trimmingCharacters(in: .whitespaces)
                if result.isFinal {
                    if !text.isEmpty { pieces.append(text) }
                    partials.send(pieces.joined(separator: " "), "")
                } else {
                    partials.send(pieces.joined(separator: " "), text)
                }
            }
            return pieces.joined(separator: " ")
                .replacingOccurrences(of: "  ", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        try await analyzer.start(inputSequence: stream)
        let converter = format == inputFormat ? nil : AVAudioConverter(from: inputFormat, to: format)
        return Session(partials: partials, analyzer: analyzer, continuation: continuation, results: results, format: format, converter: converter)
    }
}
