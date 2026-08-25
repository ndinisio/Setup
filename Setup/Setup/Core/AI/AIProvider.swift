//
//  AIProvider.swift
//  setup
//
//  The boundary between setup and any language model.
//
//  Nothing above this line knows that Claude exists. Views call `AIService`,
//  `AIService` calls `AIProvider`, and providers are the only files that know
//  about an HTTP endpoint, a header name or a response envelope. Adding a
//  provider is a new file; it is not a change anywhere else.
//

import Foundation

// MARK: - Identity

enum AIProviderID: String, CaseIterable, Sendable, Codable {
    case claude
    case groq

    var displayName: String {
        switch self {
        case .claude: "Claude"
        case .groq: "Groq"
        }
    }

    /// Where a person goes to get a key. Shown in settings, never used in a request.
    var consoleURL: URL? {
        switch self {
        case .claude: URL(string: "https://console.anthropic.com/settings/keys")
        case .groq: URL(string: "https://console.groq.com/keys")
        }
    }
}

/// Reported internally and in the developer screen. Users see plain language instead.
enum AIProviderStatus: Equatable, Sendable {
    case notConfigured
    case available
    case unavailable
    case rateLimited
    case authenticationFailed

    var displayName: String {
        switch self {
        case .notConfigured: String(localized: "Not configured")
        case .available: String(localized: "Available")
        case .unavailable: String(localized: "Unavailable")
        case .rateLimited: String(localized: "Rate limited")
        case .authenticationFailed: String(localized: "Key rejected")
        }
    }
}

// MARK: - Request

/// How much the caller wants the model to work. Maps onto each provider's own
/// controls; a caller asking a one-line question shouldn't pay for deep reasoning.
enum AIEffort: String, Sendable {
    case low
    case medium
    case high
}

/// What shape the answer has to come back in.
enum AIResponseFormat: Sendable, Equatable {
    case text
    /// A JSON Schema, as a raw JSON string. Providers that support schema-constrained
    /// decoding pass it through; the rest fall back to instruction plus validation.
    case json(schema: String)
}

struct AIRequest: Sendable {
    /// Who the model is being asked to be. Stable across a feature so it caches well.
    var systemPrompt: String
    /// The structured, minimised description of the relevant part of the setup.
    var context: String
    /// What the user actually asked.
    var userPrompt: String
    var responseFormat: AIResponseFormat
    var effort: AIEffort
    var maxOutputTokens: Int
    var timeout: TimeInterval

    init(
        systemPrompt: String,
        context: String,
        userPrompt: String,
        responseFormat: AIResponseFormat = .text,
        effort: AIEffort = .medium,
        maxOutputTokens: Int = 2_000,
        timeout: TimeInterval = 45
    ) {
        self.systemPrompt = systemPrompt
        self.context = context
        self.userPrompt = userPrompt
        self.responseFormat = responseFormat
        self.effort = effort
        self.maxOutputTokens = maxOutputTokens
        self.timeout = timeout
    }

    /// The user-visible half of the prompt, assembled once so every provider sends
    /// the same thing and the developer screen can show exactly what was sent.
    var composedUserMessage: String {
        context.isEmpty ? userPrompt : "\(context)\n\n---\n\n\(userPrompt)"
    }
}

// MARK: - Response

struct AIUsage: Sendable, Equatable {
    var inputTokens: Int
    var outputTokens: Int
}

struct AIResponse: Sendable {
    var text: String
    var provider: AIProviderID
    var usage: AIUsage?
}

// MARK: - Errors

/// Failure modes worth telling apart. The distinction matters: retrying an
/// invalid key wastes the user's time, and falling back to a second provider
/// because the model declined to answer just asks a different model to decline.
enum AIError: Error, Equatable, Sendable {
    case notConfigured(AIProviderID)
    case authenticationFailed(AIProviderID)
    case rateLimited(AIProviderID, retryAfter: TimeInterval?)
    case network(AIProviderID)
    case offline
    case timedOut(AIProviderID)
    case serverError(AIProviderID, status: Int)
    case invalidRequest(AIProviderID, message: String)
    case contextTooLarge(AIProviderID)
    case malformedResponse(AIProviderID)
    case refused(AIProviderID, reason: String?)
    case cancelled
    case allProvidersFailed

    /// Worth trying again with the same provider after a short pause.
    var isTransient: Bool {
        switch self {
        case .rateLimited, .network, .timedOut, .serverError: true
        default: false
        }
    }

    /// Worth trying the *other* provider.
    ///
    /// A refusal isn't — a second model asked the same question will most likely
    /// refuse too, and pretending otherwise just doubles the wait. Neither is a
    /// context that's already too large, since the fallback's window is smaller.
    var allowsFallback: Bool {
        switch self {
        case .refused, .cancelled, .contextTooLarge, .invalidRequest, .allProvidersFailed, .offline:
            false
        default:
            true
        }
    }

    /// What the user is told. Never a status code, never a provider name.
    var userMessage: String {
        switch self {
        case .offline:
            String(localized: "You're offline. Your setup is all here — the AI features need a connection.")
        case .notConfigured:
            String(localized: "No AI provider is set up yet. You can add a key in Settings.")
        case .authenticationFailed:
            String(localized: "That API key was rejected. You can check it in Settings.")
        case .rateLimited:
            String(localized: "The AI service is busy. Try again in a moment.")
        case .refused(_, let reason):
            reason ?? String(localized: "The assistant couldn't answer that one.")
        case .contextTooLarge:
            String(localized: "There's too much to consider at once. Try asking about a smaller part of your setup.")
        case .cancelled:
            String(localized: "Cancelled.")
        default:
            String(localized: "We couldn't reach the AI service. Your setup is still here — try again when you're connected.")
        }
    }

    /// A concrete next step, when one exists. Errors without recovery are dead ends.
    var recoverySuggestion: String? {
        switch self {
        case .notConfigured, .authenticationFailed:
            String(localized: "Open Settings")
        case .rateLimited, .network, .timedOut, .serverError, .offline:
            String(localized: "Try Again")
        default:
            nil
        }
    }

    var mapsToStatus: AIProviderStatus {
        switch self {
        case .notConfigured: .notConfigured
        case .authenticationFailed: .authenticationFailed
        case .rateLimited: .rateLimited
        default: .unavailable
        }
    }
}

// MARK: - Provider

protocol AIProvider: Sendable {
    var id: AIProviderID { get }
    /// The model this provider will use. Surfaced only in the developer screen.
    var modelIdentifier: String { get }
    /// Whether a usable credential is present. Checked before a request is built,
    /// so an unconfigured provider costs nothing.
    var isConfigured: Bool { get }

    func generate(_ request: AIRequest) async throws -> AIResponse
}
