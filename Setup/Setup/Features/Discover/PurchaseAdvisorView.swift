//
//  PurchaseAdvisorView.swift
//  setup
//
//  "Should I buy this?"
//
//  The layout is the argument. Facts drawn from the person's own inventory come
//  first and are labelled as such. setup's reading of those facts comes second and
//  is labelled as inference. The conditions that would change the answer come
//  last, because they are what make a verdict something a person can reason about
//  instead of just obey.
//
//  "You don't need this" is a first-class result and is styled like any other.
//

import SwiftUI
import SwiftData

struct PurchaseAdvisorView: View {

    @Query private var gear: [Gear]
    @Environment(AppDependencies.self) private var dependencies

    @State private var query = ""
    @State private var state: AdviceState = .idle
    @State private var task: Task<Void, Never>?

    private enum AdviceState {
        case idle
        case loading
        case loaded(PurchaseAdvice)
        case failed(AIError)
    }

    private let examples = [
        "An iPad Pro",
        "A second monitor",
        "Noise-cancelling headphones",
        "A Thunderbolt dock",
        "A mechanical keyboard"
    ]

    var body: some View {
        let digest = SetupDigest(gear: gear)

        List {
            inputSection

            switch state {
            case .idle:
                examplesSection

            case .loading:
                Section {
                    AIThinkingView(label: "Weighing this against your setup…")
                }

            case .loaded(let advice):
                adviceSections(advice, digest: digest)

            case .failed(let error):
                Section {
                    AIErrorView(error: error, retry: { ask(digest: digest) })
                }
            }
        }
        .navigationTitle("Worth Buying?")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { task?.cancel() }
        .sensoryFeedback(SetupFeedback.resultReady.sensoryFeedback, trigger: resultToken)
    }

    /// Changes only when a result actually lands, so the haptic fires once.
    private var resultToken: Int {
        if case .loaded(let advice) = state { return advice.hashValue }
        return 0
    }

    // MARK: Input

    private var inputSection: some View {
        Section {
            TextField("What are you thinking of buying?", text: $query, axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.go)
                .onSubmit { askUsingCurrentInventory() }

            Button("Ask setup") { askUsingCurrentInventory() }
                .disabled(query.trimmed.isEmpty || isLoading || !dependencies.ai.isConfigured)
        } footer: {
            Text("setup answers from what you own. It has no pricing or availability data and won't pretend otherwise.")
        }
    }

    private var examplesSection: some View {
        Section("For example") {
            ForEach(examples, id: \.self) { example in
                Button {
                    query = example
                    askUsingCurrentInventory()
                } label: {
                    Label(example, systemImage: "arrow.up.right")
                        .font(.subheadline)
                }
            }
        }
    }

    private var isLoading: Bool {
        if case .loading = state { return true }
        return false
    }

    // MARK: Result

    @ViewBuilder
    private func adviceSections(_ advice: PurchaseAdvice, digest: SetupDigest) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(advice.verdict.displayName)
                        .font(.title3.weight(.semibold))
                } icon: {
                    Image(systemName: advice.verdict.symbolName)
                        .foregroundStyle(advice.verdict.tint)
                }

                if !advice.subject.isEmpty {
                    Text(advice.subject)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            LabeledContent("Fit with your setup") {
                Label(advice.fit.displayName, systemImage: advice.fit.symbolName)
                    .labelStyle(.titleAndIcon)
            }
        }

        if !advice.facts.isEmpty {
            Section {
                ForEach(advice.facts, id: \.self) { fact in
                    Label {
                        Text(fact)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("From your setup")
            } footer: {
                Text("Drawn from what you've recorded.")
            }
        }

        Section {
            Text(advice.assessment)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text("What setup makes of it")
        } footer: {
            Text("This is interpretation, not fact.")
        }

        if !advice.worthItIf.isEmpty {
            Section("Worth buying if") {
                ForEach(advice.worthItIf, id: \.self) { condition in
                    Label {
                        Text(condition)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "arrow.turn.down.right")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }

        if !advice.alsoNeeded.isEmpty {
            Section {
                ForEach(advice.alsoNeeded, id: \.self) { item in
                    Text(item)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("You'd also need")
            } footer: {
                Text("The cost of a purchase is rarely just the purchase.")
            }
        }

        let related = advice.relatedGearIDs.compactMap { digest.snapshot(for: $0) }
        if !related.isEmpty {
            Section("In your setup") {
                ForEach(related) { item in
                    NavigationLink(value: GearRoute.gear(item.id)) {
                        GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                    }
                }
            }
        }

        Section {
            AIAttributionFooter(confidence: advice.confidence)
        }
    }

    // MARK: Actions

    private func askUsingCurrentInventory() {
        ask(digest: SetupDigest(gear: gear))
    }

    private func ask(digest: SetupDigest) {
        let question = query.trimmed
        guard !question.isEmpty, dependencies.ai.isConfigured else { return }

        task?.cancel()
        task = Task {
            state = .loading
            do {
                let advice = try await dependencies.ai.purchaseAdvice(
                    for: question,
                    inventory: digest.inventory,
                    assessments: digest.assessments
                )
                state = .loaded(advice)
            } catch let error as AIError {
                if error != .cancelled { state = .failed(error) }
            } catch {
                state = .failed(.allProvidersFailed)
            }
        }
    }
}

#Preview {
    NavigationStack {
        PurchaseAdvisorView()
    }
    .modelContainer(PreviewData.container)
    .environment(AppDependencies.preview())
}
