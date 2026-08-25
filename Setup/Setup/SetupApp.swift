//
//  SetupApp.swift
//  setup
//
//  Created by Nicoló Di Nisio.
//

import SwiftUI
import SwiftData

@main
struct SetupApp: App {

    @State private var dependencies = AppDependencies.live()

    var body: some Scene {
        WindowGroup {
            RootView(isEphemeral: PersistenceStore.shared.isEphemeral)
                .environment(dependencies)
        }
        .modelContainer(PersistenceStore.shared.container)
    }
}

// MARK: - Store

@MainActor
enum PersistenceStore {

    static let schema = Schema([Gear.self])

    struct Store {
        let container: ModelContainer
        let isEphemeral: Bool
    }

    /// One container for the whole process.
    ///
    /// App Intents run without a view hierarchy, so there is nowhere to inject a
    /// container from when Siri or Shortcuts invokes one. This is the app's only
    /// shared instance, and it exists for that reason.
    static let shared: Store = makeContainer()

    /// Opens the on-disk store, and falls back to an in-memory one rather than
    /// terminating if it can't.
    ///
    /// A crash on launch is the worst way to tell someone their data is
    /// unreadable: they lose the app entirely and learn nothing. Running in
    /// memory keeps the app usable, keeps export available, and lets Settings
    /// say plainly what happened.
    private static func makeContainer() -> Store {
        // A UI test must never touch — or leave anything in — the real store.
        if LaunchEnvironment.isUITesting {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            if let container = try? ModelContainer(for: schema, configurations: [configuration]) {
                if LaunchEnvironment.seedsSampleSetup {
                    GearRepository(context: container.mainContext).insertSampleSetup()
                }
                return Store(container: container, isEphemeral: false)
            }
        }

        let onDisk = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        if let container = try? ModelContainer(for: schema, configurations: [onDisk]) {
            return Store(container: container, isEphemeral: false)
        }

        let inMemory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        if let container = try? ModelContainer(for: schema, configurations: [inMemory]) {
            return Store(container: container, isEphemeral: true)
        }

        // Both failed, which means the schema itself is unusable. Nothing the app
        // can do at that point is better than saying so loudly during development.
        fatalError("setup could not create a model container for its schema.")
    }
}
