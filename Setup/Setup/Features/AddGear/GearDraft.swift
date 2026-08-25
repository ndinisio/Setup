//
//  GearDraft.swift
//  setup
//
//  The editable form of an item.
//
//  Editing works on a draft rather than on the stored object, so cancelling a
//  sheet actually cancels: nothing is written until Save. With SwiftData's
//  autosave, binding a form straight to the model would persist every keystroke
//  and make Cancel a lie.
//

import Foundation

struct GearDraft {

    var name = ""
    var brand = ""
    var modelIdentifier = ""
    var category: GearCategory = .other
    var kind: GearKind = .device
    var condition: GearCondition = .excellent
    var connectors: Set<Connector> = []

    var hasPurchaseDate = false
    var purchaseDate = Date()
    var priceText = ""
    var currencyCode = SetupFormat.defaultCurrencyCode

    var hasWarranty = false
    var warrantyExpiry = Date()

    var location = ""
    var notes = ""
    var serialNumber = ""

    var usesCustomServiceLife = false
    var serviceLifeYears = 5

    var imageData: Data?
    var isFavorite = false

    /// True once the person has set the kind themselves, after which changing the
    /// category stops moving it for them.
    private(set) var kindWasChosenManually = false

    // MARK: Lifecycle

    init() {}

    init(gear: Gear) {
        name = gear.name
        brand = gear.brand
        modelIdentifier = gear.modelIdentifier
        category = gear.category
        kind = gear.kind
        kindWasChosenManually = true
        condition = gear.condition
        connectors = Set(gear.connectors)

        hasPurchaseDate = gear.purchaseDate != nil
        purchaseDate = gear.purchaseDate ?? Date()
        priceText = gear.purchasePrice.map { String(format: "%.2f", $0) } ?? ""
        currencyCode = gear.currencyCode ?? SetupFormat.defaultCurrencyCode

        hasWarranty = gear.warrantyExpiry != nil
        warrantyExpiry = gear.warrantyExpiry ?? Date()

        location = gear.location
        notes = gear.notes
        serialNumber = gear.serialNumber ?? ""

        usesCustomServiceLife = gear.expectedServiceLifeMonths != nil
        serviceLifeYears = max((gear.expectedServiceLifeMonths ?? gear.category.typicalServiceLifeMonths) / 12, 1)

        imageData = gear.imageData
        isFavorite = gear.isFavorite
    }

    // MARK: Editing

    /// Changing the category moves the kind and offers that category's usual
    /// connectors — until the person overrides either, at which point their
    /// choice stands.
    mutating func setCategory(_ newValue: GearCategory) {
        let previousSuggestions = Set(category.suggestedConnectors)
        category = newValue

        if !kindWasChosenManually {
            kind = newValue.defaultKind
        }
        if connectors.isEmpty || connectors == previousSuggestions {
            connectors = Set(newValue.suggestedConnectors)
        }
        if !usesCustomServiceLife {
            serviceLifeYears = max(newValue.typicalServiceLifeMonths / 12, 1)
        }
    }

    mutating func setKind(_ newValue: GearKind) {
        kind = newValue
        kindWasChosenManually = true
    }

    /// Applies an AI suggestion. Only fills fields the person has left empty, so a
    /// lookup can never overwrite something they typed themselves.
    mutating func apply(_ identification: ProductIdentification) {
        if name.trimmed.isEmpty { name = identification.name }
        if brand.trimmed.isEmpty { brand = identification.brand }
        if modelIdentifier.trimmed.isEmpty { modelIdentifier = identification.modelIdentifier }
        if category == .other, identification.category != .other {
            setCategory(identification.category)
        }
        if connectors.isEmpty, !identification.connectors.isEmpty {
            connectors = Set(identification.connectors)
        }
    }

    // MARK: Validation

    var trimmedName: String { name.trimmed }

    /// A name is the only thing setup insists on. Everything else can be added later,
    /// and demanding it up front would make adding something a chore.
    var isValid: Bool { !trimmedName.isEmpty }

    var price: Double? {
        let normalised = priceText
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        guard !normalised.isEmpty, let value = Double(normalised), value >= 0 else { return nil }
        return value
    }

    // MARK: Writing

    func makeGear() -> Gear {
        let gear = Gear(name: trimmedName, category: category, kind: kind)
        apply(to: gear)
        return gear
    }

    func apply(to gear: Gear) {
        gear.name = trimmedName
        gear.brand = brand.trimmed
        gear.modelIdentifier = modelIdentifier.trimmed
        gear.category = category
        gear.kind = kind
        gear.condition = condition
        gear.connectors = connectors.sorted { $0.displayName < $1.displayName }

        gear.purchaseDate = hasPurchaseDate ? purchaseDate : nil
        gear.purchasePrice = price
        gear.currencyCode = price == nil ? nil : currencyCode
        gear.warrantyExpiry = hasWarranty ? warrantyExpiry : nil

        gear.location = location.trimmed
        gear.notes = notes.trimmed
        gear.serialNumber = serialNumber.trimmed.isEmpty ? nil : serialNumber.trimmed

        gear.expectedServiceLifeMonths = usesCustomServiceLife ? serviceLifeYears * 12 : nil
        gear.imageData = imageData
        gear.isFavorite = isFavorite
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
