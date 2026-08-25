//
//  Recommendation.swift
//  setup
//
//  The typed shapes a model is allowed to return. Nothing in the app reads free
//  prose where it needs a decision: every AI feature decodes into one of these,
//  is validated, and only then reaches the interface.
//

import SwiftUI

// MARK: - Confidence

enum AIConfidence: String, Codable, CaseIterable, Sendable {
    case low
    case medium
    case high

    var displayName: String {
        switch self {
        case .low: String(localized: "Low")
        case .medium: String(localized: "Medium")
        case .high: String(localized: "High")
        }
    }

    /// Plain language for what the confidence actually means, shown alongside it.
    /// A bare word is not an explanation.
    var detail: String {
        switch self {
        case .low: String(localized: "Based on limited information about your setup.")
        case .medium: String(localized: "Based on what you've recorded, with some assumptions.")
        case .high: String(localized: "Based on clear signals in your setup.")
        }
    }

    init(approximating value: Double) {
        switch value {
        case ..<0.4: self = .low
        case ..<0.75: self = .medium
        default: self = .high
        }
    }
}

// MARK: - Purchase verdict

/// setup's answer to "should I buy this". `notNeeded` is a first-class outcome,
/// not a failure to produce a recommendation.
enum PurchaseVerdict: String, Codable, CaseIterable, Sendable {
    case notNeeded
    case wait
    case considerAlternative
    case worthwhile

    var displayName: String {
        switch self {
        case .notNeeded: String(localized: "You don't need this")
        case .wait: String(localized: "Wait")
        case .considerAlternative: String(localized: "Consider an alternative")
        case .worthwhile: String(localized: "Worth buying")
        }
    }

    var symbolName: String {
        switch self {
        case .notNeeded: "hand.raised"
        case .wait: "clock"
        case .considerAlternative: "arrow.triangle.branch"
        case .worthwhile: "checkmark.seal"
        }
    }

    var tint: Color {
        switch self {
        case .notNeeded, .wait: .secondary
        case .considerAlternative: .orange
        case .worthwhile: .green
        }
    }
}

// MARK: - Fit

enum SetupFit: String, Codable, CaseIterable, Sendable {
    case poor
    case workable
    case good
    case excellent

    var displayName: String {
        switch self {
        case .poor: String(localized: "Poor")
        case .workable: String(localized: "Workable")
        case .good: String(localized: "Good")
        case .excellent: String(localized: "Excellent")
        }
    }

    var symbolName: String {
        switch self {
        case .poor: "xmark.circle"
        case .workable: "circle.dotted"
        case .good: "checkmark.circle"
        case .excellent: "checkmark.circle.fill"
        }
    }
}

// MARK: - Purchase advice

/// The result of the purchase advisor. The separation of `facts`, `assessment`
/// and `recommendation` is enforced by the schema, so the interface can always
/// show the reader which is which.
struct PurchaseAdvice: Codable, Sendable, Hashable {
    /// What the item under consideration is, echoed back as understood.
    var subject: String

    var verdict: PurchaseVerdict
    var fit: SetupFit
    var confidence: AIConfidence

    /// Things drawn from the user's own inventory. Verifiable.
    var facts: [String]

    /// setup's reading of those facts. Inference, and labelled as such.
    var assessment: String

    /// Conditions under which the answer would flip. The most useful part of the
    /// whole feature, and the reason a verdict is never presented as final.
    var worthItIf: [String]

    /// Things the user would also need to buy or already owns for this to work.
    var alsoNeeded: [String]

    /// Items in the inventory this advice is about. Validated against the real
    /// inventory before display; unknown ids are dropped rather than shown.
    var relatedGearIDs: [UUID]

    static let empty = PurchaseAdvice(
        subject: "",
        verdict: .wait,
        fit: .workable,
        confidence: .low,
        facts: [],
        assessment: "",
        worthItIf: [],
        alsoNeeded: [],
        relatedGearIDs: []
    )
}

// MARK: - Device insight

/// A short, hedged read on one item, shown on its detail screen.
struct DeviceInsight: Codable, Sendable, Hashable {
    var summary: String
    var confidence: AIConfidence
    var relatedGearIDs: [UUID]
}

// MARK: - Answer

/// The result of a free-form question about the setup.
struct SetupAnswer: Codable, Sendable, Hashable {
    var answer: String
    var confidence: AIConfidence
    /// Items the answer refers to, so the interface can offer a way through to them.
    var relatedGearIDs: [UUID]
    /// Present only when the model declined or couldn't answer usefully.
    var limitation: String?
}

// MARK: - Product identification

/// A model's best guess at what a product is, used to pre-fill the add form.
///
/// Presented as a suggestion the person confirms, never applied on their behalf.
/// `caveat` is required by the schema for exactly that reason: a guess that
/// can't say what it's unsure about shouldn't be offered as a starting point.
struct ProductIdentification: Sendable, Hashable {
    var name: String
    var brand: String
    var modelIdentifier: String
    var category: GearCategory
    var connectors: [Connector]
    var releaseYear: Int?
    var confidence: AIConfidence
    var caveat: String?
}
