//
//  CompatibilityEngineTests.swift
//  SetupTests
//

import Testing
import Foundation
@testable import Setup

struct CompatibilityEngineTests {

    // MARK: Pairwise

    @Test("Matching connectors connect")
    func matchingConnectorsConnect() {
        let laptop = Fixture.gear("Laptop", category: .laptop, connectors: [.usbC])
        let hub = Fixture.gear("Hub", category: .hub, connectors: [.usbC])
        #expect(CompatibilityEngine.canConnect(laptop, hub))
    }

    @Test("USB-C and Thunderbolt interoperate in both directions")
    func thunderboltAcceptsUSBC() {
        let laptop = Fixture.gear("Laptop", category: .laptop, connectors: [.thunderbolt])
        let drive = Fixture.gear("Drive", category: .storage, connectors: [.usbC])
        #expect(CompatibilityEngine.canConnect(laptop, drive))
        #expect(CompatibilityEngine.canConnect(drive, laptop))
    }

    @Test("Unrelated standards do not connect")
    func unrelatedStandardsDoNotConnect() {
        let laptop = Fixture.gear("Laptop", category: .laptop, connectors: [.usbC])
        let camera = Fixture.gear("Camera", category: .camera, connectors: [.sdCard])
        #expect(!CompatibilityEngine.canConnect(laptop, camera))
    }

    @Test("SD and microSD are treated as the same family")
    func cardFormatsInteroperate() {
        let reader = Fixture.gear("Reader", category: .adapter, connectors: [.sdCard])
        let camera = Fixture.gear("Camera", category: .camera, connectors: [.microSD])
        #expect(CompatibilityEngine.canConnect(reader, camera))
    }

    @Test("Potential connections exclude the item itself and anything already linked")
    func potentialConnectionsExcludeKnown() {
        let hub = Fixture.gear("Hub", category: .hub, connectors: [.usbC])
        let laptop = Fixture.gear("Laptop", category: .laptop, connectors: [.usbC], linkedTo: [hub.id])
        let drive = Fixture.gear("Drive", category: .storage, connectors: [.usbC])

        let candidates = CompatibilityEngine.potentialConnections(for: laptop, in: [laptop, hub, drive])
        #expect(candidates.map(\.id) == [drive.id])
    }

    // MARK: Orphans

    @Test("A cable that connects to nothing is reported")
    func orphanedCableIsFound() {
        let laptop = Fixture.gear("Laptop", category: .laptop, kind: .device, connectors: [.usbC])
        let vgaCable = Fixture.gear("VGA cable", category: .cable, kind: .accessory, connectors: [.vga])

        let findings = CompatibilityEngine.orphaned(in: [laptop, vgaCable])
        #expect(findings.count == 1)
        #expect(findings.first?.gearIDs == [vgaCable.id])
    }

    @Test("A cable that does connect is not reported")
    func connectedCableIsNotOrphaned() {
        let laptop = Fixture.gear("Laptop", category: .laptop, kind: .device, connectors: [.usbC])
        let cable = Fixture.gear("USB-C cable", category: .cable, kind: .accessory, connectors: [.usbC])
        #expect(CompatibilityEngine.orphaned(in: [laptop, cable]).isEmpty)
    }

    @Test("Wireless-only accessories are never called orphans")
    func wirelessAccessoriesAreNotOrphans() {
        let laptop = Fixture.gear("Laptop", category: .laptop, kind: .device, connectors: [.usbC])
        let mouse = Fixture.gear("Mouse", category: .mouse, kind: .accessory, connectors: [.bluetooth])
        #expect(CompatibilityEngine.orphaned(in: [laptop, mouse]).isEmpty)
    }

    // MARK: Power

    @Test("A battery device with nothing to charge it is reported")
    func unpoweredDeviceIsFound() {
        let phone = Fixture.gear("Phone", category: .phone, kind: .device, connectors: [.usbC])
        let findings = CompatibilityEngine.unpowered(in: [phone])
        #expect(findings.count == 1)
        #expect(findings.first?.gearIDs == [phone.id])
    }

    @Test("Any matching power source satisfies the check")
    func chargerSatisfiesPowerCheck() {
        let phone = Fixture.gear("Phone", category: .phone, kind: .device, connectors: [.usbC])
        let charger = Fixture.gear("Charger", category: .charger, kind: .accessory, connectors: [.usbC])
        #expect(CompatibilityEngine.unpowered(in: [phone, charger]).isEmpty)
    }

    @Test("Items that do not depend on a battery are not checked for power")
    func mainsDevicesAreNotFlagged() {
        let display = Fixture.gear("Display", category: .display, kind: .device, connectors: [.hdmi, .usbC])
        #expect(CompatibilityEngine.unpowered(in: [display]).isEmpty)
    }

    // MARK: Redundancy

    @Test("Owning a sensible number of cables is not flagged")
    func sensibleDuplicatesAreQuiet() {
        let cables = (0..<4).map { Fixture.gear("Cable \($0)", category: .cable, connectors: [.usbC]) }
        #expect(CompatibilityEngine.redundancies(in: cables).isEmpty)
    }

    @Test("An unusual number of the same thing is flagged")
    func unusualDuplicatesAreFlagged() {
        let cables = (0..<10).map { Fixture.gear("Cable \($0)", category: .cable, connectors: [.usbC]) }
        let findings = CompatibilityEngine.redundancies(in: cables)
        #expect(findings.count == 1)
        #expect(findings.first?.gearIDs.count == 10)
    }

    @Test("Thresholds are tighter for large items than for cables")
    func thresholdsVaryByCategory() {
        let laptops = (0..<3).map { Fixture.gear("Laptop \($0)", category: .laptop) }
        let cables = (0..<3).map { Fixture.gear("Cable \($0)", category: .cable) }
        #expect(!CompatibilityEngine.redundancies(in: laptops).isEmpty)
        #expect(CompatibilityEngine.redundancies(in: cables).isEmpty)
    }

    // MARK: Coverage

    @Test("Coverage needs at least two wired items to mean anything")
    func coverageNeedsTwoItems() {
        let single = [Fixture.gear("Laptop", category: .laptop, connectors: [.usbC])]
        #expect(CompatibilityEngine.coverage(in: single) == nil)
    }

    @Test("A fully connected setup reports full coverage")
    func fullCoverage() {
        let items = [
            Fixture.gear("Laptop", category: .laptop, connectors: [.usbC]),
            Fixture.gear("Hub", category: .hub, connectors: [.usbC])
        ]
        #expect(CompatibilityEngine.coverage(in: items) == 1.0)
    }
}
