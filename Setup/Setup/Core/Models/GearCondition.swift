//
//  GearCondition.swift
//  setup
//

import Foundation

/// The owner's own judgement of physical and functional state. Never inferred —
/// only the person holding the thing actually knows.
enum GearCondition: String, CaseIterable, Codable, Identifiable, Sendable {
    case excellent
    case good
    case fair
    case poor

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .excellent: String(localized: "Excellent")
        case .good: String(localized: "Good")
        case .fair: String(localized: "Fair")
        case .poor: String(localized: "Poor")
        }
    }

    var detail: String {
        switch self {
        case .excellent: String(localized: "Works perfectly, looks new")
        case .good: String(localized: "Works well, some wear")
        case .fair: String(localized: "Usable, showing its age")
        case .poor: String(localized: "Unreliable or damaged")
        }
    }

    /// 0 = as new, 1 = failing. One input to the lifecycle assessment.
    var wearFactor: Double {
        switch self {
        case .excellent: 0.0
        case .good: 0.15
        case .fair: 0.45
        case .poor: 0.85
        }
    }
}
