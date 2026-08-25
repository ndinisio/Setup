//
//  HomeView.swift
//  setup
//
//  An overview, not a dashboard.
//
//  The screen is built from whatever the person's setup actually contains. Every
//  section here can disappear, and most of them do for most setups. A person with
//  four devices should see a screen that looks designed for four devices — not a
//  grid of empty panels waiting to be filled.
//
//  The best possible state of this screen is a short one saying nothing needs
//  doing. That is the product working, not the product having nothing to say.
//

import SwiftUI
import SwiftData

struct HomeView: View {

    @Query private var gear: [Gear]
    @Environment(Navigator.self) private var navigator

    @State private var isShowingSettings = false

    var body: some View {
        @Bindable var navigator = navigator
        let digest = SetupDigest(gear: gear)

        NavigationStack(path: $navigator.homePath) {
            Group {
                if digest.isEmpty {
                    emptyState
                } else {
                    populatedList(digest)
                }
            }
            .navigationTitle("setup")
            .gearNavigationDestinations()
            .toolbar {
                // Settings is reached from here rather than owning a tab: it is a
                // task you occasionally do, not a place you go.
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") {
                        isShowingSettings = true
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add Equipment", systemImage: "plus") {
                        navigator.startAdding()
                    }
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Your setup is empty", systemImage: "shippingbox")
        } description: {
            Text("Add the technology you own and setup will start telling you what's worth knowing about it.")
        } actions: {
            Button("Add Equipment") {
                navigator.startAdding()
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: Populated

    private func populatedList(_ digest: SetupDigest) -> some View {
        List {
            Section {
                NavigationLink {
                    SetupHealthView(digest: digest)
                } label: {
                    SetupHealthSummaryRow(health: digest.health)
                }
            } header: {
                Text(greeting)
            }

            if !digest.needingAttention.isEmpty {
                Section {
                    ForEach(digest.needingAttention.prefix(4)) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            AttentionRow(
                                gear: item,
                                assessment: digest.assessment(for: item.id)
                            )
                        }
                    }
                } header: {
                    Text("Needs attention")
                } footer: {
                    Text("Estimates based on age, condition and the standards each item uses. None of this is urgent.")
                }
            }

            let warranties = digest.warrantiesEndingSoon()
            if !warranties.isEmpty {
                Section("Warranty ending soon") {
                    ForEach(warranties.prefix(3)) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            WarrantyRow(gear: item)
                        }
                    }
                }
            }

            if !digest.worthWatching.isEmpty {
                Section("Worth watching") {
                    ForEach(digest.worthWatching.prefix(3)) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                        }
                    }
                }
            }

            // Shown only when the two sections above are both absent, so the
            // screen always says something rather than trailing off.
            if digest.needingAttention.isEmpty && digest.worthWatching.isEmpty {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nothing needs attention")
                            Text("Everything you've recorded looks fine for now.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(.green)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if !digest.findings.isEmpty {
                Section {
                    ForEach(digest.findings.prefix(3)) { finding in
                        FindingRow(finding: finding)
                    }
                } header: {
                    Text("Worth a look")
                } footer: {
                    Text("Things that stood out about how your setup fits together.")
                }
            }

            Section("Recently added") {
                ForEach(digest.recentlyAdded.prefix(4)) { item in
                    NavigationLink(value: GearRoute.gear(item.id)) {
                        GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                    }
                }
                Button("See all \(digest.inventory.count) items") {
                    navigator.showInventory()
                }
            }
        }
    }

    // MARK: Greeting

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 0..<5: String(localized: "Good evening")
        case 5..<12: String(localized: "Good morning")
        case 12..<18: String(localized: "Good afternoon")
        default: String(localized: "Good evening")
        }
    }
}

// MARK: - Rows

private struct SetupHealthSummaryRow: View {
    let health: SetupHealth

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HealthRatingLabel(rating: health.headline)
                .font(.headline)

            Text(health.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("\(health.deviceCount) \(health.deviceCount == 1 ? "device" : "devices") · \(health.accessoryCount) \(health.accessoryCount == 1 ? "accessory" : "accessories")")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct AttentionRow: View {
    let gear: GearSnapshot
    let assessment: LifecycleAssessment?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(gear.name)
                    .font(.body)
                Spacer(minLength: 8)
                if let assessment {
                    LifecycleStatusIndicator(status: assessment.status)
                }
            }
            if let assessment {
                Text(assessment.headline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct WarrantyRow: View {
    let gear: GearSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(gear.name)
            if let expiry = gear.warrantyExpiry {
                Text("Ends \(expiry.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct FindingRow: View {
    let finding: CompatibilityFinding

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.title)
                Text(finding.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: finding.symbolName)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview("With a setup") {
    HomeView()
        .modelContainer(PreviewData.container)
        .environment(Navigator())
        .environment(AppDependencies.preview())
}

#Preview("Empty") {
    HomeView()
        .modelContainer(PreviewData.emptyContainer)
        .environment(Navigator())
        .environment(AppDependencies.preview())
}
