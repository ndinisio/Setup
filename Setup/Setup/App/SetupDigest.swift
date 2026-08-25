//
//  SetupDigest.swift
//  setup
//
//  One pass over the inventory, producing everything the screens need to read.
//
//  Built at the top of a view's body and passed down, so a screen showing status
//  in four places computes it once. All of it is local arithmetic — nothing here
//  waits on anything.
//

import Foundation

struct SetupDigest {

    let inventory: [GearSnapshot]
    let assessments: [UUID: LifecycleAssessment]
    let health: SetupHealth
    let findings: [CompatibilityFinding]

    init(gear: [Gear], now: Date = Date()) {
        let snapshots = gear.map(\.snapshot)
        self.inventory = snapshots
        self.assessments = LifecycleEngine.assessAll(snapshots, asOf: now)
        self.health = SetupHealthEngine.evaluate(snapshots, assessments: assessments, asOf: now)
        self.findings = CompatibilityEngine.findings(in: snapshots)
    }

    var isEmpty: Bool { inventory.isEmpty }

    var devices: [GearSnapshot] { inventory.filter { $0.kind == .device } }
    var accessories: [GearSnapshot] { inventory.filter { $0.kind == .accessory } }

    /// Items whose assessment says they're worth reassessing, worst first. This is
    /// what Home leads with when there is anything to lead with.
    var needingAttention: [GearSnapshot] {
        inventory
            .filter { assessments[$0.id]?.status.deservesAttention == true }
            .sorted { lhs, rhs in
                let left = assessments[lhs.id]?.status ?? .healthy
                let right = assessments[rhs.id]?.status ?? .healthy
                if left != right { return left > right }
                return lhs.name < rhs.name
            }
    }

    /// Items sitting one band below attention — worth surfacing quietly, under a
    /// heading that says they're not urgent.
    var worthWatching: [GearSnapshot] {
        inventory
            .filter { assessments[$0.id]?.status == .monitor }
            .sorted { $0.name < $1.name }
    }

    /// Warranties ending inside the next three months.
    func warrantiesEndingSoon(asOf now: Date = Date(), calendar: Calendar = .current) -> [GearSnapshot] {
        guard let horizon = calendar.date(byAdding: .month, value: 3, to: now) else { return [] }
        return inventory
            .filter { item in
                guard let expiry = item.warrantyExpiry else { return false }
                return expiry > now && expiry <= horizon
            }
            .sorted { ($0.warrantyExpiry ?? now) < ($1.warrantyExpiry ?? now) }
    }

    var recentlyAdded: [GearSnapshot] {
        inventory.sorted { $0.dateAdded > $1.dateAdded }
    }

    var favorites: [GearSnapshot] {
        inventory.filter(\.isFavorite).sorted { $0.name < $1.name }
    }

    /// One populated shelf of the inventory. A named type rather than a tuple,
    /// because `ForEach` needs a real identity to iterate on.
    struct GroupSection: Identifiable, Hashable {
        var group: CategoryGroup
        var items: [GearSnapshot]
        var id: String { group.rawValue }
    }

    /// Groups actually in use, largest first. The inventory browses by these rather
    /// than by a fixed list, so a setup of six things doesn't show ten empty shelves.
    var populatedGroups: [GroupSection] {
        Dictionary(grouping: inventory, by: \.group)
            .map { GroupSection(group: $0.key, items: $0.value.sorted { $0.name < $1.name }) }
            .sorted { lhs, rhs in
                if lhs.items.count != rhs.items.count { return lhs.items.count > rhs.items.count }
                return lhs.group.displayName < rhs.group.displayName
            }
    }

    func snapshot(for id: UUID) -> GearSnapshot? {
        inventory.first { $0.id == id }
    }

    func assessment(for id: UUID) -> LifecycleAssessment? {
        assessments[id]
    }

    /// The items a given item is recorded as being used with.
    func linked(to item: GearSnapshot) -> [GearSnapshot] {
        item.linkedGearIDs.compactMap { id in inventory.first { $0.id == id } }
            .sorted { $0.name < $1.name }
    }
}
