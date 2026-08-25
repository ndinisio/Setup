//
//  CompatibilityEngine.swift
//  setup
//
//  Everything the app can say about how a setup fits together, without asking
//  anyone anything. Connector maps are a small, honest domain model: they answer
//  "will this plug in", "what have I got nothing to charge with", and "what am I
//  holding that no longer connects to anything" precisely, offline, every time.
//

import Foundation

// MARK: - Findings

struct CompatibilityFinding: Identifiable, Hashable, Sendable {
    enum Kind: String, Sendable {
        /// An accessory whose only wired connectors match nothing else owned.
        case orphaned
        /// A battery-dependent device with nothing in the inventory to charge it.
        case unpowered
        /// More of one thing than a setup plausibly needs.
        case redundant
        /// Two items that would need an adapter to work together.
        case adapterNeeded
    }

    var id: String
    var kind: Kind
    var title: String
    var detail: String
    var gearIDs: [UUID]
    var symbolName: String
}

// MARK: - Engine

enum CompatibilityEngine {

    // MARK: Pairwise

    /// The standards two items share directly.
    static func sharedConnectors(_ a: GearSnapshot, _ b: GearSnapshot) -> [Connector] {
        var shared: Set<Connector> = []
        for connector in a.connectors where b.connectors.contains(where: { connector.connects(to: $0) }) {
            shared.insert(connector)
        }
        return shared.sorted { $0.displayName < $1.displayName }
    }

    /// Whether two items can be joined without an adapter.
    static func canConnect(_ a: GearSnapshot, _ b: GearSnapshot) -> Bool {
        !sharedConnectors(a, b).isEmpty
    }

    /// Items in the inventory that could plug into `gear`, excluding itself and
    /// anything already linked by the user.
    static func potentialConnections(
        for gear: GearSnapshot,
        in inventory: [GearSnapshot]
    ) -> [GearSnapshot] {
        inventory.filter { candidate in
            candidate.id != gear.id
                && !gear.linkedGearIDs.contains(candidate.id)
                && canConnect(gear, candidate)
        }
    }

    // MARK: Inventory-wide

    /// Wired accessories whose connectors match nothing else owned. These are the
    /// cables in the drawer that no longer go anywhere.
    static func orphaned(in inventory: [GearSnapshot]) -> [CompatibilityFinding] {
        let devices = inventory.filter { $0.kind == .device }
        guard !devices.isEmpty else { return [] }

        return inventory.compactMap { item -> CompatibilityFinding? in
            guard item.kind == .accessory else { return nil }
            let wired = item.connectors.filter { !$0.isWireless }
            guard !wired.isEmpty else { return nil }

            let connectsToSomething = inventory.contains { other in
                other.id != item.id && canConnect(item, other)
            }
            guard !connectsToSomething else { return nil }

            return CompatibilityFinding(
                id: "orphaned-\(item.id.uuidString)",
                kind: .orphaned,
                title: item.name,
                detail: "Connects over \(wired.map(\.displayName).joined(separator: ", ")), which nothing else in your setup uses.",
                gearIDs: [item.id],
                symbolName: "cable.connector"
            )
        }
    }

    /// Battery-dependent devices with nothing recorded that could charge them.
    ///
    /// Wireless charging counts. So does any cable or charger speaking a power
    /// standard the device accepts.
    static func unpowered(in inventory: [GearSnapshot]) -> [CompatibilityFinding] {
        let powerSources = inventory.filter { item in
            item.category == .charger || item.category == .cable
                || item.category == .powerBank || item.category == .dock
                || item.category == .hub || item.category == .adapter
        }

        return inventory.compactMap { device -> CompatibilityFinding? in
            guard device.isBatteryDependent else { return nil }
            let powerPorts = device.connectors.filter(\.carriesPower)
            guard !powerPorts.isEmpty else { return nil }

            let hasSource = powerSources.contains { source in
                source.connectors.contains { sourceConnector in
                    sourceConnector.carriesPower
                        && powerPorts.contains { $0.connects(to: sourceConnector) }
                }
            }
            guard !hasSource else { return nil }

            return CompatibilityFinding(
                id: "unpowered-\(device.id.uuidString)",
                kind: .unpowered,
                title: device.name,
                detail: "Charges over \(powerPorts.map(\.displayName).joined(separator: " or ")), and you haven't recorded anything that does that. You may simply not have added it yet.",
                gearIDs: [device.id],
                symbolName: "powerplug"
            )
        }
    }

    /// Categories holding more than a setup plausibly needs.
    ///
    /// The thresholds are generous on purpose. Owning three USB-C cables is
    /// sensible; the app should only speak up when a number is genuinely unusual.
    static func redundancies(in inventory: [GearSnapshot]) -> [CompatibilityFinding] {
        let grouped = Dictionary(grouping: inventory, by: \.category)

        return grouped.compactMap { category, items -> CompatibilityFinding? in
            let threshold = redundancyThreshold(for: category)
            guard items.count > threshold else { return nil }

            return CompatibilityFinding(
                id: "redundant-\(category.rawValue)",
                kind: .redundant,
                title: "\(items.count) \(category.displayName.lowercased())s",
                detail: "More than most setups need. Worth a look before buying another — not a reason to get rid of any.",
                gearIDs: items.map(\.id),
                symbolName: category.symbolName
            )
        }
        .sorted { $0.gearIDs.count > $1.gearIDs.count }
    }

    private static func redundancyThreshold(for category: GearCategory) -> Int {
        switch category {
        case .cable: 8
        case .charger, .adapter: 5
        case .powerBank, .controller, .storage: 4
        case .keyboard, .mouse, .headphones, .earbuds, .speaker, .hub, .dock: 3
        case .laptop, .desktop, .phone, .tablet, .display, .console, .router, .printer: 2
        default: 4
        }
    }

    /// Everything worth surfacing, in the order a person would want to see it.
    static func findings(in inventory: [GearSnapshot]) -> [CompatibilityFinding] {
        unpowered(in: inventory) + orphaned(in: inventory) + redundancies(in: inventory)
    }

    // MARK: Coverage

    /// How well the setup's parts actually reach each other. One input to setup health.
    /// Returns a value in 0...1, or nil when there isn't enough to judge.
    static func coverage(in inventory: [GearSnapshot]) -> Double? {
        let wiredItems = inventory.filter { item in
            item.connectors.contains { !$0.isWireless }
        }
        guard wiredItems.count >= 2 else { return nil }

        let connected = wiredItems.filter { item in
            wiredItems.contains { other in other.id != item.id && canConnect(item, other) }
        }
        return Double(connected.count) / Double(wiredItems.count)
    }
}
