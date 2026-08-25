//
//  GearEntity.swift
//  setup
//
//  The inventory, as something the rest of the system can talk about.
//
//  Exposing gear as an `AppEntity` is what lets Spotlight surface an item, Siri
//  accept "open my MacBook in setup", and Shortcuts pass one item to another
//  action — without any of those places knowing anything about SwiftData.
//

import AppIntents
import Foundation
import SwiftData

struct GearEntity: AppEntity, Identifiable {

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Equipment")
    }

    static var defaultQuery = GearEntityQuery()

    var id: UUID
    var name: String
    var detail: String
    var symbolName: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(detail)",
            image: .init(systemName: symbolName)
        )
    }

    init(snapshot: GearSnapshot) {
        id = snapshot.id
        name = snapshot.name
        detail = snapshot.subtitle
        symbolName = snapshot.category.symbolName
    }
}

// MARK: - Query

struct GearEntityQuery: EntityQuery, EntityStringQuery {

    @MainActor
    private func inventory() -> [GearSnapshot] {
        let context = PersistenceStore.shared.container.mainContext
        let descriptor = FetchDescriptor<Gear>(sortBy: [SortDescriptor(\.dateAdded, order: .reverse)])
        return ((try? context.fetch(descriptor)) ?? []).map(\.snapshot)
    }

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [GearEntity] {
        let wanted = Set(identifiers)
        return inventory()
            .filter { wanted.contains($0.id) }
            .map(GearEntity.init(snapshot:))
    }

    /// Offered before anything is typed. Favourites first, then whatever was
    /// added most recently — the two things most likely to be wanted.
    @MainActor
    func suggestedEntities() async throws -> [GearEntity] {
        let items = inventory()
        let favourites = items.filter(\.isFavorite)
        let rest = items.filter { !$0.isFavorite }
        return (favourites + rest).prefix(12).map(GearEntity.init(snapshot:))
    }

    /// Uses the same matching the app's own search uses, so asking Siri and
    /// typing into the search field find the same things.
    @MainActor
    func entities(matching string: String) async throws -> [GearEntity] {
        InventorySearch.results(for: string, in: inventory())
            .prefix(12)
            .map(GearEntity.init(snapshot:))
    }
}

// MARK: - Category

/// Exposed so a shortcut can say "show my audio gear" rather than only naming a
/// single item.
///
/// The extension is `nonisolated` deliberately. This project builds with
/// `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so an unannotated extension is
/// main-actor isolated and declares a main-actor-isolated *conformance* — which
/// the `Sendable`-constrained protocols behind `AppEnum` refuse. Nothing in here
/// touches isolated state, so there is nothing to give up by opting out.
nonisolated extension CategoryGroup: AppEnum {

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Category")
    }

    static var caseDisplayRepresentations: [CategoryGroup: DisplayRepresentation] {
        [
            .computing: "Computing",
            .mobile: "Mobile",
            .audio: "Audio",
            .displays: "Displays",
            .cablesAndPower: "Cables & Power",
            .storageAndNetworking: "Storage & Networking",
            .gaming: "Gaming",
            .photography: "Photography",
            .smartHome: "Smart Home",
            .other: "Other"
        ]
    }
}
