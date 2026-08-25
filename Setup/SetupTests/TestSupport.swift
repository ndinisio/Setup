//
//  TestSupport.swift
//  SetupTests
//
//  Builders for the tests.
//
//  Everything setup reasons with is a value type over `GearSnapshot`, so almost
//  none of these tests need a model container, a network, or a running app. That
//  is the point of the architecture rather than a happy accident.
//

import Foundation
@testable import Setup

enum Fixture {

    static let now = Date(timeIntervalSince1970: 1_780_000_000)   // 2026-06-08

    static func monthsAgo(_ months: Int, from reference: Date = now) -> Date {
        Calendar.current.date(byAdding: .month, value: -months, to: reference) ?? reference
    }

    static func monthsAhead(_ months: Int, from reference: Date = now) -> Date {
        Calendar.current.date(byAdding: .month, value: months, to: reference) ?? reference
    }

    /// Builds a snapshot through the real model, so tests exercise the same
    /// defaulting the app does rather than a parallel construction path.
    static func gear(
        _ name: String = "Thing",
        brand: String = "",
        model: String = "",
        category: GearCategory = .other,
        kind: GearKind? = nil,
        condition: GearCondition = .excellent,
        connectors: [Connector] = [],
        ageMonths: Int? = nil,
        price: Double? = nil,
        currency: String? = nil,
        warrantyMonthsAhead: Int? = nil,
        serviceLifeMonths: Int? = nil,
        location: String = "",
        notes: String = "",
        favourite: Bool = false,
        linkedTo: [UUID] = []
    ) -> GearSnapshot {
        let item = Gear(
            name: name,
            brand: brand,
            modelIdentifier: model,
            category: category,
            kind: kind,
            condition: condition,
            connectors: connectors,
            purchaseDate: ageMonths.map { monthsAgo($0) },
            purchasePrice: price,
            currencyCode: currency,
            warrantyExpiry: warrantyMonthsAhead.map { monthsAhead($0) },
            location: location,
            notes: notes,
            expectedServiceLifeMonths: serviceLifeMonths,
            isFavorite: favourite
        )
        item.linkedGearIDs = linkedTo
        return item.snapshot
    }
}

// MARK: - Stub provider

/// A provider that returns whatever the test tells it to, in order, and records
/// how many times it was asked.
final class StubProvider: AIProvider, @unchecked Sendable {

    let id: AIProviderID
    let modelIdentifier = "stub"
    let isConfigured: Bool

    private let lock = NSLock()
    private var outcomes: [Result<String, AIError>]
    private(set) var callCount = 0

    init(id: AIProviderID, isConfigured: Bool = true, outcomes: [Result<String, AIError>]) {
        self.id = id
        self.isConfigured = isConfigured
        self.outcomes = outcomes
    }

    var calls: Int {
        lock.lock(); defer { lock.unlock() }
        return callCount
    }

    func generate(_ request: AIRequest) async throws -> AIResponse {
        lock.lock()
        callCount += 1
        // The last outcome repeats, so a test can say "this provider always fails"
        // without listing an outcome per attempt.
        let outcome = outcomes.count > 1 ? outcomes.removeFirst() : (outcomes.first ?? .failure(.allProvidersFailed))
        lock.unlock()

        switch outcome {
        case .success(let text):
            return AIResponse(text: text, provider: id, usage: nil)
        case .failure(let error):
            throw error
        }
    }
}

enum StubResponse {

    static let answer = """
    {"answer": "Your setup is fine.", "confidence": "high", "relatedGearIDs": []}
    """

    static func answer(referencing ids: [UUID]) -> String {
        let list = ids.map { "\"\($0.uuidString)\"" }.joined(separator: ", ")
        return """
        {"answer": "Two of these overlap.", "confidence": "medium", "relatedGearIDs": [\(list)]}
        """
    }

    static let advice = """
    {
      "subject": "An iPad Pro",
      "verdict": "notNeeded",
      "fit": "excellent",
      "confidence": "high",
      "facts": ["You already own an iPad."],
      "assessment": "Your current iPad covers the same ground.",
      "worthItIf": ["You need the larger display."],
      "alsoNeeded": [],
      "relatedGearIDs": []
    }
    """
}
