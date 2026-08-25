//
//  GearSnapshot.swift
//  setup
//
//  A value copy of a `Gear` record. Everything that reasons about the setup —
//  the lifecycle engine, the compatibility engine, the health engine, the AI
//  context builder — works on these rather than on SwiftData objects. That keeps
//  all of the interesting logic pure, synchronous, `Sendable` and trivially
//  testable without a model container.
//
//  It deliberately has no `serialNumber`.
//

import Foundation

struct GearSnapshot: Identifiable, Hashable, Sendable, Codable {
    var id: UUID
    var name: String
    var brand: String
    var modelIdentifier: String
    var category: GearCategory
    var kind: GearKind
    var condition: GearCondition
    var connectors: [Connector]
    var purchaseDate: Date?
    var purchasePrice: Double?
    var currencyCode: String?
    var releaseYear: Int?
    var warrantyExpiry: Date?
    var location: String
    var notes: String
    var expectedServiceLifeMonths: Int?
    var batteryDependentOverride: Bool?
    var linkedGearIDs: [UUID]
    var isFavorite: Bool
    var dateAdded: Date
    var isSample: Bool
}

extension GearSnapshot {

    var group: CategoryGroup { category.group }

    var isBatteryDependent: Bool {
        batteryDependentOverride ?? category.isBatteryDependent
    }

    var effectiveServiceLifeMonths: Int {
        expectedServiceLifeMonths ?? category.typicalServiceLifeMonths
    }

    func ageInMonths(asOf now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let purchaseDate, purchaseDate <= now else { return nil }
        return calendar.dateComponents([.month], from: purchaseDate, to: now).month
    }

    func isUnderWarranty(asOf now: Date = Date()) -> Bool {
        guard let warrantyExpiry else { return false }
        return warrantyExpiry > now
    }

    var subtitle: String {
        var parts: [String] = []
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBrand.isEmpty { parts.append(trimmedBrand) }
        if !trimmedModel.isEmpty && trimmedModel != trimmedBrand { parts.append(trimmedModel) }
        if parts.isEmpty { parts.append(category.displayName) }
        return parts.joined(separator: " · ")
    }

    /// Every connector this item speaks, including ones reachable through an
    /// interoperable standard (a USB-C item is reachable from a Thunderbolt port).
    var reachableConnectors: Set<Connector> {
        connectors.reduce(into: Set<Connector>()) { result, connector in
            result.formUnion(connector.interoperable)
        }
    }

    /// Free-text the search index should match against.
    var searchableText: String {
        [name, brand, modelIdentifier, category.displayName, group.displayName,
         location, notes, connectors.map(\.displayName).joined(separator: " ")]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
