//
//  ClaudeProvider.swift
//  setup
//
//  setup's primary model. The only file in the app that knows the Messages API
//  exists — everything else talks to `AIProvider`.
//

import Foundation

struct ClaudeProvider: AIProvider {

    let id: AIProviderID = .claude
    let modelIdentifier: String

    private let credentials: AICredentialStoring
    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private let apiVersion = "2023-06-01"

    init(
        credentials: AICredentialStoring,
        model: String = ClaudeProvider.defaultModel
    ) {
        self.credentials = credentials
        self.modelIdentifier = model
    }

    static let defaultModel = "claude-opus-5"

    /// Offered in the developer screen for people who want to trade depth for speed.
    static let selectableModels = ["claude-opus-5", "claude-sonnet-5", "claude-haiku-4-5"]

    var isConfigured: Bool { credentials.hasKey(for: .claude) }

    // MARK: Request

    func generate(_ request: AIRequest) async throws -> AIResponse {
        guard let apiKey = credentials.key(for: .claude) else {
            throw AIError.notConfigured(.claude)
        }

        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = request.timeout
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        urlRequest.httpBody = try body(for: request)

        let session = AIHTTP.makeSession(timeout: request.timeout)
        defer { session.finishTasksAndInvalidate() }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw AIHTTP.mapTransportError(error, provider: .claude)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIError.malformedResponse(.claude)
        }
        if let error = AIHTTP.mapStatus(
            http.statusCode,
            provider: .claude,
            message: AIHTTP.errorMessage(from: data),
            retryAfter: AIHTTP.retryAfter(from: http)
        ) {
            throw error
        }

        return try decode(data)
    }

    private func body(for request: AIRequest) throws -> Data {
        var outputConfig: [String: Any] = ["effort": request.effort.rawValue]

        // Schema-constrained decoding where the caller asked for structure, so the
        // app isn't parsing prose it hoped would be JSON.
        if case .json(let schema) = request.responseFormat,
           let schemaObject = AIHTTP.schemaObject(from: schema) {
            outputConfig["format"] = ["type": "json_schema", "schema": schemaObject]
        }

        let payload: [String: Any] = [
            "model": modelIdentifier,
            "max_tokens": request.maxOutputTokens,
            "system": request.systemPrompt,
            "output_config": outputConfig,
            "messages": [
                ["role": "user", "content": request.composedUserMessage]
            ]
        ]

        do {
            return try JSONSerialization.data(withJSONObject: payload)
        } catch {
            throw AIError.invalidRequest(.claude, message: "Could not encode request")
        }
    }

    // MARK: Response

    private struct MessageResponse: Decodable {
        struct ContentBlock: Decodable {
            var type: String
            var text: String?
        }
        struct StopDetails: Decodable {
            var type: String?
            var category: String?
            var explanation: String?
        }
        struct Usage: Decodable {
            var inputTokens: Int?
            var outputTokens: Int?
        }
        var content: [ContentBlock]
        var stopReason: String?
        var stopDetails: StopDetails?
        var usage: Usage?
    }

    private func decode(_ data: Data) throws -> AIResponse {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        guard let message = try? decoder.decode(MessageResponse.self, from: data) else {
            throw AIError.malformedResponse(.claude)
        }

        // A decline arrives as a successful response, so `stop_reason` has to be
        // read before the content is trusted. setup treats it as final rather
        // than asking a second model the same question.
        if message.stopReason == "refusal" {
            throw AIError.refused(.claude, reason: friendlyRefusal(message.stopDetails))
        }

        let text = message.content
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            throw AIError.malformedResponse(.claude)
        }

        let usage = message.usage.map {
            AIUsage(inputTokens: $0.inputTokens ?? 0, outputTokens: $0.outputTokens ?? 0)
        }
        return AIResponse(text: text, provider: .claude, usage: usage)
    }

    /// The provider's own explanation is developer-facing. The user gets a sentence
    /// that tells them what to do next instead.
    private func friendlyRefusal(_ details: MessageResponse.StopDetails?) -> String? {
        guard details != nil else { return nil }
        return String(localized: "The assistant declined to answer that. Try rephrasing the question.")
    }
}
