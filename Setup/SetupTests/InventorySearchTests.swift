//
//  InventorySearchTests.swift
//  SetupTests
//

import Testing
import Foundation
@testable import Setup

struct InventorySearchTests {

    private let inventory = [
        Fixture.gear("MacBook Pro", brand: "Apple", model: "MacBook Pro 14-inch",
                     category: .laptop, connectors: [.thunderbolt, .usbC], location: "Desk"),
        Fixture.gear("Studio Display", brand: "Apple", category: .display, connectors: [.thunderbolt]),
        Fixture.gear("Backup Drive", brand: "LaCie", category: .storage,
                     connectors: [.usbA], location: "Drawer", notes: "Time Machine backups"),
        Fixture.gear("Controller", brand: "Sony", category: .controller, connectors: [.bluetooth, .usbC])
    ]

    @Test("An empty query returns everything untouched")
    func emptyQueryReturnsAll() {
        #expect(InventorySearch.results(for: "   ", in: inventory).count == inventory.count)
    }

    @Test("An exact name match ranks above a partial one")
    func exactMatchRanksFirst() {
        let results = InventorySearch.results(for: "controller", in: inventory)
        #expect(results.first?.name == "Controller")
    }

    @Test("Brands are searchable")
    func brandMatches() {
        let results = InventorySearch.results(for: "apple", in: inventory)
        #expect(results.count == 2)
    }

    @Test("Connector names find hardware that never mentions them")
    func connectorMatches() {
        // Neither item is called "Thunderbolt", which is the point.
        let results = InventorySearch.results(for: "thunderbolt", in: inventory)
        #expect(results.count == 2)
        #expect(results.allSatisfy { $0.connectors.contains(.thunderbolt) })
    }

    @Test("Notes are searchable")
    func noteMatches() {
        let results = InventorySearch.results(for: "time machine", in: inventory)
        #expect(results.map(\.name) == ["Backup Drive"])
    }

    @Test("Locations are searchable")
    func locationMatches() {
        let results = InventorySearch.results(for: "drawer", in: inventory)
        #expect(results.map(\.name) == ["Backup Drive"])
    }

    @Test("Categories are searchable")
    func categoryMatches() {
        let results = InventorySearch.results(for: "laptop", in: inventory)
        #expect(results.map(\.name) == ["MacBook Pro"])
    }

    @Test("Adding a word narrows the results rather than widening them")
    func multipleTermsNarrow() {
        let broad = InventorySearch.results(for: "apple", in: inventory)
        let narrow = InventorySearch.results(for: "apple display", in: inventory)
        #expect(broad.count == 2)
        #expect(narrow.map(\.name) == ["Studio Display"])
    }

    @Test("A term matching nothing rules the item out entirely")
    func everyTermMustMatch() {
        #expect(InventorySearch.results(for: "apple giraffe", in: inventory).isEmpty)
    }

    @Test("Search ignores case and accents")
    func caseAndDiacriticInsensitive() {
        #expect(InventorySearch.results(for: "MACBOOK", in: inventory).count == 1)
        #expect(InventorySearch.results(for: "mácbook", in: inventory).count == 1)
    }

    @Test("Hyphenated standards survive normalisation")
    func hyphenatedTermsWork() {
        let results = InventorySearch.results(for: "usb-c", in: inventory)
        #expect(results.count == 2)
    }

    @Test("Nothing matching returns nothing rather than everything")
    func noMatchesReturnsEmpty() {
        #expect(InventorySearch.results(for: "submarine", in: inventory).isEmpty)
    }
}
