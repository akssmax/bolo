import Foundation

/// Turns 16 kHz mono Float32 audio into text. One session per dictation:
/// `begin()` → `append(_:)` as audio arrives → `finish()`.
@MainActor
protocol Transcriber: AnyObject {
    /// Shown in the menu, e.g. "Apple Speech (en-IN)".
    var displayName: String { get }
    /// Model is on disk and loaded.
    var isReady: Bool { get }
    /// Downloads and loads the model if needed. `progress` gets 0…1 and a short status.
    func prepare(progress: @escaping @MainActor (Double, String) -> Void) async throws
    func begin() async throws
    func append(_ samples: [Float])
    func finish() async throws -> String
    func cancel()
}

enum TranscriberError: LocalizedError {
    case notReady
    case unsupportedLocale(String)
    case timedOut

    var errorDescription: String? {
        switch self {
        case .notReady: "The speech model isn't loaded yet."
        case .unsupportedLocale(let id): "Apple Speech doesn't support \(id) on this Mac."
        case .timedOut: "Speech recognition took too long."
        }
    }
}

/// Which speech engine handles a dictation.
enum SpeechEngine: String, CaseIterable, Identifiable, Codable {
    case apple
    case parakeet

    var id: String { rawValue }

    var label: String {
        switch self {
        case .apple: "Apple Speech"
        case .parakeet: "Parakeet v2"
        }
    }
}

/// The language picker in the menu.
enum DictationLanguage: String, CaseIterable, Identifiable, Codable {
    case english
    case hinglish
    case auto

    var id: String { rawValue }

    var label: String {
        switch self {
        case .english: "English"
        case .hinglish: "Hinglish"
        case .auto: "Auto"
        }
    }
}

/// Accent for Apple Speech.
enum AppleAccent: String, CaseIterable, Identifiable, Codable {
    case us = "en-US"
    case uk = "en-GB"
    case india = "en-IN"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .us: "English (US)"
        case .uk: "English (UK)"
        case .india: "English (India)"
        }
    }

    /// From the Mac's region: India → en-IN, UK → en-GB, otherwise en-US.
    static var systemDefault: AppleAccent {
        switch Locale.current.region?.identifier {
        case "IN": .india
        case "GB", "IE": .uk
        default: .us
        }
    }
}
