//
//  SearchView.swift
//  setup
//
//  Search across everything, with a landing state that's worth looking at.
//
//  An empty search screen is a wasted screen, so before anything is typed this
//  shows the setup by category — which is also the fastest way to find something
//  when you don't know what it's called.
//
//  Matching is done on device and covers names, brands, models, categories,
//  locations, notes and connector names, so "usb-c" finds hardware whose name
//  never mentions it.
//

import SwiftUI
import SwiftData

struct SearchView: View {

    @Query private var gear: [Gear]
    @Environment(Navigator.self) private var navigator

    @State private var scope: SearchScope = .everything

    private enum SearchScope: String, CaseIterable, Identifiable {
        case everything
        case devices
        case accessories

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .everything: String(localized: "All")
            case .devices: String(localized: "Devices")
            case .accessories: String(localized: "Accessories")
            }
        }

        func apply(to items: [GearSnapshot]) -> [GearSnapshot] {
            switch self {
            case .everything: items
            case .devices: items.filter { $0.kind == .device }
            case .accessories: items.filter { $0.kind == .accessory }
            }
        }
    }

    var body: some View {
        @Bindable var navigator = navigator
        let digest = SetupDigest(gear: gear)
        let query = navigator.searchText.trimmed
        let results = InventorySearch.results(
            for: query,
            in: scope.apply(to: digest.inventory)
        )

        NavigationStack(path: $navigator.searchPath) {
            Group {
                if digest.isEmpty {
                    ContentUnavailableView(
                        "Nothing to search",
                        systemImage: "magnifyingglass",
                        description: Text("Add something to your setup first.")
                    )
                } else if query.isEmpty {
                    browseList(digest)
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    resultsList(results, digest: digest)
                }
            }
            .navigationTitle("Search")
            .gearNavigationDestinations()
            .searchable(text: $navigator.searchText, prompt: Text("Devices, brands, cables, notes"))
            .searchScopes($scope) {
                ForEach(SearchScope.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            }
        }
    }

    // MARK: Browsing

    private func browseList(_ digest: SetupDigest) -> some View {
        List {
            if !digest.favorites.isEmpty {
                Section("Favourites") {
                    ForEach(digest.favorites) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                        }
                    }
                }
            }

            Section {
                ForEach(digest.populatedGroups) { entry in
                    NavigationLink(value: GearRoute.group(entry.group)) {
                        LabeledContent {
                            Text("\(entry.items.count)")
                                .foregroundStyle(.secondary)
                        } label: {
                            Label(entry.group.displayName, systemImage: entry.group.symbolName)
                        }
                    }
                }
            } header: {
                Text("Browse")
            } footer: {
                Text("Only categories you actually own are listed.")
            }
        }
    }

    private func resultsList(_ results: [GearSnapshot], digest: SetupDigest) -> some View {
        List {
            Section {
                ForEach(results) { item in
                    NavigationLink(value: GearRoute.gear(item.id)) {
                        GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                    }
                }
            } header: {
                Text("\(results.count) \(results.count == 1 ? "result" : "results")")
            }
        }
    }
}

// MARK: - Category results

/// Self-contained so it can be a navigation destination anywhere without the
/// calling screen having to hand it a digest.
struct CategoryResultsView: View {

    let group: CategoryGroup

    @Query private var gear: [Gear]

    var body: some View {
        let digest = SetupDigest(gear: gear)
        let items = digest.inventory
            .filter { $0.group == group }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        Group {
            if items.isEmpty {
                ContentUnavailableView(
                    "Nothing in \(group.displayName)",
                    systemImage: group.symbolName,
                    description: Text("You haven't recorded anything in this category.")
                )
            } else {
                List {
                    ForEach(items) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                        }
                    }
                }
            }
        }
        .navigationTitle(group.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    SearchView()
        .modelContainer(PreviewData.container)
        .environment(Navigator())
        .environment(AppDependencies.preview())
}
