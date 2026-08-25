//
//  SetupArchiveTests.swift
//  SetupTests
//
//  Export and import, including the cases that decide whether a backup is
//  trustworthy: does a round trip lose anything, and does importing twice
//  produce two of everything.
//

import Testing
import Foundation
import SwiftData
@testable import Setup

@MainActor
struct SetupArchiveTests {

    private func makeRepository() throws -> GearRepository {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Gear.self, configurations: configuration)
        return GearRepository(context: container.mainContext)
    }

    @Test("A round trip preserves the details that matter")
    func roundTripPreservesFields() throws {
        let repository = try makeRepository()
        let original = Gear(
            name: "MacBook Pro",
            brand: "Apple",
            modelIdentifier: "14-inch",
            category: .laptop,
            condition: .good,
            connectors: [.thunderbolt, .usbC],
            purchaseDate: Fixture.monthsAgo(20),
            purchasePrice: 2399,
            currencyCode: "GBP",
            warrantyExpiry: Fixture.monthsAhead(4),
            location: "Desk",
            notes: "Work machine",
            serialNumber: "ABC123",
            expectedServiceLifeMonths: 96,
            isFavorite: true
        )
        repository.insert(original)

        let data = try repository.exportArchive()
        let archive = try SetupArchive.read(from: data)

        #expect(archive.formatVersion == SetupArchive.currentFormatVersion)
        #expect(archive.items.count == 1)

        let restored = archive.items[0].makeGear()
        #expect(restored.id == original.id)
        #expect(restored.name == "MacBook Pro")
        #expect(restored.category == .laptop)
        #expect(restored.condition == .good)
        #expect(restored.connectors == [.thunderbolt, .usbC])
        #expect(restored.purchasePrice == 2399)
        #expect(restored.currencyCode == "GBP")
        #expect(restored.expectedServiceLifeMonths == 96)
        #expect(restored.isFavorite)
        // A backup that quietly drops a field is not a backup.
        #expect(restored.serialNumber == "ABC123")
    }

    @Test("Links survive a round trip")
    func roundTripPreservesLinks() throws {
        let repository = try makeRepository()
        let laptop = Gear(name: "Laptop", category: .laptop)
        let dock = Gear(name: "Dock", category: .dock)
        repository.insert(laptop)
        repository.insert(dock)
        repository.link(laptop, to: dock)

        let archive = try SetupArchive.read(from: try repository.exportArchive())
        let restoredLaptop = archive.items.first { $0.name == "Laptop" }

        #expect(restoredLaptop?.linkedGearIDs == [dock.id])
    }

    @Test("Importing the same file twice does not duplicate anything")
    func importIsIdempotent() throws {
        let source = try makeRepository()
        source.insert(Gear(name: "Laptop", category: .laptop))
        source.insert(Gear(name: "Dock", category: .dock))
        let archive = try SetupArchive.read(from: try source.exportArchive())

        let destination = try makeRepository()
        let first = destination.importArchive(archive)
        let second = destination.importArchive(archive)

        #expect(first.added == 2)
        #expect(second.added == 0)
        #expect(second.skipped == 2)
        #expect(destination.allGear().count == 2)
    }

    @Test("Importing never overwrites what is already there")
    func importDoesNotOverwrite() throws {
        let source = try makeRepository()
        let laptop = Gear(name: "Laptop", category: .laptop)
        source.insert(laptop)
        let archive = try SetupArchive.read(from: try source.exportArchive())

        let destination = try makeRepository()
        let existing = Gear(name: "My Own Name", category: .laptop)
        existing.id = laptop.id
        destination.insert(existing)

        let outcome = destination.importArchive(archive)

        #expect(outcome.added == 0)
        #expect(destination.allGear().first?.name == "My Own Name")
    }

    @Test("Links pointing outside the imported set are pruned")
    func danglingLinksArePruned() throws {
        let repository = try makeRepository()
        var archive = SetupArchive(formatVersion: 1, exportedAt: Date(), items: [])
        let orphanTarget = UUID()
        let item = Gear(name: "Laptop", category: .laptop)
        item.linkedGearIDs = [orphanTarget]
        archive.items = [SetupArchive.Item(gear: item)]

        repository.importArchive(archive)

        #expect(repository.allGear().first?.linkedGearIDs.isEmpty == true)
    }

    @Test("An unknown category imports as 'other' rather than failing")
    func unknownCategoryImports() throws {
        let repository = try makeRepository()
        let item = SetupArchive.Item(
            id: UUID(), name: "Widget", brand: "", modelIdentifier: "",
            category: "quantumDrive", kind: "device", condition: "excellent",
            connectors: ["usbC", "warpCore"], purchaseDate: nil, purchasePrice: nil,
            currencyCode: nil, releaseYear: nil, warrantyExpiry: nil,
            location: "", notes: "", serialNumber: nil,
            expectedServiceLifeMonths: nil, linkedGearIDs: [], isFavorite: false,
            dateAdded: Date()
        )
        repository.importArchive(
            SetupArchive(formatVersion: 99, exportedAt: Date(), items: [item])
        )

        let imported = repository.allGear().first
        #expect(imported?.category == .other)
        #expect(imported?.connectors == [.usbC])
    }

    @Test("Deleting an item removes every reference to it")
    func deletionUnlinks() throws {
        let repository = try makeRepository()
        let laptop = Gear(name: "Laptop", category: .laptop)
        let dock = Gear(name: "Dock", category: .dock)
        repository.insert(laptop)
        repository.insert(dock)
        repository.link(laptop, to: dock)

        repository.delete(dock)

        #expect(repository.allGear().count == 1)
        #expect(repository.allGear().first?.linkedGearIDs.isEmpty == true)
    }

    @Test("Links are always written on both sides")
    func linksAreSymmetric() throws {
        let repository = try makeRepository()
        let laptop = Gear(name: "Laptop", category: .laptop)
        let dock = Gear(name: "Dock", category: .dock)
        repository.insert(laptop)
        repository.insert(dock)

        repository.link(laptop, to: dock)
        #expect(laptop.linkedGearIDs == [dock.id])
        #expect(dock.linkedGearIDs == [laptop.id])

        repository.unlink(laptop, from: dock)
        #expect(laptop.linkedGearIDs.isEmpty)
        #expect(dock.linkedGearIDs.isEmpty)
    }

    @Test("Replacing an item's links keeps both sides consistent")
    func setLinksIsSymmetric() throws {
        let repository = try makeRepository()
        let laptop = Gear(name: "Laptop", category: .laptop)
        let dock = Gear(name: "Dock", category: .dock)
        let display = Gear(name: "Display", category: .display)
        for item in [laptop, dock, display] { repository.insert(item) }

        repository.setLinks(for: laptop, to: [dock.id])
        #expect(dock.linkedGearIDs == [laptop.id])

        repository.setLinks(for: laptop, to: [display.id])
        #expect(dock.linkedGearIDs.isEmpty, "the removed side must be cleaned up too")
        #expect(display.linkedGearIDs == [laptop.id])
    }

    @Test("The example setup is flagged and removable without touching real items")
    func sampleDataIsSeparable() throws {
        let repository = try makeRepository()
        repository.insertSampleSetup()
        repository.insert(Gear(name: "My Real Laptop", category: .laptop))

        #expect(repository.hasSampleData)
        let total = repository.allGear().count

        repository.removeSampleSetup()

        #expect(!repository.hasSampleData)
        #expect(repository.allGear().count == 1)
        #expect(repository.allGear().first?.name == "My Real Laptop")
        #expect(total > 1)
    }
}
