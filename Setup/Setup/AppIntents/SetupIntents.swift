//
//  SetupIntents.swift
//  setup
//
//  What setup can do from outside setup.
//
//  Four actions, chosen because each is genuinely better done without opening the
//  app first. Asking the AI advisor deliberately isn't one of them: it is a
//  network round trip that can take several seconds and may need an API key, which
//  makes a poor Siri answer and a worse Shortcuts action.
//

import AppIntents
import Foundation
import SwiftData

// MARK: - Add

struct AddGearIntent: AppIntent {

    static var title: LocalizedStringResource { "Add Equipment" }
    static var description: IntentDescription {
        IntentDescription("Opens setup ready to add something new.")
    }
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        Navigator.shared.startAdding()
        return .result()
    }
}

// MARK: - Find

struct FindGearIntent: AppIntent {

    static var title: LocalizedStringResource { "Show Equipment" }
    static var description: IntentDescription {
        IntentDescription("Opens something in your setup.")
    }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Item")
    var gear: GearEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Show \(\.$gear) in setup")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        Navigator.shared.show(gearID: gear.id)
        return .result()
    }
}

// MARK: - Attention

struct ShowAttentionIntent: AppIntent {

    static var title: LocalizedStringResource { "Show What Needs Attention" }
    static var description: IntentDescription {
        IntentDescription("Opens setup on the things worth reassessing.")
    }
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        Navigator.shared.showAttention()
        return .result()
    }
}

// MARK: - Category

struct ShowCategoryIntent: AppIntent {

    static var title: LocalizedStringResource { "Show a Category" }
    static var description: IntentDescription {
        IntentDescription("Opens one part of your setup — audio, cables, computing and so on.")
    }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Category")
    var category: CategoryGroup

    static var parameterSummary: some ParameterSummary {
        Summary("Show my \(\.$category) in setup")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        Navigator.shared.show(group: category)
        return .result()
    }
}

// MARK: - Summary

/// Answers without opening the app, because the answer is one sentence and
/// launching an app to read it would be worse than not asking.
struct SetupSummaryIntent: AppIntent {

    static var title: LocalizedStringResource { "Setup Summary" }
    static var description: IntentDescription {
        IntentDescription("Says how many things are in your setup and whether any need attention.")
    }
    static var openAppWhenRun: Bool { false }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = PersistenceStore.shared.container.mainContext
        let descriptor = FetchDescriptor<Gear>()
        let gear = (try? context.fetch(descriptor)) ?? []

        guard !gear.isEmpty else {
            return .result(dialog: IntentDialog("There's nothing in your setup yet."))
        }

        let digest = SetupDigest(gear: gear)
        let devices = digest.devices.count
        let accessories = digest.accessories.count
        let attention = digest.needingAttention.count

        var sentence = "You have \(devices) \(devices == 1 ? "device" : "devices") and \(accessories) \(accessories == 1 ? "accessory" : "accessories")."

        if attention == 0 {
            sentence += " Nothing needs attention."
        } else if attention == 1, let item = digest.needingAttention.first {
            sentence += " \(item.name) is worth reassessing."
        } else {
            sentence += " \(attention) items are worth reassessing."
        }

        return .result(dialog: IntentDialog(stringLiteral: sentence))
    }
}

// MARK: - Shortcuts

struct SetupShortcuts: AppShortcutsProvider {

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddGearIntent(),
            phrases: [
                "Add something to \(.applicationName)",
                "Add equipment to \(.applicationName)"
            ],
            shortTitle: "Add Equipment",
            systemImageName: "plus"
        )

        AppShortcut(
            intent: SetupSummaryIntent(),
            phrases: [
                "What's in my \(.applicationName)",
                "\(.applicationName) summary"
            ],
            shortTitle: "Setup Summary",
            systemImageName: "list.bullet.rectangle"
        )

        AppShortcut(
            intent: ShowAttentionIntent(),
            phrases: [
                "What needs attention in \(.applicationName)"
            ],
            shortTitle: "Needs Attention",
            systemImageName: "exclamationmark.triangle"
        )

        AppShortcut(
            intent: ShowCategoryIntent(),
            phrases: [
                "Show my audio gear in \(.applicationName)"
            ],
            shortTitle: "Show a Category",
            systemImageName: "square.grid.2x2"
        )

        AppShortcut(
            intent: FindGearIntent(),
            phrases: [
                "Show my equipment in \(.applicationName)"
            ],
            shortTitle: "Show Equipment",
            systemImageName: "magnifyingglass"
        )
    }
}
