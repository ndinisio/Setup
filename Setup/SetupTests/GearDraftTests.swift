//
//  GearDraftTests.swift
//  SetupTests
//
//  The add and edit form, and the one rule that matters most about it: an AI
//  suggestion can never overwrite something a person typed.
//

import Testing
import Foundation
@testable import Setup

struct GearDraftTests {

    @Test("A name is the only thing required")
    func onlyNameIsRequired() {
        var draft = GearDraft()
        #expect(!draft.isValid)

        draft.name = "   "
        #expect(!draft.isValid, "whitespace is not a name")

        draft.name = "MacBook"
        #expect(draft.isValid)
    }

    @Test("Choosing a category sets the type and offers its usual connectors")
    func categorySetsSensibleDefaults() {
        var draft = GearDraft()
        draft.setCategory(.laptop)

        #expect(draft.kind == .device)
        #expect(draft.connectors == Set(GearCategory.laptop.suggestedConnectors))
        #expect(draft.serviceLifeYears == GearCategory.laptop.typicalServiceLifeMonths / 12)
    }

    @Test("Once the type is chosen by hand, the category stops moving it")
    func manualKindIsRespected() {
        var draft = GearDraft()
        draft.setCategory(.laptop)
        #expect(draft.kind == .device)

        draft.setKind(.accessory)
        draft.setCategory(.phone)

        #expect(draft.kind == .accessory, "the person's own choice must survive a category change")
    }

    @Test("Connectors the person chose are not replaced by a category change")
    func chosenConnectorsSurvive() {
        var draft = GearDraft()
        draft.setCategory(.laptop)
        draft.connectors = [.vga]
        draft.setCategory(.desktop)

        #expect(draft.connectors == [.vga])
    }

    @Test("An AI suggestion fills only the blanks")
    func suggestionsNeverOverwrite() {
        var draft = GearDraft()
        draft.name = "My Work Laptop"
        draft.brand = "Apple"

        draft.apply(ProductIdentification(
            name: "MacBook Pro 14-inch",
            brand: "Apple Inc.",
            modelIdentifier: "MacBook Pro (M3 Pro, 2023)",
            category: .laptop,
            connectors: [.thunderbolt, .usbC],
            releaseYear: 2023,
            confidence: .high,
            caveat: "Check the exact configuration."
        ))

        #expect(draft.name == "My Work Laptop", "what the person typed wins")
        #expect(draft.brand == "Apple", "what the person typed wins")
        #expect(draft.modelIdentifier == "MacBook Pro (M3 Pro, 2023)", "an empty field gets filled")
        #expect(draft.category == .laptop)
        #expect(draft.connectors == [.thunderbolt, .usbC])
    }

    @Test("Prices are parsed leniently and rejected cleanly")
    func priceParsing() {
        var draft = GearDraft()

        draft.priceText = "2399.50"
        #expect(draft.price == 2399.50)

        draft.priceText = "2399,50"
        #expect(draft.price == 2399.50, "a comma decimal separator should work")

        draft.priceText = ""
        #expect(draft.price == nil)

        draft.priceText = "free"
        #expect(draft.price == nil)

        draft.priceText = "-5"
        #expect(draft.price == nil, "a negative price is not a price")
    }

    @Test("Optional dates are only written when the person said they knew them")
    func optionalDatesAreOptional() {
        var draft = GearDraft()
        draft.name = "Laptop"
        draft.hasPurchaseDate = false
        draft.hasWarranty = false

        let gear = draft.makeGear()
        #expect(gear.purchaseDate == nil)
        #expect(gear.warrantyExpiry == nil)
    }

    @Test("Editing an existing item round-trips its values")
    func editingRoundTrips() {
        let original = Gear(
            name: "MacBook",
            brand: "Apple",
            category: .laptop,
            condition: .good,
            connectors: [.usbC],
            purchaseDate: Fixture.monthsAgo(12),
            purchasePrice: 1999,
            currencyCode: "GBP",
            location: "Desk",
            serialNumber: "ABC123",
            expectedServiceLifeMonths: 96
        )

        var draft = GearDraft(gear: original)
        #expect(draft.name == "MacBook")
        #expect(draft.condition == .good)
        #expect(draft.price == 1999)
        #expect(draft.usesCustomServiceLife)
        #expect(draft.serviceLifeYears == 8)
        #expect(draft.serialNumber == "ABC123")

        draft.name = "  MacBook Pro  "
        draft.apply(to: original)
        #expect(original.name == "MacBook Pro", "names are trimmed on save")
    }

    @Test("An empty serial number is stored as absent, not as an empty string")
    func emptySerialIsNil() {
        var draft = GearDraft()
        draft.name = "Laptop"
        draft.serialNumber = "   "
        #expect(draft.makeGear().serialNumber == nil)
    }
}
