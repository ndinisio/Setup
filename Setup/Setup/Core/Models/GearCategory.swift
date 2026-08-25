//
//  GearCategory.swift
//  setup
//
//  The vocabulary the app reasons with. Every category carries the small amount
//  of domain knowledge the offline intelligence layer needs — a typical service
//  life, whether it depends on a battery, and the connectors it usually speaks —
//  so that useful assessments never require a network call.
//

import Foundation

// MARK: - Kind

/// Devices are things that compute or play. Accessories serve them.
/// The distinction drives counting ("23 devices · 41 accessories") and ranking,
/// not storage: both live in the same table.
enum GearKind: String, CaseIterable, Codable, Sendable {
    case device
    case accessory

    var displayName: String {
        switch self {
        case .device: String(localized: "Device")
        case .accessory: String(localized: "Accessory")
        }
    }

    var pluralName: String {
        switch self {
        case .device: String(localized: "Devices")
        case .accessory: String(localized: "Accessories")
        }
    }
}

// MARK: - Group

/// The shelves the inventory browses by. Deliberately few: a person should be
/// able to hold the whole list in their head.
enum CategoryGroup: String, CaseIterable, Codable, Identifiable, Sendable {
    case computing
    case mobile
    case audio
    case displays
    case cablesAndPower
    case storageAndNetworking
    case gaming
    case photography
    case smartHome
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .computing: String(localized: "Computing")
        case .mobile: String(localized: "Mobile")
        case .audio: String(localized: "Audio")
        case .displays: String(localized: "Displays")
        case .cablesAndPower: String(localized: "Cables & Power")
        case .storageAndNetworking: String(localized: "Storage & Networking")
        case .gaming: String(localized: "Gaming")
        case .photography: String(localized: "Photography")
        case .smartHome: String(localized: "Smart Home")
        case .other: String(localized: "Other")
        }
    }

    var symbolName: String {
        switch self {
        case .computing: "laptopcomputer"
        case .mobile: "iphone"
        case .audio: "headphones"
        case .displays: "display"
        case .cablesAndPower: "cable.connector"
        case .storageAndNetworking: "externaldrive"
        case .gaming: "gamecontroller"
        case .photography: "camera"
        case .smartHome: "homekit"
        case .other: "shippingbox"
        }
    }

    var categories: [GearCategory] {
        GearCategory.allCases.filter { $0.group == self }
    }
}

// MARK: - Category

enum GearCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    // Computing
    case laptop
    case desktop
    case keyboard
    case mouse
    case trackpad
    case dock
    case hub
    case printer
    case printer3D
    case peripheral

    // Mobile
    case phone
    case tablet
    case watch
    case wearable

    // Audio
    case earbuds
    case headphones
    case speaker
    case microphone
    case audioInterface

    // Displays
    case display
    case projector
    case streamingDevice

    // Cables & power
    case cable
    case charger
    case powerBank
    case adapter

    // Storage & networking
    case storage
    case router
    case networking

    // Gaming
    case console
    case controller
    case handheld

    // Photography
    case camera
    case lens
    case cameraAccessory

    // Smart home
    case smartHome
    case smartLight
    case smartSpeaker

    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .laptop: String(localized: "Laptop")
        case .desktop: String(localized: "Desktop")
        case .keyboard: String(localized: "Keyboard")
        case .mouse: String(localized: "Mouse")
        case .trackpad: String(localized: "Trackpad")
        case .dock: String(localized: "Dock")
        case .hub: String(localized: "Hub")
        case .printer: String(localized: "Printer")
        case .printer3D: String(localized: "3D Printer")
        case .peripheral: String(localized: "Peripheral")
        case .phone: String(localized: "Phone")
        case .tablet: String(localized: "Tablet")
        case .watch: String(localized: "Watch")
        case .wearable: String(localized: "Wearable")
        case .earbuds: String(localized: "Earbuds")
        case .headphones: String(localized: "Headphones")
        case .speaker: String(localized: "Speaker")
        case .microphone: String(localized: "Microphone")
        case .audioInterface: String(localized: "Audio Interface")
        case .display: String(localized: "Display")
        case .projector: String(localized: "Projector")
        case .streamingDevice: String(localized: "Streaming Device")
        case .cable: String(localized: "Cable")
        case .charger: String(localized: "Charger")
        case .powerBank: String(localized: "Power Bank")
        case .adapter: String(localized: "Adapter")
        case .storage: String(localized: "Storage")
        case .router: String(localized: "Router")
        case .networking: String(localized: "Networking")
        case .console: String(localized: "Console")
        case .controller: String(localized: "Controller")
        case .handheld: String(localized: "Handheld")
        case .camera: String(localized: "Camera")
        case .lens: String(localized: "Lens")
        case .cameraAccessory: String(localized: "Camera Accessory")
        case .smartHome: String(localized: "Smart Home Device")
        case .smartLight: String(localized: "Smart Light")
        case .smartSpeaker: String(localized: "Smart Speaker")
        case .other: String(localized: "Other")
        }
    }

    var symbolName: String {
        switch self {
        case .laptop: "laptopcomputer"
        case .desktop: "desktopcomputer"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .trackpad: "rectangle.and.hand.point.up.left"
        case .dock, .hub: "cable.connector.horizontal"
        case .printer: "printer"
        case .printer3D: "cube"
        case .peripheral: "square.grid.2x2"
        case .phone: "iphone"
        case .tablet: "ipad"
        case .watch: "applewatch"
        case .wearable: "figure.walk"
        case .earbuds: "airpods.pro"
        case .headphones: "headphones"
        case .speaker: "hifispeaker"
        case .microphone: "mic"
        case .audioInterface: "slider.horizontal.3"
        case .display: "display"
        case .projector: "videoprojector"
        case .streamingDevice: "appletv"
        case .cable: "cable.connector"
        case .charger: "powerplug"
        case .powerBank: "minus.plus.batteryblock"
        case .adapter: "app.connected.to.app.below.fill"
        case .storage: "externaldrive"
        case .router: "wifi.router"
        case .networking: "network"
        case .console: "gamecontroller"
        case .controller: "gamecontroller.fill"
        case .handheld: "l.joystick.tilt.left"
        case .camera: "camera"
        case .lens: "camera.aperture"
        case .cameraAccessory: "camera.on.rectangle"
        case .smartHome: "homekit"
        case .smartLight: "lightbulb"
        case .smartSpeaker: "homepod"
        case .other: "shippingbox"
        }
    }

    var group: CategoryGroup {
        switch self {
        case .laptop, .desktop, .keyboard, .mouse, .trackpad, .dock, .hub, .printer, .printer3D, .peripheral:
            .computing
        case .phone, .tablet, .watch, .wearable:
            .mobile
        case .earbuds, .headphones, .speaker, .microphone, .audioInterface:
            .audio
        case .display, .projector, .streamingDevice:
            .displays
        case .cable, .charger, .powerBank, .adapter:
            .cablesAndPower
        case .storage, .router, .networking:
            .storageAndNetworking
        case .console, .controller, .handheld:
            .gaming
        case .camera, .lens, .cameraAccessory:
            .photography
        case .smartHome, .smartLight, .smartSpeaker:
            .smartHome
        case .other:
            .other
        }
    }

    /// Whether an item of this category is normally a device in its own right.
    /// Used only to pre-select the field when adding — the user can always override.
    var defaultKind: GearKind {
        switch self {
        case .laptop, .desktop, .phone, .tablet, .watch, .display, .console, .handheld,
             .camera, .printer, .printer3D, .router, .projector, .streamingDevice,
             .smartHome, .smartSpeaker:
            .device
        default:
            .accessory
        }
    }

    /// Typical service life in months for hardware in this category, in ordinary use.
    ///
    /// This is a *starting point for a conversation*, never an expiry date. The
    /// lifecycle engine combines it with condition, battery dependence, connector
    /// maturity and the owner's own expectation before it says anything.
    var typicalServiceLifeMonths: Int {
        switch self {
        case .phone: 48
        case .watch, .earbuds, .controller, .powerBank: 36
        case .laptop, .tablet: 72
        case .desktop, .keyboard, .trackpad, .printer, .printer3D, .console, .camera: 84
        case .mouse, .storage, .router, .networking, .streamingDevice, .peripheral,
             .handheld, .cameraAccessory, .other, .wearable, .projector:
            60
        case .headphones, .dock, .hub, .charger, .adapter, .smartHome, .smartLight,
             .smartSpeaker, .microphone, .audioInterface:
            72
        case .cable: 48
        case .display, .speaker: 96
        case .lens: 144
        }
    }

    /// Hardware whose usable life is governed largely by a battery it is hard to replace.
    var isBatteryDependent: Bool {
        switch self {
        case .phone, .tablet, .watch, .wearable, .earbuds, .powerBank, .controller,
             .handheld, .laptop, .mouse, .trackpad, .keyboard:
            true
        default:
            false
        }
    }

    /// Connectors an item of this category commonly exposes. Offered as suggestions
    /// while adding; never applied without the user seeing them.
    var suggestedConnectors: [Connector] {
        switch self {
        case .laptop: [.usbC, .thunderbolt, .headphoneJack, .wifi, .bluetooth]
        case .desktop: [.usbC, .usbA, .hdmi, .ethernet, .wifi, .bluetooth]
        case .phone: [.usbC, .wifi, .bluetooth, .qi]
        case .tablet: [.usbC, .wifi, .bluetooth]
        case .watch: [.bluetooth, .wifi, .qi]
        case .earbuds: [.bluetooth, .usbC, .qi]
        case .headphones: [.bluetooth, .headphoneJack, .usbC]
        case .speaker, .smartSpeaker: [.bluetooth, .wifi, .airPlay]
        case .microphone: [.usbC, .xlr]
        case .audioInterface: [.usbC, .xlr, .headphoneJack]
        case .display: [.hdmi, .displayPort, .usbC, .thunderbolt]
        case .projector: [.hdmi, .usbC]
        case .streamingDevice: [.hdmi, .wifi, .ethernet]
        case .keyboard, .mouse, .trackpad: [.bluetooth, .usbC]
        case .dock, .hub: [.usbC, .thunderbolt, .usbA, .hdmi, .ethernet, .sdCard]
        case .cable: [.usbC]
        case .charger: [.usbC]
        case .powerBank: [.usbC, .usbA]
        case .adapter: [.usbC, .hdmi]
        case .storage: [.usbC, .thunderbolt]
        case .router, .networking: [.ethernet, .wifi]
        case .console: [.hdmi, .usbA, .ethernet, .wifi, .bluetooth]
        case .controller: [.bluetooth, .usbC]
        case .handheld: [.usbC, .wifi, .bluetooth]
        case .camera: [.usbC, .sdCard, .hdmi]
        case .lens: []
        case .cameraAccessory: [.usbC]
        case .printer, .printer3D: [.usbB, .wifi, .ethernet]
        case .smartHome, .smartLight: [.wifi, .bluetooth]
        case .peripheral, .wearable, .other: [.usbC]
        }
    }
}
