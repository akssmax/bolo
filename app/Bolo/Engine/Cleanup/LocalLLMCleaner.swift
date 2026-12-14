import Foundation

/// A small language model that runs on this Mac, used for cleanup when Apple's model can't help:
/// Hinglish (Apple's model has no Hindi) and Macs without Apple Intelligence.
///
/// The only network use is `download`, which the user starts by hand. Loading and generating
/// read from the local model folder.
protocol LocalLLMCleaner: AnyObject, Sendable {
    var model: LocalLLMModel { get }
    var isLoaded: Bool { get async }
    /// Reads the weights into memory (about 0.6–1.8 GB for the models below). Call ahead of use.
    func load() async throws
    /// Frees the memory. Call after a few idle minutes, or on memory pressure.
    func unload() async
    /// Runs one prompt. Implementations should stop at `maxTokens` and honour task cancellation.
    func generate(system: String, prompt: String, maxTokens: Int) async throws -> String
}

extension LocalLLMCleaner {
    var isDownloaded: Bool { LocalModelStore.isComplete(model) }

    /// Fetches the model from Hugging Face into Application Support. Only call this from a
    /// user action ("Download model"): it's Bolo's only network access.
    func download(progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        try await HuggingFaceDownloader.download(model, progress: progress)
    }

    func deleteDownload() throws {
        try LocalModelStore.delete(model)
    }

    /// Cleans `text` with this model. Returns nil (keep the rules text) when the model isn't
    /// loaded, is too slow, or drifts from what was said.
    func polish(_ text: String, request: CleanupRequest, timeout: Duration? = nil) async -> String? {
        let words = text.split(whereSeparator: \.isWhitespace).count
        guard request.level != .none, words >= 3, words <= 500, await isLoaded else { return nil }
        let limit = timeout ?? CleanupPrompt.timeout(forWords: words, level: request.level)
        let system = CleanupPrompt.instructions(for: request)
        let prompt = CleanupPrompt.userMessage(text)
        let maxTokens = CleanupPrompt.maxTokens(forWords: words)
        let raw: String? = await withTaskGroup(of: String?.self) { group in
            group.addTask { try? await self.generate(system: system, prompt: prompt, maxTokens: maxTokens) }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard let raw else { return nil }
        let cleaned = CleanupPrompt.extractAnswer(raw)
        guard Faithfulness.check(original: text, cleaned: cleaned, level: request.level, vocabulary: request.vocabulary) else { return nil }
        if request.language == .hinglish, !LocalLLMGuards.staysRoman(original: text, cleaned: cleaned, level: request.level) { return nil }
        return cleaned
    }
}

enum LocalLLMGuards {
    /// Hinglish must stay in Roman script and must not be translated into English.
    static func staysRoman(original: String, cleaned: String, level: CleanupLevel = .light) -> Bool {
        // No Devanagari.
        if cleaned.unicodeScalars.contains(where: { (0x0900...0x097F).contains($0.value) }) { return false }
        let hindi = Faithfulness.words(original).filter { LanguageGuess.hindiWords.contains($0) }
        guard hindi.count >= 2 else { return true }
        let out = Faithfulness.words(cleaned)
        if level == .medium {
            // Medium may drop words, but the result must still read as Hinglish, not English.
            let hindiOut = out.filter { LanguageGuess.hindiWords.contains($0) }.count
            return hindiOut >= 2 && Double(hindiOut) / Double(max(out.count, 1)) >= 0.15
        }
        // Light: most Hindi words the speaker used are still there.
        let kept = Set(out)
        let survived = hindi.filter(kept.contains).count
        return Double(survived) / Double(hindi.count) >= 0.6
    }
}

/// A downloadable model.
struct LocalLLMModel: Equatable, Hashable, Sendable, Identifiable {
    /// Hugging Face repository, e.g. "mlx-community/Qwen3.5-0.8B-4bit".
    var repo: String
    var displayName: String
    /// Approximate download size, for the UI.
    var approximateMB: Int
    /// For GGUF (llama.cpp) models: the one file to fetch. Nil for MLX folders.
    var file: String?
    var revision = "main"

    var id: String { file.map { "\(repo)/\($0)" } ?? repo }
    var isGGUF: Bool { file != nil }

    /// Default: small, fast, Apache-2.0. A vision-language checkpoint; MLXLLM loads its text part.
    static let qwen35_0_8B = LocalLLMModel(repo: "mlx-community/Qwen3.5-0.8B-4bit", displayName: "Qwen3.5 0.8B (4-bit)", approximateMB: 625)
    /// Better Hinglish and Medium rewrites; needs ~2.5 GB of memory while loaded.
    static let qwen35_2B = LocalLLMModel(repo: "mlx-community/Qwen3.5-2B-4bit", displayName: "Qwen3.5 2B (4-bit)", approximateMB: 1722)
    /// Text-only fallbacks.
    static let qwen3_0_6B = LocalLLMModel(repo: "mlx-community/Qwen3-0.6B-4bit", displayName: "Qwen3 0.6B (4-bit)", approximateMB: 335)
    static let qwen3_1_7B = LocalLLMModel(repo: "mlx-community/Qwen3-1.7B-4bit", displayName: "Qwen3 1.7B (4-bit)", approximateMB: 968)

    /// GGUF builds for the llama.cpp engine (unsloth, Apache-2.0 weights).
    static let qwen35_0_8B_GGUF = LocalLLMModel(repo: "unsloth/Qwen3.5-0.8B-GGUF", displayName: "Qwen3.5 0.8B (Q4_K_M)",
                                                approximateMB: 533, file: "Qwen3.5-0.8B-Q4_K_M.gguf")
    static let qwen35_2B_GGUF = LocalLLMModel(repo: "unsloth/Qwen3.5-2B-GGUF", displayName: "Qwen3.5 2B (Q4_K_M)",
                                              approximateMB: 1281, file: "Qwen3.5-2B-Q4_K_M.gguf")

    static let mlx: [LocalLLMModel] = [.qwen35_0_8B, .qwen35_2B, .qwen3_0_6B, .qwen3_1_7B]
    static let gguf: [LocalLLMModel] = [.qwen35_0_8B_GGUF, .qwen35_2B_GGUF]
}

/// Where downloaded models live: ~/Library/Application Support/Bolo/Models/<org>--<name>.
enum LocalModelStore {
    /// For tests and tools; the app leaves it nil.
    nonisolated(unsafe) static var customRoot: URL?

    static var root: URL {
        if let customRoot { return customRoot }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appending(path: "Bolo/Models", directoryHint: .isDirectory)
    }

    static func directory(for model: LocalLLMModel) -> URL {
        let name = model.repo.replacingOccurrences(of: "/", with: "--") + (model.file.map { "--" + $0.replacingOccurrences(of: ".gguf", with: "") } ?? "")
        return root.appending(path: name, directoryHint: .isDirectory)
    }

    /// The GGUF file, for llama.cpp models.
    static func ggufFile(for model: LocalLLMModel) -> URL? {
        model.file.map { directory(for: model).appending(path: $0) }
    }

    static let completeMarker = ".bolo-complete"

    static func isComplete(_ model: LocalLLMModel) -> Bool {
        FileManager.default.fileExists(atPath: directory(for: model).appending(path: completeMarker).path)
    }

    static func delete(_ model: LocalLLMModel) throws {
        let dir = directory(for: model)
        if FileManager.default.fileExists(atPath: dir.path) { try FileManager.default.removeItem(at: dir) }
    }
}

/// Downloads a model's files from Hugging Face with plain URLSession. No token, no telemetry.
enum HuggingFaceDownloader {
    struct RemoteFile: Decodable {
        var type: String
        var path: String
        var size: Int?
    }

    enum Failure: LocalizedError {
        case badResponse(String)
        case noWeights
        var errorDescription: String? {
            switch self {
            case .badResponse(let what): "Download failed: \(what)"
            case .noWeights: "That model has no weights to download."
            }
        }
    }

    /// Files a model needs: configs, tokenizer, chat template, weights.
    static func wanted(_ path: String, for model: LocalLLMModel) -> Bool {
        if let file = model.file { return path == file }
        guard !path.contains("/") else { return false }
        let lower = path.lowercased()
        return lower.hasSuffix(".json") || lower.hasSuffix(".safetensors") || lower.hasSuffix(".jinja")
            || lower.hasSuffix(".txt") || lower.hasSuffix(".model") || lower.hasSuffix(".tiktoken")
    }

    static func download(_ model: LocalLLMModel, progress: @escaping @Sendable (Double) -> Void) async throws {
        let api = URL(string: "https://huggingface.co/api/models/\(model.repo)/tree/\(model.revision)")!
        let (data, response) = try await URLSession.shared.data(from: api)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.badResponse("file list") }
        let files = try JSONDecoder().decode([RemoteFile].self, from: data).filter { $0.type == "file" && wanted($0.path, for: model) }
        guard files.contains(where: { $0.path.hasSuffix(".safetensors") || $0.path.hasSuffix(".gguf") }) else { throw Failure.noWeights }

        let fm = FileManager.default
        let target = LocalModelStore.directory(for: model)
        let staging = target.deletingLastPathComponent().appending(path: target.lastPathComponent + ".partial", directoryHint: .isDirectory)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)

        let total = Double(max(files.reduce(0) { $0 + ($1.size ?? 0) }, 1))
        var done = 0.0
        for file in files {
            try Task.checkCancellation()
            let destination = staging.appending(path: file.path)
            if let size = file.size, let existing = try? fm.attributesOfItem(atPath: destination.path)[.size] as? Int, existing == size {
                done += Double(size); progress(done / total); continue // resume
            }
            let url = URL(string: "https://huggingface.co/\(model.repo)/resolve/\(model.revision)/\(file.path)")!
            let base = done
            let temp = try await fetch(url) { fraction in progress((base + fraction * Double(file.size ?? 0)) / total) }
            if fm.fileExists(atPath: destination.path) { try fm.removeItem(at: destination) }
            try fm.moveItem(at: temp, to: destination)
            done += Double(file.size ?? 0)
            progress(done / total)
        }
        try Data(files.map(\.path).joined(separator: "\n").utf8).write(to: staging.appending(path: LocalModelStore.completeMarker))
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
        try fm.moveItem(at: staging, to: target)
        progress(1)
    }

    private static func fetch(_ url: URL, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        final class Box: @unchecked Sendable {
            var task: URLSessionDownloadTask?
            var observation: NSKeyValueObservation?
        }
        let box = Box()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
                let task = URLSession.shared.downloadTask(with: url) { location, response, error in
                    box.observation = nil
                    if let error { continuation.resume(throwing: error); return }
                    guard let location, (response as? HTTPURLResponse)?.statusCode == 200 else {
                        continuation.resume(throwing: Failure.badResponse(url.lastPathComponent)); return
                    }
                    // The system deletes `location` when this returns; move it somewhere we own.
                    let keep = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                    do {
                        try FileManager.default.moveItem(at: location, to: keep)
                        continuation.resume(returning: keep)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
                box.observation = task.progress.observe(\.fractionCompleted) { p, _ in progress(p.fractionCompleted) }
                box.task = task
                task.resume()
            }
        } onCancel: {
            box.task?.cancel()
        }
    }
}
