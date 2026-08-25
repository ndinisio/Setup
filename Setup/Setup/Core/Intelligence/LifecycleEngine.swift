//
//  LifecycleEngine.swift
//  setup
//
//  Replacement thinking, done locally and deterministically.
//
//  The rule this file exists to avoid is "older than three years, replace it".
//  Age is one signal. Condition, battery dependence, the maturity of the ports an
//  item speaks, whether it is still covered, and what the owner said they expect
//  from it all move the answer — and the result always carries its reasons, so a
//  person can disagree with the reasoning rather than just the verdict.
//

import Foundation

// MARK: - Result types

struct LifecycleReason: Identifiable, Hashable, Sendable {
    var id: String
    var text: String
    var symbolName: String
}

struct LifecycleAssessment: Hashable, Sendable {
    var status: LifecycleStatus

    /// One hedged sentence. This is the line the interface leads with.
    var headline: String

    /// Why the engine landed where it did, in the order that matters.
    var reasons: [LifecycleReason]

    /// Calendar years in which reassessment is likely to be worthwhile.
    /// Absent when the purchase date is unknown — an unknown age produces no forecast.
    var reassessFrom: Int?
    var reassessTo: Int?

    /// "1 yr 10 mo", or nil when the purchase date is unknown.
    var ageDescription: String?

    /// How much the assessment should be trusted, given how much the owner has recorded.
    var confidence: AIConfidence
}

// MARK: - Engine

enum LifecycleEngine {

    /// Assess one item. Pure: same inputs, same answer, no network, no storage.
    static func assess(
        _ gear: GearSnapshot,
        asOf now: Date = Date(),
        calendar: Calendar = .current
    ) -> LifecycleAssessment {

        let serviceLife = Double(max(gear.effectiveServiceLifeMonths, 1))
        let age = gear.ageInMonths(asOf: now, calendar: calendar)
        var reasons: [LifecycleReason] = []

        // --- Age ---------------------------------------------------------
        // Expressed as a fraction of the service life this item should be judged
        // against, so a four-year-old cable and a four-year-old display are not
        // treated as the same fact.

        var pressure = 0.0
        if let age {
            let ratio = Double(age) / serviceLife
            pressure += min(ratio, 1.4)

            let yearsText = formattedAge(months: age)
            if ratio < 0.5 {
                reasons.append(.init(
                    id: "age",
                    text: "\(yearsText) old — comfortably inside the \(Int(serviceLife / 12))-year service life typical for \(gear.category.displayName.lowercased())s.",
                    symbolName: "calendar"
                ))
            } else if ratio < 1.0 {
                reasons.append(.init(
                    id: "age",
                    text: "\(yearsText) old, against a typical service life of about \(Int(serviceLife / 12)) years.",
                    symbolName: "calendar"
                ))
            } else {
                reasons.append(.init(
                    id: "age",
                    text: "\(yearsText) old — past the \(Int(serviceLife / 12)) years typical for this kind of hardware. Plenty last longer.",
                    symbolName: "calendar"
                ))
            }
        } else {
            // No purchase date. Say so, and lean on condition instead of guessing.
            pressure += 0.4
            reasons.append(.init(
                id: "age-unknown",
                text: "No purchase date recorded, so this assessment rests on condition alone.",
                symbolName: "questionmark.circle"
            ))
        }

        // --- Condition ---------------------------------------------------
        // The owner's own judgement, weighted heavily. They can see the thing.

        pressure += gear.condition.wearFactor * 0.7
        switch gear.condition {
        case .excellent:
            reasons.append(.init(id: "condition", text: "You've marked it as in excellent condition.", symbolName: "checkmark.seal"))
        case .good:
            reasons.append(.init(id: "condition", text: "You've marked it as in good condition.", symbolName: "checkmark.circle"))
        case .fair:
            reasons.append(.init(id: "condition", text: "You've marked it as fair — wear is usually what decides these, not age.", symbolName: "exclamationmark.circle"))
        case .poor:
            reasons.append(.init(id: "condition", text: "You've marked it as in poor condition, which outweighs everything else here.", symbolName: "exclamationmark.triangle"))
        }

        // --- Battery dependence ------------------------------------------
        // Only once a battery-bound item is well into its life; a one-year-old
        // phone has a battery, and that is not interesting yet.

        if gear.isBatteryDependent, let age, Double(age) / serviceLife > 0.55 {
            pressure += 0.18
            reasons.append(.init(
                id: "battery",
                text: "Its usable life is largely set by a battery, which may be worth checking before anything else.",
                symbolName: "battery.75percent"
            ))
        }

        // --- Connector maturity ------------------------------------------
        // A legacy port is a reason to look, never a reason to replace.

        let wired = gear.connectors.filter { !$0.isWireless }
        if !wired.isEmpty {
            let legacy = wired.filter { $0.maturity == .legacy }
            if legacy.count == wired.count {
                pressure += 0.15
                reasons.append(.init(
                    id: "connectors",
                    text: "Connects only over \(listSentence(legacy.map(\.displayName))), which newer hardware is moving away from.",
                    symbolName: "cable.connector"
                ))
            } else if !legacy.isEmpty {
                pressure += 0.05
                reasons.append(.init(
                    id: "connectors",
                    text: "Uses \(listSentence(legacy.map(\.displayName))) alongside more current standards.",
                    symbolName: "cable.connector"
                ))
            }
        }

        // --- Warranty ------------------------------------------------------

        if gear.isUnderWarranty(asOf: now) {
            pressure -= 0.08
            if let expiry = gear.warrantyExpiry {
                reasons.append(.init(
                    id: "warranty",
                    text: "Still covered until \(expiry.formatted(date: .abbreviated, time: .omitted)).",
                    symbolName: "checkmark.shield"
                ))
            }
        }

        // --- Banding -------------------------------------------------------

        var status = band(for: pressure)

        // Condition is allowed to override the banding in one direction only.
        // Something the owner calls unreliable is not "excellent" because it is new.
        if gear.condition == .poor {
            status = max(status, .replacementConsideration)
        }
        if gear.condition == .fair {
            status = max(status, .monitor)
        }

        // --- Forecast --------------------------------------------------------

        var reassessFrom: Int?
        var reassessTo: Int?
        if let purchaseDate = gear.purchaseDate,
           let endOfLife = calendar.date(byAdding: .month, value: gear.effectiveServiceLifeMonths, to: purchaseDate) {
            let year = calendar.component(.year, from: endOfLife)
            reassessFrom = year
            reassessTo = year + 1
        }

        return LifecycleAssessment(
            status: status,
            headline: headline(for: status, gear: gear),
            reasons: reasons,
            reassessFrom: reassessFrom,
            reassessTo: reassessTo,
            ageDescription: age.map(formattedAge(months:)),
            confidence: confidence(for: gear, hasAge: age != nil)
        )
    }

    /// Assess a whole inventory in one pass.
    static func assessAll(
        _ gear: [GearSnapshot],
        asOf now: Date = Date(),
        calendar: Calendar = .current
    ) -> [UUID: LifecycleAssessment] {
        gear.reduce(into: [:]) { result, item in
            result[item.id] = assess(item, asOf: now, calendar: calendar)
        }
    }

    // MARK: Private

    private static func band(for pressure: Double) -> LifecycleStatus {
        switch pressure {
        case ..<0.35: .excellent
        case ..<0.65: .healthy
        case ..<0.92: .monitor
        case ..<1.18: .replacementConsideration
        default: .overdue
        }
    }

    /// Deliberately hedged. None of these is a statement of fact about the future.
    private static func headline(for status: LifecycleStatus, gear: GearSnapshot) -> String {
        switch status {
        case .excellent:
            "No reason to replace this."
        case .healthy:
            "Still a good fit for your setup."
        case .monitor:
            "Worth keeping an eye on, but nothing needs doing."
        case .replacementConsideration:
            gear.isBatteryDependent
                ? "Approaching the age where battery life and software support are worth reassessing."
                : "Approaching the age where it's worth reassessing."
        case .overdue:
            "Past its typical service life. Still working is still a good reason to keep it."
        }
    }

    private static func confidence(for gear: GearSnapshot, hasAge: Bool) -> AIConfidence {
        var signals = 0
        if hasAge { signals += 2 }
        if gear.expectedServiceLifeMonths != nil { signals += 1 }
        if !gear.connectors.isEmpty { signals += 1 }
        if gear.warrantyExpiry != nil { signals += 1 }
        switch signals {
        case 0...1: return .low
        case 2...3: return .medium
        default: return .high
        }
    }

    static func formattedAge(months: Int) -> String {
        let years = months / 12
        let remainder = months % 12
        switch (years, remainder) {
        case (0, 0): return "Less than a month"
        case (0, let m): return "\(m) mo"
        case (let y, 0): return "\(y) yr"
        case (let y, let m): return "\(y) yr \(m) mo"
        }
    }

    private static func listSentence(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) and \(items[1])"
        default: return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
        }
    }
}
