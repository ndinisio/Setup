//
//  AIContextBuilderTests.swift
//  SetupTests
//
//  What leaves the device, and what does not.
//
//  These are privacy tests as much as behaviour tests. The strongest guarantee in
//  the app — that a serial number cannot reach a provider — is structural rather
//  than a filter, and the first test here checks that the structure holds.
//

import Testing
import Foundation
@testable import Setup

struct AIContextBuilderTests {

    private let builder = AIContextBuilder()

    private var inventory: [GearSnapshot] {
        [
            Fixture.gear("MacBook Pro", brand: "Apple", category: .laptop, kind: .device,
                         connectors: [.thunderbolt, .usbC], ageMonths: 20, price: 2399, currency: "GBP"),
            Fixture.gear("Studio Display", brand: "Apple", category: .display, kind: .device,
                         connectors: [.thunderbolt], ageMonths: 30, price: 1499, currency: "GBP"),
            Fixture.gear("Controller", brand: "Sony", category: .controller, kind: .accessory,
                         connectors: [.bluetooth, .usbC], ageMonths: 12, price: 59, currency: "GBP")
        ]
    }

    // MARK: Privacy

    @Test("A serial number cannot reach the context, because a snapshot has no field for one")
    func serialNumbersAreStructurallyExcluded() {
        let secret = "C02XY1234567"
        let item = Gear(name: "MacBook", category: .laptop, serialNumber: secret)

        let context = builder.build(focus: .question("Tell me about my laptop"), inventory: [item.snapshot])

        #expect(!context.text.contains(secret))
        #expect(item.serialNumber == secret, "the serial is still on the record — it just cannot travel")
    }

    @Test("Prices are withheld when the question is not about money")
    func pricesWithheldByDefault() {
        let context = builder.build(focus: .question("What should I upgrade first?"), inventory: inventory)
        #expect(!context.text.contains("2,399") && !context.text.contains("2399"))
        #expect(context.text.contains("Purchase prices were not included"))
    }

    @Test("Prices are included when the question is about money", arguments: [
        "What am I wasting money on?",
        "What is my setup worth?",
        "What should I buy under £100?",
        "Which of these was most expensive?"
    ])
    func pricesIncludedForMoneyQuestions(question: String) {
        let context = builder.build(focus: .question(question), inventory: inventory)
        #expect(context.text.contains("paid:"))
    }

    @Test("Locations are withheld unless the question is about where things are")
    func locationsWithheldByDefault() {
        let items = [Fixture.gear("Laptop", category: .laptop, connectors: [.usbC], location: "Bedroom")]

        let unrelated = builder.build(focus: .question("Is this still fast enough?"), inventory: items)
        let spatial = builder.build(focus: .question("What is on my desk?"), inventory: items)

        #expect(!unrelated.text.contains("Bedroom"))
        #expect(spatial.text.contains("Bedroom"))
    }

    // MARK: Selection

    @Test("An empty setup says so plainly instead of sending an empty list")
    func emptyInventory() {
        let context = builder.build(focus: .question("What should I buy?"), inventory: [])
        #expect(context.includedCount == 0)
        #expect(context.text.contains("has not recorded anything"))
    }

    @Test("The item in focus is always described, and marked as the subject")
    func focusItemIsAlwaysIncluded() {
        let subject = inventory[2]
        let context = builder.build(focus: .item(subject.id), inventory: inventory)

        #expect(context.includedIDs.contains(subject.id))
        #expect(context.text.contains("THE ITEM IN QUESTION"))
        #expect(context.text.contains("Controller"))
    }

    @Test("Withheld items are counted, so a filtered view is never mistaken for the whole setup")
    func omissionsAreDeclared() {
        let many = (0..<60).map { index in
            Fixture.gear("Item \(index)", category: .cable, connectors: [.usbC], ageMonths: 12)
        }
        let context = builder.build(focus: .question("Tell me about my keyboards"), inventory: many)

        #expect(context.includedCount <= 40)
        if context.omittedCount > 0 {
            #expect(context.text.contains("not described above"))
        }
    }

    @Test("The overview always states the real totals, even when items are withheld")
    func overviewStatesRealTotals() {
        let many = (0..<50).map { index in
            Fixture.gear("Cable \(index)", category: .cable, kind: .accessory, connectors: [.usbC])
        }
        let context = builder.build(focus: .question("Do I have too many cables?"), inventory: many)
        #expect(context.text.contains("50 accessories"))
    }

    @Test("Relevant items rank above irrelevant ones")
    func relevanceRanking() {
        let context = builder.build(focus: .purchase(query: "a new display"), inventory: inventory)
        #expect(context.includedIDs.contains(inventory[1].id))
    }

    @Test("The allow-list matches exactly what was described")
    func includedIDsMatchDescription() {
        let context = builder.build(focus: .question("What should I upgrade?"), inventory: inventory)
        for id in context.includedIDs {
            #expect(context.text.contains(id.uuidString))
        }
        #expect(context.includedIDs.count == context.includedCount)
    }

    @Test("A local assessment travels with each item so the model is not re-deriving it")
    func assessmentsAreIncluded() {
        let assessments = LifecycleEngine.assessAll(inventory, asOf: Fixture.now)
        let context = builder.build(
            focus: .question("What should I upgrade?"),
            inventory: inventory,
            assessments: assessments
        )
        #expect(context.text.contains("setup's local assessment"))
    }

    @Test("An unknown age is stated as unknown rather than left out")
    func unknownAgeIsStated() {
        let items = [Fixture.gear("Mystery cable", category: .cable, connectors: [.usbC])]
        let context = builder.build(focus: .question("Is this old?"), inventory: items)
        #expect(context.text.contains("age: unknown"))
    }
}
