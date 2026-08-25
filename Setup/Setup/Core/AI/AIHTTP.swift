//
//  AIHTTP.swift
//  setup
//
//  The transport details both providers share: turning a URLSession failure or an
//  HTTP status into one of setup's typed errors. Kept in one place so the two
//  providers can't drift on what "rate limited" means.
//

import Foundation

enum AIHTTP {

    /// Maps a URLSession-level failure. Being offline is called out separately
    /// because the interface has something genuinely reassuring to say about it.
    static func mapTransportError(_ error: Error, provider: AIProviderID) -> AIError {
        if error is CancellationError { return .cancelled }
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return .network(provider) }

        switch nsError.code {
        case NSURLErrorCancelled:
            return .cancelled
        case NSURLErrorTimedOut:
            return .timedOut(provider)
        case NSURLErrorNotConnectedToInternet,
             NSURLErrorNetworkConnectionLost,
             NSURLErrorDataNotAllowed,
             NSURLErrorInternationalRoamingOff:
            return .offline
        default:
            return .network(provider)
        }
    }

    /// Maps an HTTP status. `message` is the provider's own error text, used only
    /// to tell a size problem apart from any other bad request — it never reaches
    /// the user.
    static func mapStatus(
        _ status: Int,
        provider: AIProviderID,
        message: String?,
        retryAfter: TimeInterval?
    ) -> AIError? {
        switch status {
        case 200..<300:
            return nil
        case 400:
            if let message, indicatesSize(message) { return .contextTooLarge(provider) }
            return .invalidRequest(provider, message: message ?? "Bad request")
        case 401, 403:
            return .authenticationFailed(provider)
        case 404:
            return .invalidRequest(provider, message: message ?? "Not found")
        case 413:
            return .contextTooLarge(provider)
        case 429:
            return .rateLimited(provider, retryAfter: retryAfter)
        default:
            return .serverError(provider, status: status)
        }
    }

    private static func indicatesSize(_ message: String) -> Bool {
        let lowered = message.lowercased()
        return lowered.contains("too long")
            || lowered.contains("too large")
            || lowered.contains("context")
            || lowered.contains("maximum") && lowered.contains("token")
    }

    static func retryAfter(from response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "retry-after"),
              let seconds = TimeInterval(value)
        else { return nil }
        return seconds
    }

    /// Pulls a human-readable message out of a provider error envelope, whichever
    /// of the two common shapes it uses.
    static func errorMessage(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        if let message = object["message"] as? String { return message }
        return nil
    }

    static func makeSession(timeout: TimeInterval) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout + 15
        configuration.waitsForConnectivity = false
        // The setup inventory is personal data; nothing about these requests
        // should sit in a shared URL cache.
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    /// Parses a schema string into the object form a request body needs.
    static func schemaObject(from json: String) -> [String: Any]? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return object
    }
}
