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
    @State private var hasDismissedWelcome = false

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
        .sheet(isPresented: $navigator.isAddingGear) {
            AddGearView()
        }
        .fullScreenCover(isPresented: welcomeBinding) {
            WelcomeView()
        }
        // Environment injection comes last, so it sits *above* the presentation
        // modifiers rather than inside them.
        //
        // A sheet or cover resolves its environment where it is attached, not
        // where its content is written. Injecting on the `TabView` and attaching
        // the presentations outside that scope put the presented content above
        // the injection point, so `WelcomeView` — which reads `Navigator` — found
        // nothing and trapped on first launch. `AppDependencies` never had the
        // problem because `SetupApp` injects it outside `RootView` entirely,
        // which is the shape being matched here.
        .environment(navigator)
        .environment(\.persistenceIsEphemeral, isEphemeral)
        .preferredColorScheme(appearance.colorScheme)
    }

    /// Onboarding is the one flow that earns a full-screen presentation: it is a
    /// first impression, and it has nothing behind it worth keeping in view.
    private var welcomeBinding: Binding<Bool> {
        Binding(
            get: { shouldShowWelcome && !hasDismissedWelcome },
            set: { isPresented in
                guard !isPresented else { return }
                // Session state as well as the stored flag, so dismissal works
                // even on a launch that forced onboarding open for a test.
                hasDismissedWelcome = true
                hasCompletedWelcome = true
            }
        )
    }

    private var shouldShowWelcome: Bool {
        if LaunchEnvironment.forcesWelcome { return true }
        if LaunchEnvironment.isUITesting { return false }
        return !hasCompletedWelcome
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
