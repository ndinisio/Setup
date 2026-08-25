//
//  SetupHealthEngineTests.swift
//  SetupTests
//

import Testing
import Foundation
@testable import Setup

struct SetupHealthEngineTests {

    @Test("An empty setup produces no dimensions rather than five neutral ones")
    func emptySetupIsEmpty() {
        let health = SetupHealthEngine.evaluate([], asOf: Fixture.now)
        #expect(health.dimensions.isEmpty)
        #expect(health.deviceCount == 0)
    }

    @Test("A populated setup reports all five dimensions with a reason each")
    func allDimensionsReported() {
        let inventory = [
            Fixture.gear("Laptop", category: .laptop, kind: .device, connectors: [.usbC], ageMonths: 6),
            Fixture.gear("Charger", category: .charger, kind: .accessory, connectors: [.usbC], ageMonths: 6)
        ]
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)

        #expect(health.dimensions.count == HealthDimension.Axis.allCases.count)
        #expect(health.dimensions.allSatisfy { !$0.reason.isEmpty })
    }

    @Test("Devices and accessories are counted separately")
    func countsAreSplit() {
        let inventory = [
            Fixture.gear("Laptop", category: .laptop, kind: .device),
            Fixture.gear("Phone", category: .phone, kind: .device),
            Fixture.gear("Cable", category: .cable, kind: .accessory)
        ]
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)
        #expect(health.deviceCount == 2)
        #expect(health.accessoryCount == 1)
    }

    @Test("A young, tidy setup rates well on upgrade pressure")
    func healthySetupHasLowPressure() {
        let inventory = [
            Fixture.gear("Laptop", category: .laptop, kind: .device, connectors: [.usbC], ageMonths: 4),
            Fixture.gear("Charger", category: .charger, kind: .accessory, connectors: [.usbC], ageMonths: 4)
        ]
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)
        let pressure = health.dimensions.first { $0.axis == .upgradePressure }

        #expect(pressure?.rating == .excellent)
    }

    @Test("Items past their service life show up as upgrade pressure")
    func agingSetupRaisesPressure() {
        let inventory = (0..<4).map { index in
            Fixture.gear("Old \(index)", category: .phone, kind: .device, connectors: [.usbC], ageMonths: 90)
        }
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)
        let pressure = health.dimensions.first { $0.axis == .upgradePressure }

        #expect(pressure?.rating == .needsAttention)
    }

    @Test("The headline is the worst dimension, not an average")
    func headlineIsTheWorstDimension() {
        let inventory = (0..<4).map { index in
            Fixture.gear("Old \(index)", category: .phone, kind: .device, connectors: [.usbC], ageMonths: 90)
        }
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)
        #expect(health.headline == health.dimensions.map(\.rating).max())
    }

    @Test("Missing purchase dates are reported as missing, not treated as new")
    func missingDatesAreHonest() {
        let inventory = [Fixture.gear("Mystery", category: .laptop, kind: .device, connectors: [.usbC])]
        let health = SetupHealthEngine.evaluate(inventory, asOf: Fixture.now)
        let age = health.dimensions.first { $0.axis == .ageProfile }

        #expect(age?.reason.contains("No purchase dates") == true)
    }

    @Test("A summary is always produced")
    func summaryAlwaysPresent() {
        let inventory = [Fixture.gear("Laptop", category: .laptop, ageMonths: 12)]
        #expect(!SetupHealthEngine.evaluate(inventory, asOf: Fixture.now).summary.isEmpty)
    }
}
