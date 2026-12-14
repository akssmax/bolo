#if canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(Tokenizers)
import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import Tokenizers

/// `LocalLLMCleaner` on Apple's MLX (ml-explore/mlx-swift-lm, MIT) with a Qwen 4-bit model.
/// Compiled only when the app links the MLXLLM, MLXLMCommon, MLX and Tokenizers products.
/// Building MLX needs Xcode's Metal Toolchain component (`xcodebuild -downloadComponent MetalToolchain`).
///
/// Loads from the local model folder only (`LLMModelFactory.loadContainer(from: URL, …)`),
/// so nothing touches the network after the user's download.
final class MLXLocalCleaner: LocalLLMCleaner, @unchecked Sendable {
    let model: LocalLLMModel
    private let lock = NSLock()
    private var container: ModelContainer?

    init(model: LocalLLMModel = .qwen35_0_8B) {
        self.model = model
    }

    var isLoaded: Bool {
        get async { lock.withLock { container != nil } }
    }

    func load() async throws {
        if await isLoaded { return }
        guard isDownloaded else { throw CocoaError(.fileNoSuchFile) }
        // Keep MLX's buffer cache small: Bolo is a menu-bar app.
        Memory.cacheLimit = 64 * 1024 * 1024
        let loaded = try await LLMModelFactory.shared.loadContainer(
            from: LocalModelStore.directory(for: model), using: TransformersTokenizerLoader())
        lock.withLock { container = loaded }
    }

    func unload() async {
        lock.withLock { container = nil }
        Memory.clearCache()
    }

    func generate(system: String, prompt: String, maxTokens: Int) async throws -> String {
        guard let container = lock.withLock({ container }) else { throw CancellationError() }
        var parameters = GenerateParameters()
        parameters.maxTokens = maxTokens
        parameters.temperature = 0
        let session = ChatSession(container, instructions: system, generateParameters: parameters,
                                  additionalContext: ["enable_thinking": false])
        var output = ""
        for try await chunk in session.streamResponse(to: prompt) {
            try Task.checkCancellation()
            output += chunk
            // Small models sometimes start a new example; stop there.
            if output.contains("\nDictated:") { break }
        }
        return output
    }
}

/// Bridges swift-transformers' tokenizer to MLXLMCommon's protocol (what the
/// `#huggingFaceTokenizerLoader()` macro generates, written out to avoid the macro dependency).
struct TransformersTokenizerLoader: MLXLMCommon.TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        TokenizerBridge(try await AutoTokenizer.from(modelFolder: directory))
    }

    struct TokenizerBridge: MLXLMCommon.Tokenizer {
        let upstream: any Tokenizers.Tokenizer
        init(_ upstream: any Tokenizers.Tokenizer) { self.upstream = upstream }

        func encode(text: String, addSpecialTokens: Bool) -> [Int] { upstream.encode(text: text, addSpecialTokens: addSpecialTokens) }
        func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String { upstream.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens) }
        func convertTokenToId(_ token: String) -> Int? { upstream.convertTokenToId(token) }
        func convertIdToToken(_ id: Int) -> String? { upstream.convertIdToToken(id) }
        var bosToken: String? { upstream.bosToken }
        var eosToken: String? { upstream.eosToken }
        var unknownToken: String? { upstream.unknownToken }

        func applyChatTemplate(messages: [[String: any Sendable]], tools: [[String: any Sendable]]?,
                               additionalContext: [String: any Sendable]?) throws -> [Int] {
            do {
                return try upstream.applyChatTemplate(messages: messages, tools: tools, additionalContext: additionalContext)
            } catch Tokenizers.TokenizerError.missingChatTemplate {
                throw MLXLMCommon.TokenizerError.missingChatTemplate
            }
        }
    }
}
#endif
