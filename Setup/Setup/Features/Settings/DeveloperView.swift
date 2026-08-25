//
//  DeveloperView.swift
//  setup
//
//  The only screen in the app that names a provider or shows a failure verbatim.
//
//  Everywhere else a person is told "AI is temporarily unavailable" and given
//  something to do about it. Here — behind two taps in Settings, where someone has
//  gone looking — the actual attempt chain is visible, because that is what makes
//  a misconfiguration diagnosable.
//

import SwiftUI

struct DeveloperView: View {

    @Environment(AppDependencies.self) private var dependencies

    var body: some View {
        Form {
            Section("Providers") {
                ForEach(AIProviderID.allCases, id: \.self) { provider in
                    LabeledContent(provider.displayName) {
                        Text(dependencies.ai.status[provider]?.displayName ?? AIProviderStatus.notConfigured.displayName)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let transcript = dependencies.ai.lastTranscript {
                Section("Last request") {
                    LabeledContent("When", value: transcript.date.formatted(date: .abbreviated, time: .standard))
                    LabeledContent("Answered by", value: transcript.providerUsed?.displayName ?? "—")
                    if let model = transcript.model {
                        LabeledContent("Model", value: model)
                    }
                    LabeledContent("Took", value: String(format: "%.1fs", transcript.durationSeconds))
                    LabeledContent("Items in context", value: "\(transcript.contextItemCount)")
                    LabeledContent("Items withheld", value: "\(transcript.contextOmittedCount)")
                    LabeledContent("Prompt size", value: "\(transcript.promptCharacterCount) characters")
                    if let usage = transcript.usage {
                        LabeledContent("Tokens in", value: "\(usage.inputTokens)")
                        LabeledContent("Tokens out", value: "\(usage.outputTokens)")
                    }
                }

                Section("Attempts") {
                    ForEach(Array(transcript.attempts.enumerated()), id: \.offset) { _, attempt in
                        Text(attempt)
                            .font(.footnote.monospaced())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let failure = transcript.failure {
                    Section("Failure") {
                        Text(failure)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Section {
                    Text("No AI request has been made yet in this session.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Developer")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { DeveloperView() }
        .environment(AppDependencies.preview())
}
