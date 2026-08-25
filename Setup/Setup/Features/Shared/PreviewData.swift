//
//  PreviewData.swift
//  setup
//
//  An in-memory container so every screen has a working preview, including the
//  ones that need a populated setup to look like anything.
//

import Foundation
import SwiftData

@MainActor
enum PreviewData {

    static let container: ModelContainer = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        // Previews are a development surface; if this fails the crash points
        // straight at the schema, which is what you want while iterating.
        let container = try! ModelContainer(for: Gear.self, configurations: configuration)
        let items = SampleSetup.build()
        for item in items { container.mainContext.insert(item) }
        SampleSetup.applyRelationships(to: items)
        return container
    }()

    /// An empty container, for checking the states that matter most and are
    /// easiest to forget.
    static let emptyContainer: ModelContainer = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try! ModelContainer(for: Gear.self, configurations: configuration)
    }()

    static var gear: [GearSnapshot] {
        SampleSetup.build().map(\.snapshot)
    }

    static var laptop: GearSnapshot {
        gear.first { $0.category == .laptop } ?? gear[0]
    }

    static var drive: GearSnapshot {
        gear.first { $0.category == .storage } ?? gear[0]
    }

    /// An id that actually exists inside `container`. `SampleSetup.build()` mints
    /// fresh ids on every call, so a preview must ask the container, not the builder.
    static var firstGearID: UUID {
        let descriptor = FetchDescriptor<Gear>(sortBy: [SortDescriptor(\.dateAdded)])
        return (try? container.mainContext.fetch(descriptor))?.first?.id ?? UUID()
    }

    static var digest: SetupDigest {
        SetupDigest(gear: SampleSetup.build())
    }
}
