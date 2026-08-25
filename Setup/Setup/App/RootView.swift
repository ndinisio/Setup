//
//  RootView.swift
//  setup
//
//  Four top-level destinations, and nothing else in the tab bar.
//
//  Adding equipment is the app's most frequent action, which is exactly why it
//  isn't a tab: a tab bar says "these are the places you can be", and "add" is not
//  a place. It lives in the toolbar of the two screens where it makes sense.
//

import SwiftUI
import SwiftData

struct RootView: View {

    /// True when the store couldn't be opened and the session is running in
    /// memory. Surfaced in Settings rather than as an alert on launch — there is
    /// nothing the person can do about it in that moment, and a modal on first
    /// run would be the worst possible introduction.
    let isEphemeral: Bool

    @AppStorage(PreferenceKey.appearance) private var appearanceRaw = AppAppearance.system.rawValue
    @AppStorage(PreferenceKey.hasCompletedWelcome) private var hasCompletedWelcome = false

    @State private var navigator = Navigator.shared

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    var body: some View {
        TabView(selection: $navigator.selectedTab) {
            Tab("Home", systemImage: "house", value: Navigator.TabIdentifier.home) {
                HomeView()
            }

            Tab("My Setup", systemImage: "square.grid.2x2", value: Navigator.TabIdentifier.setup) {
                InventoryView()
            }

            Tab("Discover", systemImage: "sparkles", value: Navigator.TabIdentifier.discover) {
                DiscoverView()
            }

            // The search role gives this tab the system's own placement and
            // behaviour rather than an ordinary tab that happens to contain a
            // search field.
            Tab("Search", systemImage: "magnifyingglass", value: Navigator.TabIdentifier.search, role: .search) {
                SearchView()
            }
        }
        .environment(navigator)
        .tint(.accentColor)
        .preferredColorScheme(appearance.colorScheme)
        .environment(\.persistenceIsEphemeral, isEphemeral)
        .sheet(isPresented: $navigator.isAddingGear) {
            AddGearView()
        }
        .fullScreenCover(isPresented: welcomeBinding) {
            WelcomeView()
        }
    }

    /// Onboarding is the one flow that earns a full-screen presentation: it is a
    /// first impression, and it has nothing behind it worth keeping in view.
    private var welcomeBinding: Binding<Bool> {
        Binding(
            get: { !hasCompletedWelcome && !LaunchEnvironment.isUITesting },
            set: { hasCompletedWelcome = !$0 }
        )
    }
}

// MARK: - Environment

private struct PersistenceIsEphemeralKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var persistenceIsEphemeral: Bool {
        get { self[PersistenceIsEphemeralKey.self] }
        set { self[PersistenceIsEphemeralKey.self] = newValue }
    }
}

#Preview {
    RootView(isEphemeral: false)
        .modelContainer(PreviewData.container)
        .environment(AppDependencies.preview())
}
