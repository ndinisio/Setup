//
//  GroqProvider.swift
//  setup
//
//  The fallback. A genuine one: same protocol, same request, same validation on
//  the way out — the only thing that changes is which service answered, and the
//  user is never told which one it was.
//
//  Groq's API is OpenAI-shaped, which means it can't take a JSON Schema the way
//  the Messages API can. Where a caller asked for structure, the schema is put
//  into the prompt and the response is validated on arrival instead. That is
//  weaker, so `AIResponseValidator` treats every response the same way regardless
//  of which provider produced it.
//

import Foundation

struct GroqProvider: AIProvider {

    let id: AIProviderID = .groq
    let modelIdentifier: String

    private let credentials: AICredentialStoring
    private let endpoint = URL(string: "https://api.groq.com/openai/v1/chat/completions")!

    init(
        credentials: AICredentialStoring,
        model: String = GroqProvider.defaultModel
    ) {
        self.credentials = credentials
        self.modelIdentifier = model
    }

    /// Groq's catalogue moves quickly. This is a default, not a constant — it can
    /// be changed in Settings without touching code.
    static let defaultModel = "llama-3.3-70b-versatile"

    var isConfigured: Bool { credentials.hasKey(for: .groq) }

    // MARK: Request

    func generate(_ request: AIRequest) async throws -> AIResponse {
        guard let apiKey = credentials.key(for: .groq) else {
            throw AIError.notConfigured(.groq)
        }

        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = request.timeout
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.httpBody = try body(for: request)

        let session = AIHTTP.makeSession(timeout: request.timeout)
        defer { session.finishTasksAndInvalidate() }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw AIHTTP.mapTransportError(error, provider: .groq)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIError.malformedResponse(.groq)
        }
        if let error = AIHTTP.mapStatus(
            http.statusCode,
            provider: .groq,
            message: AIHTTP.errorMessage(from: data),
            retryAfter: AIHTTP.retryAfter(from: http)
        ) {
            throw error
        }

        return try decode(data)
    }

    private func body(for request: AIRequest) throws -> Data {
        var userMessage = request.composedUserMessage
        var payload: [String: Any] = [
            "model": modelIdentifier,
            "max_tokens": request.maxOutputTokens,
            "temperature": temperature(for: request.effort)
        ]

        if case .json(let schema) = request.responseFormat {
            payload["response_format"] = ["type": "json_object"]
            // JSON mode here requires the instruction to be in the prompt, and the
            // schema has to travel as text since the API won't take it as a schema.
            userMessage += """


            Respond with a single JSON object and nothing else — no prose, no code fence.
            It must conform to this JSON Schema:

            \(schema)
            """
        }

        payload["messages"] = [
            ["role": "system", "content": request.systemPrompt],
            ["role": "user", "content": userMessage]
        ]

        do {
            return try JSONSerialization.data(withJSONObject: payload)
        } catch {
            throw AIError.invalidRequest(.groq, message: "Could not encode request")
        }
    }

    private func temperature(for effort: AIEffort) -> Double {
        switch effort {
        case .low: 0.2
        case .medium: 0.3
        case .high: 0.4
        }
    }

    // MARK: Response

    private struct ChatResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { var content: String? }
            var message: Message?
            var finishReason: String?
        }
        struct Usage: Decodable {
            var promptTokens: Int?
            var completionTokens: Int?
        }
        var choices: [Choice]
        var usage: Usage?
    }

    private func decode(_ data: Data) throws -> AIResponse {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        guard let chat = try? decoder.decode(ChatResponse.self, from: data),
              let choice = chat.choices.first
        else {
            throw AIError.malformedResponse(.groq)
        }

        if choice.finishReason == "content_filter" {
            throw AIError.refused(.groq, reason: nil)
        }

        let text = (choice.message?.content ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw AIError.malformedResponse(.groq)
        }

        let usage = chat.usage.map {
            AIUsage(inputTokens: $0.promptTokens ?? 0, outputTokens: $0.completionTokens ?? 0)
        }
        return AIResponse(text: text, provider: .groq, usage: usage)
    }
}
