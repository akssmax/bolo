#if canImport(llama)
import Foundation
import llama

/// `LocalLLMCleaner` on llama.cpp (ggml-org/llama.cpp, MIT) through its prebuilt
/// `llama.xcframework`, with a Qwen GGUF model. Compiled only when the app links that framework.
///
/// Unlike MLX this needs no Metal compiler at build time: ggml compiles its Metal kernels at run
/// time from source embedded in the framework.
final class LlamaLocalCleaner: LocalLLMCleaner, @unchecked Sendable {
    let model: LocalLLMModel
    private let lock = NSLock()
    private var llamaModel: OpaquePointer?
    private var context: OpaquePointer?
    /// llama contexts are single-threaded: every call goes through this queue.
    private let queue = DispatchQueue(label: "app.bolo.llama", qos: .userInitiated)
    private static let backend: Void = { llama_backend_init() }()

    enum Failure: LocalizedError {
        case notDownloaded, loadFailed, notLoaded, decodeFailed(Int32)
        var errorDescription: String? {
            switch self {
            case .notDownloaded: "The cleanup model isn't downloaded."
            case .loadFailed: "The cleanup model couldn't be loaded."
            case .notLoaded: "The cleanup model isn't loaded."
            case .decodeFailed(let code): "The cleanup model failed (\(code))."
            }
        }
    }

    init(model: LocalLLMModel = .qwen35_0_8B_GGUF) {
        precondition(model.isGGUF, "LlamaLocalCleaner needs a GGUF model")
        self.model = model
    }

    deinit {
        if let context { llama_free(context) }
        if let llamaModel { llama_model_free(llamaModel) }
    }

    var isLoaded: Bool {
        get async { lock.withLock { context != nil } }
    }

    func load() async throws {
        if await isLoaded { return }
        guard let path = LocalModelStore.ggufFile(for: model), FileManager.default.fileExists(atPath: path.path) else {
            throw Failure.notDownloaded
        }
        _ = Self.backend
        try await onQueue {
            var modelParams = llama_model_default_params()
            modelParams.n_gpu_layers = 999 // everything on the GPU
            guard let m = llama_model_load_from_file(path.path, modelParams) else { throw Failure.loadFailed }
            var contextParams = llama_context_default_params()
            contextParams.n_ctx = 4096
            contextParams.n_batch = 2048
            let threads = Int32(max(2, min(8, ProcessInfo.processInfo.activeProcessorCount / 2)))
            contextParams.n_threads = threads
            contextParams.n_threads_batch = threads
            guard let c = llama_init_from_model(m, contextParams) else {
                llama_model_free(m)
                throw Failure.loadFailed
            }
            self.lock.withLock {
                self.llamaModel = m
                self.context = c
            }
        }
    }

    func unload() async {
        try? await onQueue {
            let (m, c) = self.lock.withLock { () -> (OpaquePointer?, OpaquePointer?) in
                defer { self.llamaModel = nil; self.context = nil }
                return (self.llamaModel, self.context)
            }
            if let c { llama_free(c) }
            if let m { llama_model_free(m) }
        }
    }

    func generate(system: String, prompt: String, maxTokens: Int) async throws -> String {
        let cancelled = CancelFlag()
        return try await withTaskCancellationHandler {
            try await onQueue { try self.run(system: system, prompt: prompt, maxTokens: maxTokens, cancelled: cancelled) }
        } onCancel: {
            cancelled.set()
        }
    }

    /// Qwen's ChatML, with an empty thinking block so the model answers straight away.
    static func chatML(system: String, prompt: String) -> String {
        "<|im_start|>system\n\(system)<|im_end|>\n<|im_start|>user\n\(prompt)<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"
    }

    private func run(system: String, prompt: String, maxTokens: Int, cancelled: CancelFlag) throws -> String {
        guard let (m, ctx) = lock.withLock({ () -> (OpaquePointer, OpaquePointer)? in
            guard let m = llamaModel, let c = context else { return nil }
            return (m, c)
        }) else { throw Failure.notLoaded }
        let vocab = llama_model_get_vocab(m)
        llama_memory_clear(llama_get_memory(ctx), true)

        let text = Self.chatML(system: system, prompt: prompt)
        var tokens = [llama_token](repeating: 0, count: text.utf8.count + 8)
        let count = llama_tokenize(vocab, text, Int32(text.utf8.count), &tokens, Int32(tokens.count), true, true)
        guard count > 0 else { throw Failure.decodeFailed(count) }
        tokens.removeSubrange(Int(count)...)

        var rc = tokens.withUnsafeMutableBufferPointer { llama_decode(ctx, llama_batch_get_one($0.baseAddress, Int32($0.count))) }
        guard rc == 0 else { throw Failure.decodeFailed(rc) }

        let sampler = llama_sampler_chain_init(llama_sampler_chain_default_params())
        llama_sampler_chain_add(sampler, llama_sampler_init_greedy())
        defer { llama_sampler_free(sampler) }

        var bytes: [UInt8] = []
        var piece = [CChar](repeating: 0, count: 256)
        for _ in 0..<maxTokens {
            if cancelled.isSet { throw CancellationError() }
            var token = llama_sampler_sample(sampler, ctx, -1)
            if llama_vocab_is_eog(vocab, token) { break }
            let n = llama_token_to_piece(vocab, token, &piece, Int32(piece.count), 0, false)
            if n > 0 { bytes.append(contentsOf: piece[0..<Int(n)].map { UInt8(bitPattern: $0) }) }
            // Small models sometimes start another example; stop there.
            if bytes.count > 12, String(decoding: bytes.suffix(40), as: UTF8.self).contains("\nDictated:") { break }
            rc = withUnsafeMutablePointer(to: &token) { llama_decode(ctx, llama_batch_get_one($0, 1)) }
            guard rc == 0 else { throw Failure.decodeFailed(rc) }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func onQueue<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try work() }) }
        }
    }

    private final class CancelFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        func set() { lock.withLock { value = true } }
        var isSet: Bool { lock.withLock { value } }
    }
}
#endif
