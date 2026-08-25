//
//  SetupArchive.swift
//  setup
//
//  Export and import, as plain JSON.
//
//  A person's inventory is theirs, and it should be possible to take it out of
//  this app and read it without this app. The format is versioned so a future
//  build can still open a file written today, and importing never overwrites —
//  it merges by id and skips anything already present, so importing the same file
//  twice does not produce two of everything.
//
//  Exports include serial numbers, because a backup that quietly drops fields is
//  not a backup. The interface says so where the export button is.
//

import Foundation
// The archive itself is pure Foundation, but the `GearRepository` extension at
// the bottom of this file inserts into a `ModelContext`. Calling a member
// requires importing the module that defines it, even when the value was handed
// to us from elsewhere.
import SwiftData

struct SetupArchive: Codable {

    static let currentFormatVersion = 1

    var formatVersion: Int
    var exportedAt: Date
    var items: [Item]

    struct Item: Codable {
        var id: UUID
        var name: String
        var brand: String
        var modelIdentifier: String
        var category: String
        var kind: String
        var condition: String
        var connectors: [String]
        var purchaseDate: Date?
        var purchasePrice: Double?
        var currencyCode: String?
        var releaseYear: Int?
        var warrantyExpiry: Date?
        var location: String
        var notes: String
        var serialNumber: String?
        var expectedServiceLifeMonths: Int?
        var linkedGearIDs: [UUID]
        var isFavorite: Bool
        var dateAdded: Date
    }

    // MARK: Encoding

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func make(from gear: [Gear]) -> SetupArchive {
        SetupArchive(
            formatVersion: currentFormatVersion,
            exportedAt: Date(),
            // A closure rather than `Item.init(gear:)`: an unapplied initialiser
            // reference is converted to a nonisolated function type, and reading
            // a `Gear` is main-actor work. A closure inherits the caller's
            // isolation instead.
            items: gear.map { Item(gear: $0) }
        )
    }

    func data() throws -> Data {
        try Self.encoder().encode(self)
    }

    static func read(from data: Data) throws -> SetupArchive {
        try decoder().decode(SetupArchive.self, from: data)
    }
}

// MARK: - Conversion

extension SetupArchive.Item {

    init(gear: Gear) {
        id = gear.id
        name = gear.name
        brand = gear.brand
        modelIdentifier = gear.modelIdentifier
        category = gear.categoryRaw
        kind = gear.kindRaw
        condition = gear.conditionRaw
        connectors = gear.connectorsRaw
        purchaseDate = gear.purchaseDate
        purchasePrice = gear.purchasePrice
        currencyCode = gear.currencyCode
        releaseYear = gear.releaseYear
        warrantyExpiry = gear.warrantyExpiry
        location = gear.location
        notes = gear.notes
        serialNumber = gear.serialNumber
        expectedServiceLifeMonths = gear.expectedServiceLifeMonths
        linkedGearIDs = gear.linkedGearIDs
        isFavorite = gear.isFavorite
        dateAdded = gear.dateAdded
    }

    /// Builds a `Gear` from an archived record.
    ///
    /// Unknown category, kind, condition and connector strings fall back rather
    /// than failing: a file written by a newer build should still import, minus
    /// the parts this build doesn't understand.
    func makeGear() -> Gear {
        let gear = Gear(
            name: name,
            brand: brand,
            modelIdentifier: modelIdentifier,
            category: GearCategory(rawValue: category) ?? .other,
            kind: GearKind(rawValue: kind) ?? .device,
            condition: GearCondition(rawValue: condition) ?? .excellent,
            connectors: connectors.compactMap(Connector.init(rawValue:)),
            purchaseDate: purchaseDate,
            purchasePrice: purchasePrice,
            currencyCode: currencyCode,
            releaseYear: releaseYear,
            warrantyExpiry: warrantyExpiry,
            location: location,
            notes: notes,
            serialNumber: serialNumber,
            expectedServiceLifeMonths: expectedServiceLifeMonths,
            isFavorite: isFavorite
        )
        // Identity and links are preserved so an exported setup imports with its
        // relationships intact rather than as a pile of unconnected items.
        gear.id = id
        gear.linkedGearIDs = linkedGearIDs
        gear.dateAdded = dateAdded
        return gear
    }
}

// MARK: - Import

struct ImportOutcome {
    var added: Int
    var skipped: Int

    var summary: String {
        switch (added, skipped) {
        case (0, 0): String(localized: "That file contained nothing to import.")
        case (let added, 0): "Added \(added) \(added == 1 ? "item" : "items")."
        case (0, let skipped): "Everything in that file is already in your setup (\(skipped) \(skipped == 1 ? "item" : "items"))."
        case (let added, let skipped): "Added \(added), skipped \(skipped) already in your setup."
        }
    }
}

extension GearRepository {

    func exportArchive() throws -> Data {
        try SetupArchive.make(from: allGear()).data()
    }

    /// Merges by id. Never overwrites, never duplicates.
    @discardableResult
    func importArchive(_ archive: SetupArchive) -> ImportOutcome {
        let existing = Set(allGear().map(\.id))
        var added = 0
        var skipped = 0

        for item in archive.items {
            guard !existing.contains(item.id) else {
                skipped += 1
                continue
            }
            context.insert(item.makeGear())
            added += 1
        }
        save()

        // Links pointing at items that weren't in the file are pruned, so an
        // import can't leave dangling references behind.
        let known = Set(allGear().map(\.id))
        for gear in allGear() {
            let cleaned = gear.linkedGearIDs.filter { known.contains($0) && $0 != gear.id }
            if cleaned.count != gear.linkedGearIDs.count {
                gear.linkedGearIDs = cleaned
            }
        }
        save()

        return ImportOutcome(added: added, skipped: skipped)
    }

    func deleteEverything() {
        delete(allGear())
    }
}
