//
//  SetupHealthEngine.swift
//  setup
//
//  An overall read on a setup, expressed in dimensions a person can act on.
//
//  There is deliberately no score. "87/100" implies a calculation precise enough
//  to defend, and no honest calculation here is. Five named dimensions, each with
//  a rating and a reason, tell someone more and claim less.
//

import SwiftUI

// MARK: - Rating

enum HealthRating: String, CaseIterable, Sendable, Comparable {
    case excellent
    case good
    case fair
    case needsAttention

    private var order: Int {
        switch self {
        case .excellent: 0
        case .good: 1
        case .fair: 2
        case .needsAttention: 3
        }
    }

    static func < (lhs: HealthRating, rhs: HealthRating) -> Bool { lhs.order < rhs.order }

    var displayName: String {
        switch self {
        case .excellent: String(localized: "Excellent")
        case .good: String(localized: "Good")
        case .fair: String(localized: "Fair")
        case .needsAttention: String(localized: "Needs attention")
        }
    }

    var symbolName: String {
        switch self {
        case .excellent: "checkmark.circle.fill"
        case .good: "checkmark.circle"
        case .fair: "circle.lefthalf.filled"
        case .needsAttention: "exclamationmark.circle"
        }
    }

    var tint: Color {
        switch self {
        case .excellent, .good: .green
        case .fair: .orange
        case .needsAttention: .red
        }
    }
}

// MARK: - Dimensions

struct HealthDimension: Identifiable, Hashable, Sendable {
    enum Axis: String, CaseIterable, Sendable {
        case compatibility
        case ageProfile
        case redundancy
        case reliability
        case upgradePressure

        var displayName: String {
            switch self {
            case .compatibility: String(localized: "Compatibility")
            case .ageProfile: String(localized: "Age profile")
            case .redundancy: String(localized: "Redundancy")
            case .reliability: String(localized: "Reliability")
            case .upgradePressure: String(localized: "Upgrade pressure")
            }
        }
    }

    var id: String { axis.rawValue }
    var axis: Axis
    var rating: HealthRating
    /// One sentence saying why. A rating without a reason is decoration.
    var reason: String
}

struct SetupHealth: Hashable, Sendable {
    var dimensions: [HealthDimension]
    var summary: String
    var deviceCount: Int
    var accessoryCount: Int

    /// The worst rating present, which is what the overview leads with.
    var headline: HealthRating {
        dimensions.map(\.rating).max() ?? .good
    }

    static let empty = SetupHealth(dimensions: [], summary: "", deviceCount: 0, accessoryCount: 0)
}

// MARK: - Engine

enum SetupHealthEngine {

    static func evaluate(
        _ inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment]? = nil,
        asOf now: Date = Date()
    ) -> SetupHealth {

        guard !inventory.isEmpty else { return .empty }

        let lifecycle = assessments ?? LifecycleEngine.assessAll(inventory, asOf: now)
        let devices = inventory.filter { $0.kind == .device }
        let accessories = inventory.filter { $0.kind == .accessory }

        var dimensions: [HealthDimension] = []

        // --- Compatibility -------------------------------------------------

        let orphans = CompatibilityEngine.orphaned(in: inventory)
        let unpowered = CompatibilityEngine.unpowered(in: inventory)
        let problems = orphans.count + unpowered.count

        let compatibilityRating: HealthRating
        let compatibilityReason: String
        if let coverage = CompatibilityEngine.coverage(in: inventory) {
            switch (problems, coverage) {
            case (0, 0.9...):
                compatibilityRating = .excellent
                compatibilityReason = "Everything you've recorded connects to something else you own."
            case (0, _):
                compatibilityRating = .good
                compatibilityReason = "No connection gaps, though a few items stand on their own."
            case (1...2, _):
                compatibilityRating = .fair
                compatibilityReason = problems == 1
                    ? "One item doesn't connect to anything else you've recorded."
                    : "A couple of items don't connect to anything else you've recorded."
            default:
                compatibilityRating = .needsAttention
                compatibilityReason = "\(problems) items don't connect to anything else you've recorded."
            }
        } else {
            compatibilityRating = .good
            compatibilityReason = "Not enough connector detail recorded to say much yet."
        }
        dimensions.append(.init(axis: .compatibility, rating: compatibilityRating, reason: compatibilityReason))

        // --- Age profile ---------------------------------------------------

        let dated = inventory.filter { $0.purchaseDate != nil }
        if dated.isEmpty {
            dimensions.append(.init(
                axis: .ageProfile,
                rating: .fair,
                reason: "No purchase dates recorded, so age can't be assessed."
            ))
        } else {
            let ratios = dated.compactMap { item -> Double? in
                guard let age = item.ageInMonths(asOf: now) else { return nil }
                return Double(age) / Double(max(item.effectiveServiceLifeMonths, 1))
            }
            let average = ratios.reduce(0, +) / Double(max(ratios.count, 1))
            let rating: HealthRating = switch average {
            case ..<0.35: .excellent
            case ..<0.6: .good
            case ..<0.85: .fair
            default: .needsAttention
            }
            let percent = Int((average * 100).rounded())
            dimensions.append(.init(
                axis: .ageProfile,
                rating: rating,
                reason: "On average your setup is about \(percent)% through its typical service life."
            ))
        }

        // --- Redundancy ------------------------------------------------------

        let redundancies = CompatibilityEngine.redundancies(in: inventory)
        let redundancyRating: HealthRating = switch redundancies.count {
        case 0: .excellent
        case 1: .good
        case 2: .fair
        default: .needsAttention
        }
        dimensions.append(.init(
            axis: .redundancy,
            rating: redundancyRating,
            reason: redundancies.isEmpty
                ? "Nothing looks duplicated."
                : "You have several of: \(redundancies.prefix(3).map(\.title).joined(separator: ", "))."
        ))

        // --- Reliability -----------------------------------------------------

        let poor = inventory.filter { $0.condition == .poor }.count
        let fair = inventory.filter { $0.condition == .fair }.count
        let reliabilityRating: HealthRating = switch (poor, fair) {
        case (0, 0): .excellent
        case (0, 1...2): .good
        case (0, _): .fair
        case (1, _): .fair
        default: .needsAttention
        }
        dimensions.append(.init(
            axis: .reliability,
            rating: reliabilityRating,
            reason: poor == 0 && fair == 0
                ? "Nothing is marked as worn or unreliable."
                : "\(poor + fair) \(poor + fair == 1 ? "item is" : "items are") marked fair or poor."
        ))

        // --- Upgrade pressure --------------------------------------------------
        //
        // Low pressure is the good outcome. An app that tells you to buy things is
        // not being helpful; an app that tells you that you needn't is.

        let attention = lifecycle.values.filter(\.status.deservesAttention).count
        let pressureRating: HealthRating = switch attention {
        case 0: .excellent
        case 1: .good
        case 2...3: .fair
        default: .needsAttention
        }
        dimensions.append(.init(
            axis: .upgradePressure,
            rating: pressureRating,
            reason: attention == 0
                ? "Nothing is asking to be replaced."
                : "\(attention) \(attention == 1 ? "item is" : "items are") worth reassessing — none of them urgently."
        ))

        return SetupHealth(
            dimensions: dimensions,
            summary: summary(for: dimensions, itemCount: inventory.count),
            deviceCount: devices.count,
            accessoryCount: accessories.count
        )
    }

    private static func summary(for dimensions: [HealthDimension], itemCount: Int) -> String {
        let worst = dimensions.map(\.rating).max() ?? .good
        switch worst {
        case .excellent: return "Your setup is in excellent shape."
        case .good: return "Your setup is in good shape."
        case .fair: return "Your setup is in reasonable shape, with a couple of things worth a look."
        case .needsAttention: return "A few parts of your setup are worth attention."
        }
    }
}
