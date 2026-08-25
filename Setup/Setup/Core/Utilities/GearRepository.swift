//
//  GearRepository.swift
//  setup
//
//  The only thing allowed to write gear.
//
//  Its main reason to exist is relationship symmetry. "Used with" is a mutual
//  statement, and the store holds it as two lists of ids, so every link must be
//  written and removed on both sides. Leaving that to call sites would guarantee
//  a dangling reference eventually; here it is one method that cannot get it wrong.
//

import Foundation
import SwiftData

@MainActor
struct GearRepository {

    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: Reading

    func allGear() -> [Gear] {
        let descriptor = FetchDescriptor<Gear>(sortBy: [SortDescriptor(\.dateAdded, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func gear(with id: UUID) -> Gear? {
        allGear().first { $0.id == id }
    }

    // MARK: Writing

    func insert(_ gear: Gear) {
        context.insert(gear)
        save()
    }

    /// Removes an item and every reference to it. Without the second half, other
    /// items keep pointing at something that no longer exists.
    func delete(_ gear: Gear) {
        let id = gear.id
        for other in allGear() where other.linkedGearIDs.contains(id) {
            other.linkedGearIDs.removeAll { $0 == id }
        }
        context.delete(gear)
        save()
    }

    func delete(_ gear: [Gear]) {
        for item in gear { delete(item) }
    }

    // MARK: Relationships

    func link(_ first: Gear, to second: Gear) {
        guard first.id != second.id else { return }
        if !first.linkedGearIDs.contains(second.id) { first.linkedGearIDs.append(second.id) }
        if !second.linkedGearIDs.contains(first.id) { second.linkedGearIDs.append(first.id) }
        save()
    }

    func unlink(_ first: Gear, from second: Gear) {
        first.linkedGearIDs.removeAll { $0 == second.id }
        second.linkedGearIDs.removeAll { $0 == first.id }
        save()
    }

    /// Replaces an item's links wholesale, keeping both sides consistent.
    func setLinks(for gear: Gear, to ids: [UUID]) {
        let desired = Set(ids).subtracting([gear.id])
        let current = Set(gear.linkedGearIDs)
        let inventory = allGear()

        for id in current.subtracting(desired) {
            inventory.first { $0.id == id }?.linkedGearIDs.removeAll { $0 == gear.id }
        }
        for id in desired.subtracting(current) {
            guard let other = inventory.first(where: { $0.id == id }) else { continue }
            if !other.linkedGearIDs.contains(gear.id) { other.linkedGearIDs.append(gear.id) }
        }
        gear.linkedGearIDs = Array(desired)
        save()
    }

    // MARK: Sample data

    /// Adds the optional example setup. Every item is flagged, so it can be told
    /// apart in the interface and removed in one action — real items are never
    /// mixed into it and never carry the flag.
    func insertSampleSetup() {
        let items = SampleSetup.build()
        for item in items { context.insert(item) }
        SampleSetup.applyRelationships(to: items)
        save()
    }

    func removeSampleSetup() {
        let samples = allGear().filter(\.isSample)
        delete(samples)
    }

    var hasSampleData: Bool {
        allGear().contains { $0.isSample }
    }

    // MARK: Persistence

    /// SwiftData autosaves, but an explicit save after a discrete user action means
    /// the write has happened by the time the interface says it has.
    func save() {
        guard context.hasChanges else { return }
        try? context.save()
    }
}
