import Foundation

/// How typed text should read.
enum Style: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Full sentences, capitals, final full stop.
    case formal
    /// Contractions kept; no final full stop in messaging apps.
    case casual
    /// Like casual, and starts in lower case in personal chats.
    case veryCasual
    /// An exclamation mark where a sentence really is an exclamation.
    case excited
    /// Terminals and editors: no auto-capitals, no final full stop, identifiers untouched.
    case code
    /// AI apps: the words as said, with punctuation only. No AI rewrite.
    case raw

    var id: String { rawValue }

    var label: String {
        switch self {
        case .formal: "Formal"
        case .casual: "Casual"
        case .veryCasual: "Very casual"
        case .excited: "Excited"
        case .code: "Code"
        case .raw: "Raw"
        }
    }

    /// A short example, for pickers.
    var example: String {
        switch self {
        case .formal: "Hi Priya, see you at 4. Thanks."
        case .casual: "Hey Priya, see you at 4"
        case .veryCasual: "hey priya, see you at 4"
        case .excited: "Hey Priya, see you at 4! Can't wait!"
        case .code: "rename userId to accountId in auth.swift"
        case .raw: "Hey Priya, see you at 4."
        }
    }

    /// Whether the on-device AI pass should run. Code and raw text go in as said.
    var allowsAIRewrite: Bool { self != .code && self != .raw }

    /// Whether English spelling variants (US/UK/Indian) apply.
    var appliesSpelling: Bool { self != .code && self != .raw }
}

// `EnglishVariant` (us / uk / india) is defined with the cleanup engine in Engine/Cleanup/CleanupTypes.swift,
// which also uses it for number grouping. These additions are for the style rules and Settings.
extension EnglishVariant {
    var label: String {
        switch self {
        case .us: "US"
        case .uk: "UK"
        case .india: "Indian"
        }
    }

    var example: String {
        switch self {
        case .us: "We'll organize the color review. Budget: $2,000."
        case .uk: "We'll organise the colour review. Budget: £2,000."
        case .india: "We'll organise the colour review. Budget: ₹2 lakh."
        }
    }

    /// UK and Indian English use British spelling.
    var usesBritishSpelling: Bool { self != .us }

    /// From the Mac's region: India → Indian, US → US, elsewhere UK spelling.
    static var systemDefault: EnglishVariant {
        switch Locale.current.region?.identifier {
        case "IN": .india
        case "US", "PH", "PR", nil: .us
        default: .uk
        }
    }
}
