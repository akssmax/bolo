import FluidAudio
import Foundation

/// NVIDIA Parakeet TDT 0.6B v2 (English) on the Neural Engine, through FluidAudio.
/// The model (~480 MB) downloads from Hugging Face on first use, then works offline.
/// Batch mode: audio is collected while you speak and transcribed in one go when you stop
/// (~100x faster than real time, so a 10 s dictation takes ~0.1 s).
@MainActor
final class ParakeetTranscriber: Transcriber {
    let displayName = "Parakeet v2"
    private(set) var isReady = false
    private var manager: AsrManager?
    private var samples: [Float] = []
    /// Dictionary boosting (opt-in, needs the 98 MB CTC model). Set by the app when the user
    /// turns on "Use my dictionary with Parakeet"; nil means plain Parakeet.
    var vocabulary: ParakeetVocabulary?

    static var modelDirectory: URL { AsrModels.defaultCacheDirectory(for: .v2) }

    /// Whether the model files are already on disk (no download needed).
    static var isDownloaded: Bool {
        AsrModels.modelsExist(at: modelDirectory, version: .v2)
    }

    /// Bytes used by the downloaded model, for Settings.
    static var diskSize: Int64 {
        let dir = modelDirectory
        guard let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in e {
            total += Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
        }
        return total
    }

    static func deleteModel() throws {
        if FileManager.default.fileExists(atPath: modelDirectory.path) {
            try FileManager.default.removeItem(at: modelDirectory)
        }
    }

    func prepare(progress: @escaping @MainActor (Double, String) -> Void) async throws {
        if isReady { return }
        progress(0, Self.isDownloaded ? "Loading Parakeet…" : "Downloading Parakeet v2…")
        let models = try await AsrModels.downloadAndLoad(version: .v2) { p in
            let status: String
            switch p.phase {
            case .listing: status = "Checking files…"
            case .downloading(let done, let total): status = "Downloading model (\(done)/\(total) files)…"
            case .compiling: status = "Preparing for your Mac…"
            }
            Task { @MainActor in progress(p.fractionCompleted, status) }
        }
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        self.manager = manager
        isReady = true
        progress(1, "Ready")
    }

    func begin() async throws {
        guard isReady else { throw TranscriberError.notReady }
        samples.removeAll(keepingCapacity: true)
    }

    func append(_ samples: [Float]) {
        self.samples.append(contentsOf: samples)
    }

    func finish() async throws -> String {
        guard let manager else { throw TranscriberError.notReady }
        var audio = samples
        samples = []
        // Parakeet wants at least ~1 s; pad short clips with silence. A little trailing
        // silence also helps the last word.
        let minimum = 16_000 + 4_800
        if audio.count < minimum { audio.append(contentsOf: [Float](repeating: 0, count: minimum - audio.count)) }
        else { audio.append(contentsOf: [Float](repeating: 0, count: 4_800)) }
        var state = TdtDecoderState.make(decoderLayers: await manager.decoderLayerCount)
        let result = try await manager.transcribe(audio, decoderState: &state)
        var text = result.text
        if let vocabulary, vocabulary.isConfigured {
            text = await vocabulary.rescore(result, audio: audio)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func cancel() {
        samples = []
    }
}
