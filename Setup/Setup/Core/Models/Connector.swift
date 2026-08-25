//
//  Connector.swift
//  setup
//
//  Physical and wireless standards. This is the backbone of every compatibility
//  answer the app gives without asking a model anything.
//

import Foundation

enum Connector: String, CaseIterable, Codable, Identifiable, Sendable {
    case usbC
    case thunderbolt
    case usbA
    case usbB
    case microUSB
    case lightning
    case magSafe
    case hdmi
    case displayPort
    case vga
    case dvi
    case ethernet
    case headphoneJack
    case opticalAudio
    case xlr
    case sdCard
    case microSD
    case qi
    case bluetooth
    case wifi
    case airPlay

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .usbC: "USB-C"
        case .thunderbolt: "Thunderbolt"
        case .usbA: "USB-A"
        case .usbB: "USB-B"
        case .microUSB: "Micro-USB"
        case .lightning: "Lightning"
        case .magSafe: "MagSafe"
        case .hdmi: "HDMI"
        case .displayPort: "DisplayPort"
        case .vga: "VGA"
        case .dvi: "DVI"
        case .ethernet: "Ethernet"
        case .headphoneJack: String(localized: "Headphone Jack")
        case .opticalAudio: String(localized: "Optical Audio")
        case .xlr: "XLR"
        case .sdCard: "SD"
        case .microSD: "microSD"
        case .qi: "Qi"
        case .bluetooth: "Bluetooth"
        case .wifi: "Wi-Fi"
        case .airPlay: "AirPlay"
        }
    }

    var symbolName: String {
        switch self {
        case .usbC, .usbA, .usbB, .microUSB, .lightning: "cable.connector"
        case .thunderbolt: "bolt"
        case .magSafe: "magsafe.batterypack"
        case .hdmi, .displayPort, .vga, .dvi: "display"
        case .ethernet: "cable.coaxial"
        case .headphoneJack, .opticalAudio: "headphones"
        case .xlr: "mic"
        case .sdCard, .microSD: "sdcard"
        case .qi: "wave.3.right"
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .wifi: "wifi"
        case .airPlay: "airplayaudio"
        }
    }

    /// Wireless standards connect without a cable, so they never create a
    /// "you need an adapter" problem — the compatibility engine treats them differently.
    var isWireless: Bool {
        switch self {
        case .bluetooth, .wifi, .airPlay, .qi: true
        default: false
        }
    }

    /// Whether this standard can carry power. Used to spot devices with nothing to charge them.
    var carriesPower: Bool {
        switch self {
        case .usbC, .usbA, .microUSB, .lightning, .magSafe, .qi, .thunderbolt: true
        default: false
        }
    }

    /// Whether this standard can carry a display signal.
    var carriesVideo: Bool {
        switch self {
        case .hdmi, .displayPort, .vga, .dvi, .usbC, .thunderbolt, .airPlay: true
        default: false
        }
    }

    /// How current the standard is. Feeds into replacement thinking as one signal
    /// among several — a legacy port is a reason to *look*, never a reason to replace.
    enum Maturity: Int, Codable, Sendable, Comparable {
        case current = 0
        case mature = 1
        case legacy = 2

        static func < (lhs: Maturity, rhs: Maturity) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var maturity: Maturity {
        switch self {
        case .usbC, .thunderbolt, .hdmi, .displayPort, .wifi, .bluetooth, .qi, .airPlay, .magSafe:
            .current
        case .usbA, .usbB, .ethernet, .headphoneJack, .sdCard, .microSD, .xlr:
            .mature
        case .lightning, .microUSB, .vga, .dvi, .opticalAudio:
            .legacy
        }
    }

    /// Standards that interoperate directly, in the direction that matters for
    /// "will this plug in". Thunderbolt uses the USB-C connector, so a USB-C
    /// peripheral works in a Thunderbolt port.
    var interoperable: Set<Connector> {
        switch self {
        case .usbC: [.usbC, .thunderbolt]
        case .thunderbolt: [.thunderbolt, .usbC]
        case .displayPort: [.displayPort, .usbC, .thunderbolt]
        case .sdCard: [.sdCard, .microSD]
        case .microSD: [.microSD, .sdCard]
        case .airPlay: [.airPlay, .wifi]
        default: [self]
        }
    }

    /// True when something exposing `self` can be joined to something exposing `other`,
    /// directly and without an adapter.
    func connects(to other: Connector) -> Bool {
        interoperable.contains(other) || other.interoperable.contains(self)
    }

    /// The connectors a person is most likely to want at the top of a picker.
    static var commonlyUsed: [Connector] {
        [.usbC, .thunderbolt, .usbA, .hdmi, .bluetooth, .wifi, .ethernet, .headphoneJack, .magSafe, .qi]
    }
}
