//
//  Navigator.swift
//  setup
//
//  Which tab is showing, and what each tab has pushed.
//
//  Navigation state lives here rather than inside the tabs so that something
//  outside the interface — a Shortcut, a Siri request, Spotlight — can open the
//  app directly on an item. Each tab still keeps its own stack, which is what
//  people expect from a tab bar.
//

import SwiftUI

/// A destination inside a stack. A plain value type of my own rather than the
/// model object itself: it survives the item being deleted while the screen is
/// open, and it is unambiguously `Hashable`.
enum GearRoute: Hashable {
    case gear(UUID)
    case group(CategoryGroup)
}

@MainActor
@Observable
final class Navigator {

    enum TabIdentifier: Hashable {
        case home
        case setup
        case discover
        case search
    }

    /// The one navigator for the process.
    ///
    /// App Intents run without a view hierarchy, so an intent that opens the app
    /// on a particular item has nowhere to inject navigation state from. Views
    /// still receive it through the environment rather than reaching for this.
    static let shared = Navigator()

    var selectedTab: TabIdentifier = .home

    var homePath: [GearRoute] = []
    var inventoryPath: [GearRoute] = []
    var discoverPath: [GearRoute] = []
    var searchPath: [GearRoute] = []

    /// Adding is an action, not a destination, so it presents rather than pushes.
    var isAddingGear = false

    var searchText = ""

    // MARK: Entry points

    /// Opens an item from anywhere, including from outside the app.
    func show(gearID: UUID) {
        selectedTab = .setup
        inventoryPath = [.gear(gearID)]
    }

    /// Opens one shelf of the setup — used by the Shortcuts action and by the
    /// browse list in Search.
    func show(group: CategoryGroup) {
        selectedTab = .search
        searchPath = [.group(group)]
    }

    func showInventory() {
        selectedTab = .setup
        inventoryPath = []
    }

    func showAttention() {
        selectedTab = .home
        homePath = []
    }

    func startAdding() {
        isAddingGear = true
    }

    func search(for text: String) {
        selectedTab = .search
        searchPath = []
        searchText = text
    }
}
