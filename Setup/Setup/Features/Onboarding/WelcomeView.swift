//
//  WelcomeView.swift
//  setup
//
//  One screen, three sentences, and a way out of it.
//
//  No account, no permissions, no questionnaire. The fastest route to the thing
//  the app is for is adding one item, so that is the prominent button; the example
//  setup is there for someone who'd rather look before they type; and "Not now"
//  is a real option that costs nothing.
//

import SwiftUI
import SwiftData

struct WelcomeView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(Navigator.self) private var navigator

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Welcome to setup")
                            .font(.largeTitle.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)

                        Text("Keep track of the technology you own, and understand what to do with it.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 22) {
                        WelcomePoint(
                            symbolName: "shippingbox",
                            title: "Everything in one place",
                            detail: "Devices, cables, chargers, accessories — whatever you actually own."
                        )
                        WelcomePoint(
                            symbolName: "chart.line.uptrend.xyaxis",
                            title: "Know what's worth doing",
                            detail: "setup works out what's ageing, what overlaps, and what needs nothing at all."
                        )
                        WelcomePoint(
                            symbolName: "questionmark.circle",
                            title: "Decide before you buy",
                            detail: "Ask whether something is genuinely worth it for the setup you already have."
                        )
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                    Button {
                        dismiss()
                        navigator.startAdding()
                    } label: {
                        Text("Add Your First Item")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button("Explore an Example Setup") {
                        GearRepository(context: modelContext).insertSampleSetup()
                        dismiss()
                    }
                    .controlSize(.large)

                    Text("The example is clearly marked and you can remove it in one tap.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(.bar)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Not Now") { dismiss() }
                }
            }
        }
    }
}

private struct WelcomePoint: View {
    let symbolName: String
    let title: String
    let detail: String

    @ScaledMetric(relativeTo: .title2) private var symbolWidth: CGFloat = 34

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbolName)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: symbolWidth)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WelcomeView()
        .modelContainer(PreviewData.emptyContainer)
        .environment(Navigator())
}
