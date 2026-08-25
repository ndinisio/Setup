//
//  Gear.swift
//  setup
//
//  One record for everything the user owns. Devices and accessories differ in how
//  the app *talks* about them, not in how they're stored, which keeps queries,
//  search, relationships and export uniform.
//

import Foundation
import SwiftData

@Model
final class Gear {

    // MARK: Identity

    var id: UUID = UUID()
    var name: String = ""
    var brand: String = ""
    var modelIdentifier: String = ""

    // MARK: Classification
    //
    // Enums are persisted as raw strings rather than as enum values. This costs a
    // computed accessor and buys migration safety: a record written by a future
    // build that knows a category this build doesn't will decode as `.other`
    // instead of failing to load the store.

    var categoryRaw: String = GearCategory.other.rawValue
    var kindRaw: String = GearKind.device.rawValue
    var conditionRaw: String = GearCondition.excellent.rawValue
    var connectorsRaw: [String] = []

    // MARK: Ownership

    var purchaseDate: Date?
    var purchasePrice: Double?
    var currencyCode: String?
    var releaseYear: Int?
    var warrantyExpiry: Date?
    var location: String = ""
    var notes: String = ""

    /// Private by design: never enters a `GearSnapshot`, so it can't reach a
    /// model provider even by accident. See `GearSnapshot`.
    var serialNumber: String?

    // MARK: Owner's expectations

    /// How long *this* owner expects to keep *this* item, when they've said.
    /// Overrides the category default in every lifecycle calculation.
    var expectedServiceLifeMonths: Int?

    /// Set when the category default is wrong for a specific item — a laptop
    /// that never leaves a desk, a keyboard that runs on a cable.
    var batteryDependentOverride: Bool?

    // MARK: Relationships
    //
    // Stored as identifiers rather than as a SwiftData many-to-many relationship.
    // The graph here is small, symmetric and self-referencing; explicit ids keep
    // export, import and undo trivial to reason about. `GearRepository` is the
    // only thing allowed to write them, and it always writes both sides.

    var linkedGearIDs: [UUID] = []

    // MARK: State

    var isFavorite: Bool = false
    var dateAdded: Date = Date()
    var lastReviewed: Date?

    /// Marks the optional first-run example set so it can be identified in the
    /// interface and removed in one action. Real items are never flagged.
    var isSample: Bool = false

    @Attribute(.externalStorage) var imageData: Data?

    // MARK: Cached intelligence
    //
    // The last insight a model produced for this item, kept so the detail screen
    // has something to show instantly and offline. Never used as an input to
    // anything — it is presentation, not data.

    var cachedInsight: String?
    var cachedInsightDate: Date?

    init(
        name: String,
        brand: String = "",
        modelIdentifier: String = "",
        category: GearCategory = .other,
        kind: GearKind? = nil,
        condition: GearCondition = .excellent,
        connectors: [Connector] = [],
        purchaseDate: Date? = nil,
        purchasePrice: Double? = nil,
        currencyCode: String? = nil,
        releaseYear: Int? = nil,
        warrantyExpiry: Date? = nil,
        location: String = "",
        notes: String = "",
        serialNumber: String? = nil,
        expectedServiceLifeMonths: Int? = nil,
        isFavorite: Bool = false,
        isSample: Bool = false
    ) {
        self.id = UUID()
        self.name = name
        self.brand = brand
        self.modelIdentifier = modelIdentifier
        self.categoryRaw = category.rawValue
        self.kindRaw = (kind ?? category.defaultKind).rawValue
        self.conditionRaw = condition.rawValue
        self.connectorsRaw = connectors.map(\.rawValue)
        self.purchaseDate = purchaseDate
        self.purchasePrice = purchasePrice
        self.currencyCode = currencyCode
        self.releaseYear = releaseYear
        self.warrantyExpiry = warrantyExpiry
        self.location = location
        self.notes = notes
        self.serialNumber = serialNumber
        self.expectedServiceLifeMonths = expectedServiceLifeMonths
        self.isFavorite = isFavorite
        self.isSample = isSample
        self.dateAdded = Date()
        self.linkedGearIDs = []
    }
}

// MARK: - Typed accessors

extension Gear {

    var category: GearCategory {
        get { GearCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var kind: GearKind {
        get { GearKind(rawValue: kindRaw) ?? .device }
        set { kindRaw = newValue.rawValue }
    }

    var condition: GearCondition {
        get { GearCondition(rawValue: conditionRaw) ?? .excellent }
        set { conditionRaw = newValue.rawValue }
    }

    var connectors: [Connector] {
        get { connectorsRaw.compactMap(Connector.init(rawValue:)) }
        set { connectorsRaw = newValue.map(\.rawValue) }
    }

    var group: CategoryGroup { category.group }

    /// What to show when the user hasn't given the item a name of its own.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let fallback = [brand, modelIdentifier]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return fallback.isEmpty ? category.displayName : fallback
    }

    /// The quiet line under the name: "Apple · MacBook Pro 14-inch · 2023".
    var subtitle: String {
        var parts: [String] = []
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBrand.isEmpty { parts.append(trimmedBrand) }
        if !trimmedModel.isEmpty && trimmedModel != trimmedBrand { parts.append(trimmedModel) }
        if parts.isEmpty { parts.append(category.displayName) }
        return parts.joined(separator: " · ")
    }

    var isBatteryDependent: Bool {
        batteryDependentOverride ?? category.isBatteryDependent
    }

    /// The service life this item should actually be judged against.
    var effectiveServiceLifeMonths: Int {
        expectedServiceLifeMonths ?? category.typicalServiceLifeMonths
    }

    /// Months owned, measured from the purchase date. `nil` when unknown — and an
    /// unknown age is treated as unknown everywhere, never as zero.
    func ageInMonths(asOf now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let purchaseDate, purchaseDate <= now else { return nil }
        return calendar.dateComponents([.month], from: purchaseDate, to: now).month
    }

    var isUnderWarranty: Bool {
        guard let warrantyExpiry else { return false }
        return warrantyExpiry > Date()
    }
}

// MARK: - Snapshot

extension Gear {

    /// An immutable, `Sendable` copy for the intelligence engines and the AI
    /// context builder.
    ///
    /// `serialNumber` has no counterpart here. That is the whole point: code that
    /// leaves the main actor physically cannot carry a serial number with it, so
    /// no future change to the context builder can start leaking one.
    var snapshot: GearSnapshot {
        GearSnapshot(
            id: id,
            name: displayName,
            brand: brand,
            modelIdentifier: modelIdentifier,
            category: category,
            kind: kind,
            condition: condition,
            connectors: connectors,
            purchaseDate: purchaseDate,
            purchasePrice: purchasePrice,
            currencyCode: currencyCode,
            releaseYear: releaseYear,
            warrantyExpiry: warrantyExpiry,
            location: location,
            notes: notes,
            expectedServiceLifeMonths: expectedServiceLifeMonths,
            batteryDependentOverride: batteryDependentOverride,
            linkedGearIDs: linkedGearIDs,
            isFavorite: isFavorite,
            dateAdded: dateAdded,
            isSample: isSample
        )
    }
}
