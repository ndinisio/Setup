//
//  GearDetailView.swift
//  setup
//
//  Everything about one item, in the order someone actually wants it.
//
//  What it is and how it's doing comes first. Purchase records, warranty terms and
//  serial numbers come last, behind a disclosure — they matter twice a year, and
//  putting them near the top would bury the thing the screen is for.
//
//  The screen is complete without AI. The insight section is one paragraph among
//  several; remove it and nothing else on the screen changes.
//

import SwiftUI
import SwiftData

struct GearDetailView: View {

    let gearID: UUID

    @Query private var allGear: [Gear]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss

    @State private var isEditing = false
    @State private var isEditingLinks = false
    @State private var isAsking = false
    @State private var isShowingSettings = false
    @State private var revealsSerialNumber = false
    @State private var showsDeleteConfirmation = false
    @State private var insightState: InsightState = .idle

    /// Grows with the text size, so the header stays balanced at accessibility sizes.
    @ScaledMetric(relativeTo: .title3) private var thumbnailSize: CGFloat = 76

    private enum InsightState {
        case idle
        case loading
        case loaded(DeviceInsight)
        case failed(AIError)
    }

    private var gear: Gear? {
        allGear.first { $0.id == gearID }
    }

    private var repository: GearRepository {
        GearRepository(context: modelContext)
    }

    var body: some View {
        Group {
            if let gear {
                content(for: gear)
            } else {
                // Reachable when the item is deleted from another screen while
                // this one is open. Saying so beats an empty screen or a crash.
                ContentUnavailableView(
                    "No longer in your setup",
                    systemImage: "questionmark.folder",
                    description: Text("This item has been removed.")
                )
            }
        }
    }

    // MARK: Content

    private func content(for gear: Gear) -> some View {
        let digest = SetupDigest(gear: allGear)
        let snapshot = gear.snapshot
        let assessment = digest.assessment(for: gear.id) ?? LifecycleEngine.assess(snapshot)

        return List {
            headerSection(gear: gear, snapshot: snapshot)
            statusSection(assessment: assessment)
            insightSection(snapshot: snapshot, digest: digest, gear: gear)
            connectionsSection(gear: gear, snapshot: snapshot, digest: digest)
            connectorsSection(snapshot: snapshot)
            detailsSection(gear: gear)

            if !gear.notes.isEmpty {
                Section("Notes") {
                    Text(gear.notes)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if gear.isSample {
                Section {
                    Label("Part of the example setup", systemImage: "sparkles")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(gear.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar(for: gear) }
        .sheet(isPresented: $isEditing) {
            GearEditorView(gear: gear)
        }
        .sheet(isPresented: $isEditingLinks) {
            GearLinksEditorView(gear: gear)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $isAsking) {
            NavigationStack {
                AskSetupView(
                    initialQuestion: "Is my \(gear.displayName) still a good fit for my setup?",
                    showsDoneButton: true
                )
            }
        }
        .confirmationDialog(
            "Delete \(gear.displayName)?",
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                repository.delete(gear)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes it from your setup and from anything it's linked to. It can't be undone.")
        }
        .onAppear { restoreCachedInsight(from: gear) }
    }

    // MARK: Sections

    private func headerSection(gear: Gear, snapshot: GearSnapshot) -> some View {
        Section {
            HStack(alignment: .top, spacing: 14) {
                GearThumbnail(
                    imageData: gear.imageData,
                    symbolName: gear.category.symbolName
                )
                .frame(width: thumbnailSize, height: thumbnailSize)

                // The name is not repeated here. The navigation bar carries it and
                // stays visible while scrolling; saying it twice, forty points
                // apart, is duplication rather than emphasis.
                VStack(alignment: .leading, spacing: 4) {
                    Text(snapshot.subtitle)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    // `subtitle` falls back to the category when there is no brand
                    // or model, so only show the category again when it adds something.
                    if snapshot.subtitle != gear.category.displayName {
                        Text(gear.category.displayName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if gear.isFavorite {
                        Label("Favourite", systemImage: "star.fill")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func statusSection(assessment: LifecycleAssessment) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                LifecycleStatusLabel(status: assessment.status)
                    .font(.headline)
                Text(assessment.headline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)

            if let age = assessment.ageDescription {
                LabeledContent("Age", value: age)
            }
            if let from = assessment.reassessFrom, let to = assessment.reassessTo {
                LabeledContent("Worth reassessing", value: "\(from)–\(to)")
            }

            NavigationLink {
                LifecycleReasonsView(assessment: assessment)
            } label: {
                Text("Why setup thinks this")
            }
        } header: {
            Text("Condition")
        } footer: {
            Text("Worked out on this device. Estimates, not predictions.")
        }
    }

    @ViewBuilder
    private func insightSection(snapshot: GearSnapshot, digest: SetupDigest, gear: Gear) -> some View {
        Section {
            switch insightState {
            case .idle:
                if dependencies.ai.isConfigured {
                    Button("Get an insight") {
                        Task { await loadInsight(snapshot: snapshot, digest: digest, gear: gear) }
                    }
                } else {
                    AIUnconfiguredView(
                        message: "With an AI provider set up, setup can tell you how this fits with everything else you own."
                    ) {
                        isShowingSettings = true
                    }
                }

            case .loading:
                AIThinkingView(label: "Thinking about \(gear.displayName)…")

            case .loaded(let insight):
                VStack(alignment: .leading, spacing: 10) {
                    Text(insight.summary)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    AIAttributionFooter(confidence: insight.confidence)
                }
                .padding(.vertical, 2)

                Button("Ask about this device") { isAsking = true }

            case .failed(let error):
                AIErrorView(
                    error: error,
                    retry: { Task { await loadInsight(snapshot: snapshot, digest: digest, gear: gear) } },
                    openSettings: { isShowingSettings = true }
                )
            }
        } header: {
            Text("Insight")
        }
    }

    @ViewBuilder
    private func connectionsSection(gear: Gear, snapshot: GearSnapshot, digest: SetupDigest) -> some View {
        let linked = digest.linked(to: snapshot)

        Section {
            if linked.isEmpty {
                Text("Not linked to anything yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(linked) { item in
                    NavigationLink(value: GearRoute.gear(item.id)) {
                        GearRow(
                            gear: item,
                            status: digest.assessment(for: item.id)?.status,
                            showsCategoryIcon: true
                        )
                    }
                }
            }

            Button(linked.isEmpty ? "Link to Other Items" : "Edit Links") {
                isEditingLinks = true
            }
        } header: {
            Text("Used with")
        } footer: {
            let candidates = CompatibilityEngine.potentialConnections(for: snapshot, in: digest.inventory)
            if !candidates.isEmpty {
                Text("\(candidates.count) other \(candidates.count == 1 ? "item" : "items") in your setup could connect to this.")
            }
        }
    }

    @ViewBuilder
    private func connectorsSection(snapshot: GearSnapshot) -> some View {
        if !snapshot.connectors.isEmpty {
            Section("Connects over") {
                ForEach(snapshot.connectors) { connector in
                    LabeledContent {
                        if connector.maturity == .legacy {
                            Text("Older standard")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } label: {
                        Label(connector.displayName, systemImage: connector.symbolName)
                    }
                }
            }
        }
    }

    private func detailsSection(gear: Gear) -> some View {
        Section {
            DisclosureGroup("Purchase & warranty") {
                if let purchaseDate = gear.purchaseDate {
                    LabeledContent("Purchased", value: purchaseDate.formatted(date: .abbreviated, time: .omitted))
                } else {
                    LabeledContent("Purchased", value: "Not recorded")
                }

                if let price = gear.purchasePrice, price > 0 {
                    LabeledContent(
                        "Paid",
                        value: SetupFormat.price(price, code: gear.currencyCode ?? SetupFormat.defaultCurrencyCode)
                    )
                }

                LabeledContent("Condition", value: gear.condition.displayName)

                if let warranty = gear.warrantyExpiry {
                    LabeledContent(
                        gear.isUnderWarranty ? "Warranty ends" : "Warranty ended",
                        value: warranty.formatted(date: .abbreviated, time: .omitted)
                    )
                }

                if !gear.location.isEmpty {
                    LabeledContent("Kept", value: gear.location)
                }

                if let serial = gear.serialNumber, !serial.isEmpty {
                    serialRow(serial)
                }
            }
        } footer: {
            Text("Serial numbers stay on this device. They are never included in anything sent to an AI provider.")
        }
    }

    /// Hidden until asked for. A serial number is the one field here worth
    /// protecting from someone glancing over a shoulder.
    private func serialRow(_ serial: String) -> some View {
        LabeledContent("Serial number") {
            if revealsSerialNumber {
                Text(serial)
                    .font(.body.monospaced())
                    .textSelection(.enabled)
            } else {
                Button("Show") { revealsSerialNumber = true }
                    .font(.subheadline)
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private func toolbar(for gear: Gear) -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Edit") { isEditing = true }
        }

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    gear.isFavorite.toggle()
                    repository.save()
                } label: {
                    Label(
                        gear.isFavorite ? "Remove from Favourites" : "Add to Favourites",
                        systemImage: gear.isFavorite ? "star.slash" : "star"
                    )
                }

                ShareLink(item: shareText(for: gear)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }

                Divider()

                Button(role: .destructive) {
                    showsDeleteConfirmation = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
        }
    }

    private func shareText(for gear: Gear) -> String {
        var lines = [gear.displayName, gear.snapshot.subtitle]
        if !gear.connectors.isEmpty {
            lines.append("Connects over " + gear.connectors.map(\.displayName).joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Insight

    private func restoreCachedInsight(from gear: Gear) {
        guard case .idle = insightState else { return }
        guard let cached = gear.cachedInsight, !cached.isEmpty else { return }
        // Shown immediately and offline. It's a cached paragraph, not data —
        // nothing else on the screen is derived from it.
        insightState = .loaded(DeviceInsight(summary: cached, confidence: .medium, relatedGearIDs: []))
    }

    private func loadInsight(snapshot: GearSnapshot, digest: SetupDigest, gear: Gear) async {
        insightState = .loading
        do {
            let insight = try await dependencies.ai.insight(
                for: snapshot,
                inventory: digest.inventory,
                assessments: digest.assessments
            )
            insightState = .loaded(insight)
            gear.cachedInsight = insight.summary
            gear.cachedInsightDate = Date()
            repository.save()
        } catch let error as AIError {
            insightState = .failed(error)
        } catch {
            insightState = .failed(.allProvidersFailed)
        }
    }
}

// MARK: - Reasons

struct LifecycleReasonsView: View {
    let assessment: LifecycleAssessment

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    LifecycleStatusLabel(status: assessment.status)
                        .font(.headline)
                    Text(assessment.headline)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }

            Section("What went into this") {
                ForEach(assessment.reasons) { reason in
                    Label {
                        Text(reason.text)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: reason.symbolName)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }

            Section {
                LabeledContent("Confidence", value: assessment.confidence.displayName)
            } footer: {
                Text("\(assessment.confidence.detail) Recording a purchase date and the connectors an item uses makes this more useful.")
            }
        }
        .navigationTitle("Assessment")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        GearDetailView(gearID: PreviewData.firstGearID)
    }
    .modelContainer(PreviewData.container)
    .environment(AppDependencies.preview())
    .environment(Navigator())
}
