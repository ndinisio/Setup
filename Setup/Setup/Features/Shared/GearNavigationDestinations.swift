//
//  GearNavigationDestinations.swift
//  setup
//
//  Four tabs push the same two kinds of destination. Declaring that once means a
//  new destination is added in one place and every stack gets it — rather than
//  three of them getting it and the fourth quietly not.
//

import SwiftUI

extension View {

    func gearNavigationDestinations() -> some View {
        navigationDestination(for: GearRoute.self) { route in
            switch route {
            case .gear(let id):
                GearDetailView(gearID: id)
            case .group(let group):
                CategoryResultsView(group: group)
            }
        }
    }
}
