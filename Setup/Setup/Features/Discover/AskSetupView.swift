//
//  AskSetupView.swift
//  setup
//
//  A question about the setup, and an answer.
//
//  Each question is answered independently — there is no conversation state
//  behind this — so the screen shows every question alongside its own answer
//  rather than as a chat thread. A thread would imply the model remembers the
//  last one, and it doesn't.
//

import SwiftUI
import SwiftData

struct AskSetupView: View {

    var initialQuestion: String = ""
    /// Set when this is presented as a sheet rather than pushed.
    var showsDoneButton = false

    @Query private var gear: [Gear]
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss

    @State private var question = ""
    @State private var entries: [Exchange] = []
    @State private var pending: AIError?
    @State private var isAsking = false
    @State private var task: Task<Void, Never>?
    @State private var hasSeededQuestion = false

    private struct Exchange: Identifiable {
        let id = UUID()
        let question: String
        let answer: SetupAnswer
    }

    private let suggestions = [
        "What should I upgrade first?",
        "What am I missing?",
        "Do I have enough USB-C chargers?",
        "What's becoming obsolete?",
        "What could I get rid of?"
    ]

    var body: some View {
        let digest = SetupDigest(gear: gear)

        List {
            Section {
                TextField("Ask about your setup…", text: $question, axis: .vertical)
                    .lineLimit(1...4)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.go)
                    .onSubmit { ask(digest: digest) }

                Button("Ask") { ask(digest: digest) }
                    .disabled(question.trimmed.isEmpty || isAsking || !dependencies.ai.isConfigured)
            } footer: {
                Text("setup answers from the parts of your inventory relevant to the question. Serial numbers are never included.")
            }

            if isAsking {
                Section { AIThinkingView() }
            }

            if let pending {
                Section {
                    AIErrorView(error: pending, retry: { ask(digest: digest) })
                }
            }

            if entries.isEmpty && !isAsking {
                Section("Try asking") {
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button {
                            question = suggestion
                            ask(digest: digest)
                        } label: {
                            Label(suggestion, systemImage: "arrow.up.right")
                                .font(.subheadline)
                        }
                    }
                }
            }

            ForEach(entries) { entry in
                Section {
                    Text(entry.answer.answer)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)

                    if let limitation = entry.answer.limitation {
                        Label {
                            Text(limitation)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(.secondary)
                        }
                    }

                    let related = entry.answer.relatedGearIDs.compactMap { digest.snapshot(for: $0) }
                    ForEach(related) { item in
                        NavigationLink(value: GearRoute.gear(item.id)) {
                            GearRow(gear: item, status: digest.assessment(for: item.id)?.status)
                        }
                    }

                    AIAttributionFooter(confidence: entry.answer.confidence)
                } header: {
                    Text(entry.question)
                        .textCase(nil)
                }
            }
        }
        .navigationTitle("Ask setup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            guard !hasSeededQuestion else { return }
            hasSeededQuestion = true
            question = initialQuestion
        }
        .onDisappear { task?.cancel() }
    }

    private func ask(digest: SetupDigest) {
        let text = question.trimmed
        guard !text.isEmpty, dependencies.ai.isConfigured else { return }

        task?.cancel()
        task = Task {
            isAsking = true
            pending = nil
            do {
                let answer = try await dependencies.ai.answer(
                    question: text,
                    inventory: digest.inventory,
                    assessments: digest.assessments
                )
                // Newest first: the answer you just waited for should not be at
                // the bottom of a list you have to scroll to find.
                entries.insert(Exchange(question: text, answer: answer), at: 0)
                question = ""
            } catch let error as AIError {
                if error != .cancelled { pending = error }
            } catch {
                pending = .allProvidersFailed
            }
            isAsking = false
        }
    }
}

#Preview {
    NavigationStack {
        AskSetupView()
    }
    .modelContainer(PreviewData.container)
    .environment(AppDependencies.preview())
}
