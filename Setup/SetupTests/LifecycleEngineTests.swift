//
//  LifecycleEngineTests.swift
//  SetupTests
//
//  The engine's job is to be defensible, so these tests check the reasoning as
//  well as the verdict — that a status is reached for the stated reason, and that
//  the app never claims more certainty than it has.
//

import Testing
import Foundation
@testable import Setup

struct LifecycleEngineTests {

    // MARK: Age

    @Test("A nearly-new laptop is excellent")
    func newLaptopIsExcellent() {
        let laptop = Fixture.gear("MacBook", category: .laptop, connectors: [.usbC, .thunderbolt], ageMonths: 3)
        let result = LifecycleEngine.assess(laptop, asOf: Fixture.now)
        #expect(result.status == .excellent)
        #expect(result.reasons.contains { $0.id == "age" })
    }

    @Test("A laptop past its service life is not excellent")
    func oldLaptopIsFlagged() {
        let laptop = Fixture.gear("Old MacBook", category: .laptop, connectors: [.usbC], ageMonths: 96)
        let result = LifecycleEngine.assess(laptop, asOf: Fixture.now)
        #expect(result.status >= .replacementConsideration)
    }

    @Test("Age is judged against the category, not a fixed number of years")
    func ageIsRelativeToCategory() {
        // Four years is most of a phone's usual life and a fraction of a display's.
        let phone = Fixture.gear("Phone", category: .phone, ageMonths: 48)
        let display = Fixture.gear("Display", category: .display, ageMonths: 48)

        let phoneResult = LifecycleEngine.assess(phone, asOf: Fixture.now)
        let displayResult = LifecycleEngine.assess(display, asOf: Fixture.now)

        #expect(phoneResult.status > displayResult.status)
    }

    @Test("The owner's own service life overrides the category default")
    func ownerServiceLifeWins() {
        let stated = Fixture.gear("Phone", category: .phone, ageMonths: 48, serviceLifeMonths: 120)
        let defaulted = Fixture.gear("Phone", category: .phone, ageMonths: 48)

        let statedResult = LifecycleEngine.assess(stated, asOf: Fixture.now)
        let defaultedResult = LifecycleEngine.assess(defaulted, asOf: Fixture.now)

        #expect(statedResult.status < defaultedResult.status)
    }

    // MARK: Condition

    @Test("Poor condition outranks a young age")
    func poorConditionOverridesAge() {
        let broken = Fixture.gear("New but broken", category: .laptop, condition: .poor, ageMonths: 2)
        let result = LifecycleEngine.assess(broken, asOf: Fixture.now)
        #expect(result.status >= .replacementConsideration)
        #expect(result.reasons.contains { $0.id == "condition" })
    }

    @Test("Fair condition is never reported as excellent")
    func fairConditionIsNeverExcellent() {
        let worn = Fixture.gear("Worn", category: .display, condition: .fair, ageMonths: 1)
        let result = LifecycleEngine.assess(worn, asOf: Fixture.now)
        #expect(result.status >= .monitor)
    }

    // MARK: Unknown age

    @Test("An unknown purchase date produces no forecast and says why")
    func unknownAgeIsHonest() {
        let unknown = Fixture.gear("Mystery cable", category: .cable)
        let result = LifecycleEngine.assess(unknown, asOf: Fixture.now)

        #expect(result.ageDescription == nil)
        #expect(result.reassessFrom == nil)
        #expect(result.reassessTo == nil)
        #expect(result.reasons.contains { $0.id == "age-unknown" })
        #expect(result.confidence == .low)
    }

    @Test("Recording more detail raises confidence")
    func moreDetailRaisesConfidence() {
        let sparse = Fixture.gear("Sparse", category: .laptop)
        let detailed = Fixture.gear(
            "Detailed", category: .laptop,
            connectors: [.usbC], ageMonths: 12,
            warrantyMonthsAhead: 6, serviceLifeMonths: 72
        )

        let sparseResult = LifecycleEngine.assess(sparse, asOf: Fixture.now)
        let detailedResult = LifecycleEngine.assess(detailed, asOf: Fixture.now)

        #expect(sparseResult.confidence == .low)
        #expect(detailedResult.confidence == .high)
    }

    // MARK: Signals

    @Test("Battery dependence only counts once an item is well into its life")
    func batteryMattersLater() {
        let young = Fixture.gear("New earbuds", category: .earbuds, ageMonths: 3)
        let old = Fixture.gear("Old earbuds", category: .earbuds, ageMonths: 30)

        #expect(!LifecycleEngine.assess(young, asOf: Fixture.now).reasons.contains { $0.id == "battery" })
        #expect(LifecycleEngine.assess(old, asOf: Fixture.now).reasons.contains { $0.id == "battery" })
    }

    @Test("An entirely legacy connector set is mentioned")
    func legacyConnectorsAreNoted() {
        let old = Fixture.gear("Old drive", category: .storage, connectors: [.microUSB], ageMonths: 24)
        let result = LifecycleEngine.assess(old, asOf: Fixture.now)
        #expect(result.reasons.contains { $0.id == "connectors" })
    }

    @Test("Being under warranty is recorded as reassurance")
    func warrantyIsNoted() {
        let covered = Fixture.gear("Covered", category: .laptop, ageMonths: 6, warrantyMonthsAhead: 12)
        let result = LifecycleEngine.assess(covered, asOf: Fixture.now)
        #expect(result.reasons.contains { $0.id == "warranty" })
    }

    // MARK: Wording

    @Test("No headline predicts a failure")
    func headlinesAreHedged() {
        // These are estimates, and no wording in the interface may read as though
        // they are measurements of the future.
        let forbidden = ["will fail", "must replace", "replace now", "expires", "guaranteed"]
        let cases = [
            Fixture.gear("New", category: .laptop, ageMonths: 1),
            Fixture.gear("Middle-aged", category: .laptop, ageMonths: 40),
            Fixture.gear("Old", category: .laptop, ageMonths: 110),
            Fixture.gear("Worn out", category: .phone, condition: .poor, ageMonths: 60),
            Fixture.gear("Unknown", category: .cable)
        ]
        for item in cases {
            let headline = LifecycleEngine.assess(item, asOf: Fixture.now).headline.lowercased()
            #expect(!forbidden.contains { headline.contains($0) }, "headline was: \(headline)")
        }
    }

    @Test("The banding is not degenerate — every status is reachable")
    func everyStatusIsReachable() {
        // A laptop of varying age alone should move through all five bands. If a
        // band becomes unreachable, the extra statuses are lying to the user about
        // how much detail the assessment carries.
        let ages = [3, 36, 48, 60, 90]
        let reached = ages.map { months in
            LifecycleEngine.assess(
                Fixture.gear("Laptop", category: .laptop, ageMonths: months),
                asOf: Fixture.now
            ).status
        }
        #expect(Set(reached).count == LifecycleStatus.allCases.count, "reached: \(reached)")
    }

    @Test("An assessment always explains itself")
    func assessmentsAlwaysHaveReasons() {
        for category in GearCategory.allCases {
            let item = Fixture.gear("Item", category: category, ageMonths: 20)
            let result = LifecycleEngine.assess(item, asOf: Fixture.now)
            #expect(!result.reasons.isEmpty, "\(category.rawValue) produced no reasons")
            #expect(!result.headline.isEmpty)
        }
    }

    @Test("A whole inventory assesses in one pass")
    func assessAllCoversEverything() {
        let inventory = [
            Fixture.gear("A", category: .laptop, ageMonths: 6),
            Fixture.gear("B", category: .cable, ageMonths: 60),
            Fixture.gear("C", category: .phone)
        ]
        let results = LifecycleEngine.assessAll(inventory, asOf: Fixture.now)
        #expect(results.count == 3)
        #expect(inventory.allSatisfy { results[$0.id] != nil })
    }

    @Test("Age formatting reads naturally")
    func ageFormatting() {
        #expect(LifecycleEngine.formattedAge(months: 0) == "Less than a month")
        #expect(LifecycleEngine.formattedAge(months: 5) == "5 mo")
        #expect(LifecycleEngine.formattedAge(months: 24) == "2 yr")
        #expect(LifecycleEngine.formattedAge(months: 22) == "1 yr 10 mo")
    }
}
