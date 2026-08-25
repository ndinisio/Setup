//
//  InventoryView.swift
//  setup
//
//  My Setup — the whole inventory, and the screen a person will spend most of
//  their time in.
//
//  Grouping follows the setup rather than a fixed taxonomy: only categories that
//  contain something appear. Someone with a phone and two cables sees two
//  headings, not ten.
//

import SwiftUI
import SwiftData

struct InventoryView: View {

    @Query private var gear: [Gear]
    @Environment(Navigator.self) private var navigator
    @Environment(\.modelContext) private var modelContext

    @AppStorage(PreferenceKey.inventoryLayout) private var layoutRaw = InventoryLayout.list.rawValue

    @State private var sort: InventorySort = .name
    @State private var grouping: InventoryGrouping = .category
    @State private var filter: InventoryFilter = .all
    @State private var searchText = ""
    @State private var pendingDeletion: Gear?

    private var layout: InventoryLayout {
        InventoryLayout(rawValue: layoutRaw) ?? .list
    }

    private var repository: GearRepository {
        GearRepository(context: modelContext)
    }

    var body: some View {
        @Bindable var navigator = navigator
        let digest = SetupDigest(gear: gear)
        let visible = visibleItems(digest)

        NavigationStack(path: $navigator.inventoryPath) {
            Group {
                if digest.isEmpty {
                    emptyInventory
                } else if visible.isEmpty {
                    noResults
                } else if layout == .grid {
                    InventoryGrid(
                        items: visible,
                        assessments: digest.assessments,
                        imageData: { id in model(for: id)?.imageData }
                    )
                } else {
                    inventoryList(visible: visible, digest: digest)
                }
            }
            .navigationTitle("My Setup")
            .gearNavigationDestinations()
            .searchable(text: $searchText, prompt: Text("Search your setup"))
            .toolbar { toolbarContent }
            .confirmationDialog(
                deletionTitle,
                isPresented: deletionBinding,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let pendingDeletion {
                        repository.delete(pendingDeletion)
                    }
                    pendingDeletion = nil
                }
                Button("Cancel", role: .cancel) { pendingDeletion = nil }
            } message: {
                Text("This removes it from your setup and from anything it's linked to. It can't be undone.")
            }
        }
    }

    // MARK: Content

    private func inventoryList(visible: [GearSnapshot], digest: SetupDigest) -> some View {
        List {
            if filter != .all {
                Section {
                    Button {
                        filter = .all
                    } label: {
                        Label("Showing \(filter.displayName.lowercased()) — show everything", systemImage: "line.3.horizontal.decrease.circle.fill")
                    }
                    .font(.subheadline)
                }
            }

            ForEach(sections(for: visible), id: \.title) { section in
                Section(section.title) {
                    ForEach(section.items) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                pendingDeletion = model(for: item.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button(
                                item.isFavorite ? "Unfavourite" : "Favourite",
                                systemImage: item.isFavorite ? "star.slash" : "star"
                            ) {
                                toggleFavorite(item.id)
                            }
                            .tint(.yellow)
                        }
                        .contextMenu {
                            GearContextMenu(
                                gear: item,
                                onToggleFavorite: { toggleFavorite(item.id) },
                                onDelete: { pendingDeletion = model(for: item.id) }
                            )
                        }
                    }
                }
            }
        }
    }

    private var emptyInventory: some View {
        ContentUnavailableView {
            Label("Nothing here yet", systemImage: "shippingbox")
        } description: {
            Text("Add the technology you own to start building your setup.")
        } actions: {
            Button("Add Equipment") { navigator.startAdding() }
                .buttonStyle(.borderedProminent)
        }
    }

    private var noResults: some View {
        Group {
            if !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ContentUnavailableView {
                    Label("Nothing matches", systemImage: filter.symbolName)
                } description: {
                    Text("No items are \(filter.displayName.lowercased()) right now.")
                } actions: {
                    Button("Show Everything") { filter = .all }
                }
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Add Equipment", systemImage: "plus") {
                navigator.startAdding()
            }
        }

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Layout", selection: layoutBinding) {
                    ForEach(InventoryLayout.allCases) { option in
                        Label(option.displayName, systemImage: option.symbolName).tag(option)
                    }
                }
                .pickerStyle(.inline)

                Picker("Sort By", selection: $sort) {
                    ForEach(InventorySort.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }

                Picker("Group By", selection: $grouping) {
                    ForEach(InventoryGrouping.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }

                Picker("Show", selection: $filter) {
                    ForEach(InventoryFilter.allCases) { option in
                        Label(option.displayName, systemImage: option.symbolName).tag(option)
                    }
                }
            } label: {
                Label("View Options", systemImage: "ellipsis.circle")
            }
        }
    }

    private var layoutBinding: Binding<InventoryLayout> {
        Binding(get: { layout }, set: { layoutRaw = $0.rawValue })
    }

    // MARK: Data

    private func visibleItems(_ digest: SetupDigest) -> [GearSnapshot] {
        var items = filter.apply(to: digest.inventory, assessments: digest.assessments)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            items = InventorySearch.results(for: query, in: items)
            // A search result is already ranked by relevance; re-sorting it by name
            // would throw away the only ordering the person cares about.
            return items
        }
        return sort.sort(items)
    }

    private struct InventorySection {
        let title: String
        let items: [GearSnapshot]
    }

    private func sections(for items: [GearSnapshot]) -> [InventorySection] {
        switch grouping {
        case .none:
            return [InventorySection(title: "\(items.count) items", items: items)]

        case .kind:
            return [GearKind.device, GearKind.accessory].compactMap { kind in
                let matching = items.filter { $0.kind == kind }
                guard !matching.isEmpty else { return nil }
                return InventorySection(title: kind.pluralName, items: matching)
            }

        case .category:
            let grouped = Dictionary(grouping: items, by: \.group)
            return grouped
                .map { InventorySection(title: $0.key.displayName, items: $0.value) }
                .sorted { lhs, rhs in
                    if lhs.items.count != rhs.items.count { return lhs.items.count > rhs.items.count }
                    return lhs.title < rhs.title
                }
        }
    }

    private func model(for id: UUID) -> Gear? {
        gear.first { $0.id == id }
    }

    private func toggleFavorite(_ id: UUID) {
        guard let item = model(for: id) else { return }
        item.isFavorite.toggle()
        repository.save()
    }

    // MARK: Deletion

    private var deletionBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        )
    }

    private var deletionTitle: String {
        pendingDeletion.map { "Delete \($0.displayName)?" } ?? "Delete this item?"
    }
}

// MARK: - Context menu

struct GearContextMenu: View {
    let gear: GearSnapshot
    var onToggleFavorite: () -> Void
    var onDelete: () -> Void

    var body: some View {
        Button(
            gear.isFavorite ? "Remove from Favourites" : "Add to Favourites",
            systemImage: gear.isFavorite ? "star.slash" : "star",
            action: onToggleFavorite
        )

        ShareLink(item: shareText) {
            Label("Share", systemImage: "square.and.arrow.up")
        }

        Divider()

        Button(role: .destructive, action: onDelete) {
            Label("Delete", systemImage: "trash")
        }
    }

    /// Shared text deliberately omits serial number, price and location. Sharing
    /// "what I own" should not also share what it cost or where it lives.
    private var shareText: String {
        var lines = [gear.name, gear.subtitle]
        if !gear.connectors.isEmpty {
            lines.append("Connects over " + gear.connectors.map(\.displayName).joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }
}

#Preview {
    InventoryView()
        .modelContainer(PreviewData.container)
        .environment(Navigator())
        .environment(AppDependencies.preview())
}
