//
//  GearLinksEditorView.swift
//  setup
//
//  Recording what an item is used with.
//
//  The list is ordered by what could plausibly connect, worked out from the
//  connectors on both sides — so linking a laptop to its dock takes one tap near
//  the top, rather than a scroll through everything owned. Anything can still be
//  linked to anything: people use things together for reasons a connector map
//  knows nothing about.
//

import SwiftUI
import SwiftData

struct GearLinksEditorView: View {

    let gear: Gear

    @Query private var allGear: [Gear]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selection: Set<UUID> = []
    @State private var hasLoaded = false
    @State private var searchText = ""

    private var repository: GearRepository {
        GearRepository(context: modelContext)
    }

    private var candidates: [GearSnapshot] {
        let subject = gear.snapshot
        var items = allGear
            .filter { $0.id != gear.id }
            .map(\.snapshot)

        let query = searchText.trimmed
        if !query.isEmpty {
            items = InventorySearch.results(for: query, in: items)
            return items
        }

        return items.sorted { lhs, rhs in
            let leftSelected = selection.contains(lhs.id)
            let rightSelected = selection.contains(rhs.id)
            if leftSelected != rightSelected { return leftSelected }

            let leftConnects = CompatibilityEngine.canConnect(subject, lhs)
            let rightConnects = CompatibilityEngine.canConnect(subject, rhs)
            if leftConnects != rightConnects { return leftConnects }

            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if allGear.count <= 1 {
                    ContentUnavailableView(
                        "Nothing to link to yet",
                        systemImage: "link",
                        description: Text("Add something else to your setup and you'll be able to record what you use together.")
                    )
                } else {
                    list
                }
            }
            .navigationTitle("Used With")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: Text("Search your setup"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        repository.setLinks(for: gear, to: Array(selection))
                        dismiss()
                    }
                }
            }
            .task {
                guard !hasLoaded else { return }
                selection = Set(gear.linkedGearIDs)
                hasLoaded = true
            }
        }
    }

    private var list: some View {
        List {
            Section {
                ForEach(candidates) { item in
                    Button {
                        toggle(item.id)
                    } label: {
                        HStack {
                            GearRow(gear: item)
                            if selection.contains(item.id) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(selection.contains(item.id) ? [.isSelected] : [])
                }
            } footer: {
                Text("Links go both ways. Recording that your laptop is used with a dock records it on the dock too.")
            }
        }
    }

    private func toggle(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }
}

#Preview {
    GearLinksEditorView(gear: SampleSetup.build()[0])
        .modelContainer(PreviewData.container)
}
