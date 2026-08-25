//
//  DiscoverView.swift
//  setup
//
//  Two things live here: asking about the setup, and deciding whether to buy
//  something. Both are questions rather than places, which is why they're one tab
//  and not two.
//
//  Everything on this screen depends on a model, so when none is configured the
//  tab says so plainly and offers the fix, rather than showing controls that fail
//  when tapped.
//

import SwiftUI
import SwiftData

struct DiscoverView: View {

    @Query private var gear: [Gear]
    @Environment(Navigator.self) private var navigator
    @Environment(AppDependencies.self) private var dependencies

    @State private var isShowingSettings = false

    var body: some View {
        @Bindable var navigator = navigator
        let digest = SetupDigest(gear: gear)

        NavigationStack(path: $navigator.discoverPath) {
            Group {
                if digest.isEmpty {
                    emptyState
                } else {
                    list(digest)
                }
            }
            .navigationTitle("Discover")
            .gearNavigationDestinations()
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Nothing to discuss yet", systemImage: "sparkles")
        } description: {
            Text("Add a few things to your setup and setup can start answering questions about them.")
        } actions: {
            Button("Add Equipment") { navigator.startAdding() }
                .buttonStyle(.borderedProminent)
        }
    }

    private func list(_ digest: SetupDigest) -> some View {
        List {
            if !dependencies.ai.isConfigured {
                Section {
                    AIUnconfiguredView(
                        message: "These two features ask a language model about your setup, so they need an API key. Everything else in setup works without one."
                    ) {
                        isShowingSettings = true
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                NavigationLink {
                    PurchaseAdvisorView()
                } label: {
                    DiscoverRow(
                        symbolName: "cart.badge.questionmark",
                        title: "Thinking of buying something?",
                        detail: "setup weighs it against what you already own — including whether you need it at all."
                    )
                }
                .disabled(!dependencies.ai.isConfigured)

                NavigationLink {
                    AskSetupView()
                } label: {
                    DiscoverRow(
                        symbolName: "bubble.left.and.text.bubble.right",
                        title: "Ask about your setup",
                        detail: "What should I upgrade first? What am I missing? Is my Mac still good enough?"
                    )
                }
                .disabled(!dependencies.ai.isConfigured)
            }

            // Shown whether or not AI is available: it is worked out on device and
            // it is the honest answer to "what should I look at" most of the time.
            if !digest.findings.isEmpty {
                Section {
                    ForEach(digest.findings) { finding in
                        FindingDetailRow(finding: finding, digest: digest)
                    }
                } header: {
                    Text("Worth a look")
                } footer: {
                    Text("Worked out on this device from your inventory. No AI involved.")
                }
            }

            Section {
                NavigationLink {
                    SetupHealthView(digest: digest)
                } label: {
                    DiscoverRow(
                        symbolName: "checklist",
                        title: "Setup health",
                        detail: "Compatibility, age, redundancy, reliability and upgrade pressure."
                    )
                }
            }
        }
    }
}

// MARK: - Rows

private struct DiscoverRow: View {
    let symbolName: String
    let title: String
    let detail: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: symbolName)
                .foregroundStyle(.tint)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct FindingDetailRow: View {
    let finding: CompatibilityFinding
    let digest: SetupDigest

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(finding.title)
            } icon: {
                Image(systemName: finding.symbolName)
                    .foregroundStyle(.secondary)
            }

            Text(finding.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if finding.gearIDs.count == 1,
               let id = finding.gearIDs.first,
               digest.snapshot(for: id) != nil {
                NavigationLink("View item", value: GearRoute.gear(id))
                    .font(.subheadline)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    DiscoverView()
        .modelContainer(PreviewData.container)
        .environment(Navigator())
        .environment(AppDependencies.preview())
}
