//
//  SampleSetup.swift
//  setup
//
//  An optional example setup for a first launch.
//
//  Every item it creates carries `isSample`. That flag is what lets the interface
//  label the example honestly and remove it in one action. Nothing here is ever
//  written into a person's real inventory silently, and a real item never gets
//  the flag — so "remove the example" can never take something the person added.
//

import Foundation

enum SampleSetup {

    static func build(referenceDate: Date = Date(), calendar: Calendar = .current) -> [Gear] {

        func monthsAgo(_ months: Int) -> Date {
            calendar.date(byAdding: .month, value: -months, to: referenceDate) ?? referenceDate
        }
        func monthsAhead(_ months: Int) -> Date {
            calendar.date(byAdding: .month, value: months, to: referenceDate) ?? referenceDate
        }

        let laptop = Gear(
            name: "MacBook Pro 14\"",
            brand: "Apple",
            modelIdentifier: "MacBook Pro 14-inch, M3 Pro",
            category: .laptop,
            condition: .excellent,
            connectors: [.thunderbolt, .usbC, .hdmi, .magSafe, .headphoneJack, .wifi, .bluetooth],
            purchaseDate: monthsAgo(22),
            releaseYear: 2023,
            location: "Desk",
            isSample: true
        )

        let display = Gear(
            name: "Studio Display",
            brand: "Apple",
            modelIdentifier: "Studio Display 27-inch",
            category: .display,
            condition: .excellent,
            connectors: [.thunderbolt, .usbC],
            purchaseDate: monthsAgo(30),
            releaseYear: 2022,
            location: "Desk",
            isSample: true
        )

        let phone = Gear(
            name: "iPhone",
            brand: "Apple",
            modelIdentifier: "iPhone 15 Pro",
            category: .phone,
            condition: .good,
            connectors: [.usbC, .qi, .wifi, .bluetooth],
            purchaseDate: monthsAgo(20),
            releaseYear: 2023,
            isSample: true
        )

        let earbuds = Gear(
            name: "AirPods Pro",
            brand: "Apple",
            modelIdentifier: "AirPods Pro (2nd generation)",
            category: .earbuds,
            condition: .good,
            connectors: [.bluetooth, .usbC, .qi],
            purchaseDate: monthsAgo(34),
            warrantyExpiry: monthsAhead(1),
            isSample: true
        )

        let keyboard = Gear(
            name: "Magic Keyboard",
            brand: "Apple",
            category: .keyboard,
            condition: .excellent,
            connectors: [.bluetooth, .usbC],
            purchaseDate: monthsAgo(30),
            location: "Desk",
            isSample: true
        )

        // Deliberately old and on a legacy standard, so the example setup has
        // something genuine for the lifecycle engine to notice.
        let drive = Gear(
            name: "Backup Drive",
            brand: "LaCie",
            modelIdentifier: "Rugged 2TB",
            category: .storage,
            condition: .fair,
            connectors: [.usbA],
            purchaseDate: monthsAgo(78),
            location: "Drawer",
            notes: "Time Machine backups.",
            isSample: true
        )

        let hub = Gear(
            name: "USB-C Hub",
            brand: "Anker",
            category: .hub,
            condition: .good,
            connectors: [.usbC, .usbA, .hdmi, .ethernet, .sdCard],
            purchaseDate: monthsAgo(40),
            location: "Bag",
            isSample: true
        )

        let charger = Gear(
            name: "70W USB-C Charger",
            brand: "Apple",
            category: .charger,
            condition: .excellent,
            connectors: [.usbC],
            purchaseDate: monthsAgo(22),
            isSample: true
        )

        return [laptop, display, phone, earbuds, keyboard, drive, hub, charger]
    }

    /// Links the example items so the relationship features have something to show.
    /// Called after insertion, because both sides must exist first.
    static func applyRelationships(to items: [Gear]) {
        func item(named name: String) -> Gear? {
            items.first { $0.name == name }
        }
        func link(_ first: Gear?, _ second: Gear?) {
            guard let first, let second, first.id != second.id else { return }
            if !first.linkedGearIDs.contains(second.id) { first.linkedGearIDs.append(second.id) }
            if !second.linkedGearIDs.contains(first.id) { second.linkedGearIDs.append(first.id) }
        }

        let laptop = item(named: "MacBook Pro 14\"")
        link(laptop, item(named: "Studio Display"))
        link(laptop, item(named: "Magic Keyboard"))
        link(laptop, item(named: "AirPods Pro"))
        link(laptop, item(named: "70W USB-C Charger"))
        link(laptop, item(named: "USB-C Hub"))
        link(item(named: "USB-C Hub"), item(named: "Backup Drive"))
        link(item(named: "iPhone"), item(named: "AirPods Pro"))
    }
}
