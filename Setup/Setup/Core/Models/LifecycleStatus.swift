//
//  LifecycleStatus.swift
//  setup
//
//  The five things setup is willing to say about a piece of hardware's future.
//  Every one of them is hedged on purpose: these are estimates, and the interface
//  should never dress an estimate up as a fact.
//

import SwiftUI

enum LifecycleStatus: String, CaseIterable, Codable, Identifiable, Sendable, Comparable {
    case excellent
    case healthy
    case monitor
    case replacementConsideration
    case overdue

    var id: String { rawValue }

    private var severity: Int {
        switch self {
        case .excellent: 0
        case .healthy: 1
        case .monitor: 2
        case .replacementConsideration: 3
        case .overdue: 4
        }
    }

    static func < (lhs: LifecycleStatus, rhs: LifecycleStatus) -> Bool {
        lhs.severity < rhs.severity
    }

    var displayName: String {
        switch self {
        case .excellent: String(localized: "Excellent")
        case .healthy: String(localized: "Healthy")
        case .monitor: String(localized: "Worth monitoring")
        case .replacementConsideration: String(localized: "Worth reassessing")
        case .overdue: String(localized: "Past typical service life")
        }
    }

    /// Shown beside the label so status never depends on colour alone.
    var symbolName: String {
        switch self {
        case .excellent: "checkmark.circle.fill"
        case .healthy: "checkmark.circle"
        case .monitor: "eye.circle"
        case .replacementConsideration: "clock.badge.exclamationmark"
        case .overdue: "exclamationmark.triangle"
        }
    }

    var tint: Color {
        switch self {
        case .excellent, .healthy: .green
        case .monitor: .secondary
        case .replacementConsideration: .orange
        case .overdue: .red
        }
    }

    /// Whether this status is worth surfacing on Home unprompted.
    var deservesAttention: Bool {
        self >= .replacementConsideration
    }
}
