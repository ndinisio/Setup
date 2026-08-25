//
//  AIService.swift
//  setup
//
//  The one thing the interface talks to.
//
//  Views ask for an insight, an answer or some advice. They don't know which
//  provider served it, they never see a status code, and they never parse a
//  response. Everything below — context minimisation, provider selection, retry,
//  fallback, validation — happens here.
//
//  The fallback rule is deliberate and narrow. A transient failure gets one short
//  retry on the same provider, because most transient failures clear in a second.
//  A rejected key, a network failure or a server error moves to the fallback,
//  because a different service may well work. A refusal, a request that was too
//  large, or a malformed request does not, because asking a second model the same
//  impossible question only makes the person wait twice.
//

import Foundation
import Observation

// MARK: - Transcript

/// A record of the last exchange, for the developer screen only. It holds sizes
/// and outcomes, never keys.
struct AITranscript: Identifiable, Sendable {
    var id = UUID()
    var date: Date
    var providerUsed: AIProviderID?
    var model: String?
    var contextItemCount: Int
    var contextOmittedCount: Int
    var promptCharacterCount: Int
    var durationSeconds: TimeInterval
    var attempts: [String]
    var usage: AIUsage?
    var failure: String?
}

// MARK: - Service

@MainActor
@Observable
final class AIService {

    // MARK: State

    private(set) var status: [AIProviderID: AIProviderStatus] = [:]
    private(set) var lastTranscript: AITranscript?

    /// Whether any AI feature can run at all. The interface uses this to decide
    /// whether to *offer* AI, rather than offering it and then failing.
    var isConfigured: Bool {
        providers.contains { $0.isConfigured }
    }

    // MARK: Dependencies

    private let credentials: AICredentialStoring
    private let contextBuilder: AIContextBuilder
    private var providers: [any AIProvider]

    /// One short retry per provider. Two providers. Four requests, worst case.
    private let maxAttemptsPerProvider = 2

    init(
        credentials: AICredentialStoring,
        providers: [any AIProvider]? = nil,
        contextBuilder: AIContextBuilder = AIContextBuilder()
    ) {
        self.credentials = credentials
        self.contextBuilder = contextBuilder
        self.providers = providers ?? [
            ClaudeProvider(credentials: credentials),
            GroqProvider(credentials: credentials)
        ]
        refreshStatus()
    }

    /// Called after a key changes so settings and the interface agree immediately.
    func refreshStatus() {
        for provider in providers {
            let current = status[provider.id]
            if !provider.isConfigured {
                status[provider.id] = .notConfigured
            } else if current == nil || current == .notConfigured {
                status[provider.id] = .available
            }
        }
    }

    /// Replaces the provider list. Used when the model choice changes in settings.
    func updateProviders(_ providers: [any AIProvider]) {
        self.providers = providers
        refreshStatus()
    }

    // MARK: - Features

    func insight(
        for gear: GearSnapshot,
        inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment] = [:]
    ) async throws -> DeviceInsight {
        try await run(
            focus: .item(gear.id),
            userPrompt: AIPrompts.deviceInsightPrompt(for: gear.name),
            schema: AIPrompts.deviceInsightSchema,
            effort: .low,
            maxOutputTokens: 700,
            inventory: inventory,
            assessments: assessments
        ) { raw, validator in
            try validator.validateDeviceInsight(raw)
        }
    }

    func purchaseAdvice(
        for query: String,
        inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment] = [:]
    ) async throws -> PurchaseAdvice {
        try await run(
            focus: .purchase(query: query),
            userPrompt: AIPrompts.purchaseAdvicePrompt(for: query),
            schema: AIPrompts.purchaseAdviceSchema,
            // The advisor is the feature most worth thinking hard about, and the
            // one where a person is most willing to wait a moment.
            effort: .high,
            maxOutputTokens: 2_000,
            inventory: inventory,
            assessments: assessments
        ) { raw, validator in
            try validator.validatePurchaseAdvice(raw, fallbackSubject: query)
        }
    }

    func answer(
        question: String,
        inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment] = [:]
    ) async throws -> SetupAnswer {
        try await run(
            focus: .question(question),
            userPrompt: AIPrompts.questionPrompt(for: question),
            schema: AIPrompts.answerSchema,
            effort: .medium,
            maxOutputTokens: 1_400,
            inventory: inventory,
            assessments: assessments
        ) { raw, validator in
            try validator.validateAnswer(raw)
        }
    }

    /// Suggests what a product is, so the add form starts filled in.
    ///
    /// Sends no inventory at all: identifying "iPhone 17 Pro" needs nothing about
    /// what the person already owns, and sending it anyway would be a privacy cost
    /// with no benefit.
    func identify(product query: String) async throws -> ProductIdentification {
        try await run(
            focus: .question(query),
            userPrompt: AIPrompts.identificationPrompt(for: query),
            schema: AIPrompts.identificationSchema,
            effort: .low,
            maxOutputTokens: 700,
            inventory: [],
            assessments: [:]
        ) { raw, validator in
            try validator.validateIdentification(raw, fallbackName: query)
        }
    }

    // MARK: - Chain

    private func run<T>(
        focus: AIContextFocus,
        userPrompt: String,
        schema: String,
        effort: AIEffort,
        maxOutputTokens: Int,
        inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment],
        validate: (String, AIResponseValidator) throws -> T
    ) async throws -> T {

        let started = Date()
        var attemptLog: [String] = []

        let configured = providers.filter { $0.isConfigured }
        guard !configured.isEmpty else {
            record(transcript: AITranscript(
                date: started, providerUsed: nil, model: nil,
                contextItemCount: 0, contextOmittedCount: 0, promptCharacterCount: 0,
                durationSeconds: 0, attempts: ["no provider configured"], usage: nil,
                failure: "not configured"
            ))
            throw AIError.notConfigured(.claude)
        }

        // Built once and reused across providers: the same question should reach
        // the fallback in exactly the same form the primary saw.
        let context = contextBuilder.build(
            focus: focus,
            inventory: inventory,
            assessments: assessments
        )
        let validator = AIResponseValidator(allowedGearIDs: context.includedIDs)
        let request = AIRequest(
            systemPrompt: AIPrompts.systemPrompt,
            context: context.text,
            userPrompt: userPrompt,
            responseFormat: .json(schema: schema),
            effort: effort,
            maxOutputTokens: maxOutputTokens
        )

        var mostInformativeError: AIError?

        for provider in configured {
            var attempt = 0

            while attempt < maxAttemptsPerProvider {
                attempt += 1
                do {
                    try Task.checkCancellation()
                    let response = try await provider.generate(request)
                    let value = try validate(response.text, validator)

                    status[provider.id] = .available
                    attemptLog.append("\(provider.id.rawValue) attempt \(attempt): ok")
                    record(transcript: AITranscript(
                        date: started,
                        providerUsed: response.provider,
                        model: provider.modelIdentifier,
                        contextItemCount: context.includedCount,
                        contextOmittedCount: context.omittedCount,
                        promptCharacterCount: request.composedUserMessage.count,
                        durationSeconds: Date().timeIntervalSince(started),
                        attempts: attemptLog,
                        usage: response.usage,
                        failure: nil
                    ))
                    return value

                } catch is CancellationError {
                    throw AIError.cancelled

                } catch let error as AIError {
                    if error == .cancelled { throw error }

                    status[provider.id] = error.mapsToStatus
                    attemptLog.append("\(provider.id.rawValue) attempt \(attempt): \(error)")
                    mostInformativeError = preferred(mostInformativeError, error)

                    if error.isTransient, attempt < maxAttemptsPerProvider {
                        try await backOff(after: error, attempt: attempt)
                        continue
                    }
                    if !error.allowsFallback {
                        record(failure: error, started: started, context: context, log: attemptLog, request: request)
                        throw error
                    }
                    break

                } catch {
                    // The response arrived but wasn't usable. Worth one more go at
                    // the same provider — models are not deterministic — and then
                    // the fallback gets a turn.
                    let mapped = AIError.malformedResponse(provider.id)
                    status[provider.id] = .unavailable
                    attemptLog.append("\(provider.id.rawValue) attempt \(attempt): invalid response (\(error))")
                    mostInformativeError = preferred(mostInformativeError, mapped)

                    if attempt < maxAttemptsPerProvider {
                        try await backOff(after: mapped, attempt: attempt)
                        continue
                    }
                    break
                }
            }
        }

        let finalError = mostInformativeError ?? .allProvidersFailed
        record(failure: finalError, started: started, context: context, log: attemptLog, request: request)
        throw finalError
    }

    // MARK: Retry

    private func backOff(after error: AIError, attempt: Int) async throws {
        var seconds = pow(2.0, Double(attempt - 1)) * 0.9   // 0.9s, then 1.8s
        if case .rateLimited(_, let retryAfter) = error, let retryAfter {
            // Honour the service's own guidance, but never make someone wait a
            // long time inside a screen they're looking at.
            seconds = min(max(retryAfter, seconds), 5)
        }
        seconds += Double.random(in: 0...0.25)              // jitter
        try await Task.sleep(for: .seconds(seconds))
    }

    /// Keeps the error that tells the user the most. "Your key was rejected" is
    /// worth more than "something went wrong", whichever happened last.
    private func preferred(_ existing: AIError?, _ candidate: AIError) -> AIError {
        guard let existing else { return candidate }
        func rank(_ error: AIError) -> Int {
            switch error {
            case .authenticationFailed, .notConfigured: 4
            case .refused, .contextTooLarge: 3
            case .offline: 2
            case .rateLimited: 1
            default: 0
            }
        }
        return rank(candidate) > rank(existing) ? candidate : existing
    }

    // MARK: Transcript

    private func record(transcript: AITranscript) {
        lastTranscript = transcript
    }

    private func record(
        failure: AIError,
        started: Date,
        context: AIContext,
        log: [String],
        request: AIRequest
    ) {
        lastTranscript = AITranscript(
            date: started,
            providerUsed: nil,
            model: nil,
            contextItemCount: context.includedCount,
            contextOmittedCount: context.omittedCount,
            promptCharacterCount: request.composedUserMessage.count,
            durationSeconds: Date().timeIntervalSince(started),
            attempts: log,
            usage: nil,
            failure: String(describing: failure)
        )
    }
}
