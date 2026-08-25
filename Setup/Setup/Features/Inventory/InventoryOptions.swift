//
//  InventoryOptions.swift
//  setup
//
//  How the inventory can be arranged. Four small choices, all reachable from one
//  menu — the alternative is a row of controls above the list competing with the
//  content for attention.
//

import Foundation

enum InventoryLayout: String, CaseIterable, Identifiable {
    case list
    case grid

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .list: String(localized: "List")
        case .grid: String(localized: "Grid")
        }
    }

    var symbolName: String {
        switch self {
        case .list: "list.bullet"
        case .grid: "square.grid.2x2"
        }
    }
}

enum InventorySort: String, CaseIterable, Identifiable {
    case name
    case recentlyAdded
    case oldest
    case category

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .name: String(localized: "Name")
        case .recentlyAdded: String(localized: "Recently Added")
        case .oldest: String(localized: "Age")
        case .category: String(localized: "Category")
        }
    }

    func sort(_ items: [GearSnapshot]) -> [GearSnapshot] {
        switch self {
        case .name:
            items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .recentlyAdded:
            items.sorted { $0.dateAdded > $1.dateAdded }
        case .oldest:
            // Oldest first, with unknown ages last rather than pretending they're new.
            items.sorted { lhs, rhs in
                switch (lhs.purchaseDate, rhs.purchaseDate) {
                case (let left?, let right?): return left < right
                case (nil, _?): return false
                case (_?, nil): return true
                case (nil, nil): return lhs.name < rhs.name
                }
            }
        case .category:
            items.sorted { lhs, rhs in
                if lhs.category != rhs.category {
                    return lhs.category.displayName < rhs.category.displayName
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }
}

enum InventoryGrouping: String, CaseIterable, Identifiable {
    case category
    case kind
    case none

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .category: String(localized: "Category")
        case .kind: String(localized: "Devices & Accessories")
        case .none: String(localized: "None")
        }
    }
}

enum InventoryFilter: String, CaseIterable, Identifiable {
    case all
    case favorites
    case needsAttention

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: String(localized: "Everything")
        case .favorites: String(localized: "Favourites")
        case .needsAttention: String(localized: "Needs Attention")
        }
    }

    var symbolName: String {
        switch self {
        case .all: "tray.full"
        case .favorites: "star"
        case .needsAttention: "exclamationmark.triangle"
        }
    }

    func apply(to items: [GearSnapshot], assessments: [UUID: LifecycleAssessment]) -> [GearSnapshot] {
        switch self {
        case .all: items
        case .favorites: items.filter(\.isFavorite)
        case .needsAttention: items.filter { assessments[$0.id]?.status.deservesAttention == true }
        }
    }
}
