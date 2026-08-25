//
//  Haptics.swift
//  setup
//
//  Feedback is used in three places and no others: a saved item, a removed item,
//  and an arriving AI result the person waited for. Tapping a row is not an
//  achievement and should not buzz.
//

import SwiftUI

enum SetupFeedback {
    /// Something the person created now exists.
    case saved
    /// Something was removed.
    case removed
    /// A result the person waited for has arrived.
    case resultReady

    var sensoryFeedback: SensoryFeedback {
        switch self {
        case .saved: .success
        case .removed: .impact(weight: .light)
        case .resultReady: .impact(weight: .light)
        }
    }
}
