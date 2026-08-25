//
//  AISettingsView.swift
//  setup
//
//  Where a person puts their own API key.
//
//  Keys go into the keychain and are never shown again — the field reports that a
//  key is saved rather than redisplaying it, because a settings screen is exactly
//  where a secret gets read over a shoulder.
//
//  The provider names appear here and nowhere else in the app. In use, a person
//  should never learn which service answered, only whether one did.
//

import SwiftUI

struct AISettingsView: View {

    @Environment(AppDependencies.self) private var dependencies

    @AppStorage(PreferenceKey.claudeModel) private var claudeModel = ClaudeProvider.defaultModel
    @AppStorage(PreferenceKey.groqModel) private var groqModel = GroqProvider.defaultModel

    @State private var claudeKey = ""
    @State private var groqKey = ""
    @State private var saveError: String?

    var body: some View {
        Form {
            Section {
                ProviderKeyRow(
                    provider: .claude,
                    role: String(localized: "Primary"),
                    key: $claudeKey,
                    hasSavedKey: dependencies.credentials.hasKey(for: .claude),
                    onSave: { save(claudeKey, for: .claude) },
                    onRemove: { save(nil, for: .claude) }
                )
            } header: {
                Text("Claude")
            } footer: {
                Text("Used first for every AI feature.")
            }

            Section {
                ProviderKeyRow(
                    provider: .groq,
                    role: String(localized: "Fallback"),
                    key: $groqKey,
                    hasSavedKey: dependencies.credentials.hasKey(for: .groq),
                    onSave: { save(groqKey, for: .groq) },
                    onRemove: { save(nil, for: .groq) }
                )
            } header: {
                Text("Groq")
            } footer: {
                Text("Used only if Claude can't be reached. Optional — setup works with just one provider, or with none.")
            }

            if let saveError {
                Section {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Picker("Claude model", selection: $claudeModel) {
                    ForEach(ClaudeProvider.selectableModels, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                TextField("Groq model", text: $groqModel)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            } header: {
                Text("Models")
            } footer: {
                Text("Leave these alone unless you have a reason. Groq's model names change from time to time; if requests start failing, check the name against your Groq console.")
            }

            Section {
                NavigationLink {
                    DeveloperView()
                } label: {
                    Label("Developer", systemImage: "wrench.and.screwdriver")
                }
            } footer: {
                Text("Shows what the last request contained and which provider answered. Useful when something isn't working.")
            }
        }
        .navigationTitle("AI")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: claudeModel) { _, _ in reloadProviders() }
        .onChange(of: groqModel) { _, _ in reloadProviders() }
    }

    private func save(_ key: String?, for provider: AIProviderID) {
        do {
            try dependencies.credentials.setKey(key, for: provider)
            saveError = nil
            // The field is cleared immediately: the value now lives in the
            // keychain, and keeping a copy in view state serves nobody.
            switch provider {
            case .claude: claudeKey = ""
            case .groq: groqKey = ""
            }
            dependencies.ai.refreshStatus()
        } catch {
            saveError = String(localized: "That key couldn't be saved to the keychain. Try again.")
        }
    }

    private func reloadProviders() {
        dependencies.reloadProviders(claudeModel: claudeModel, groqModel: groqModel)
    }
}

// MARK: - Row

private struct ProviderKeyRow: View {
    let provider: AIProviderID
    let role: String
    @Binding var key: String
    let hasSavedKey: Bool
    let onSave: () -> Void
    let onRemove: () -> Void

    @State private var showsRemoveConfirmation = false

    var body: some View {
        LabeledContent("Role", value: role)

        if hasSavedKey {
            LabeledContent("API key") {
                Label("Saved", systemImage: "checkmark.circle")
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(.secondary)
            }
            Button("Remove Key", role: .destructive) {
                showsRemoveConfirmation = true
            }
            .confirmationDialog(
                "Remove your \(provider.displayName) key?",
                isPresented: $showsRemoveConfirmation,
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive, action: onRemove)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("AI features that rely on it will stop working. Everything else in setup is unaffected.")
            }
        } else {
            SecureField("Paste your API key", text: $key)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .onSubmit(onSave)

            Button("Save Key", action: onSave)
                .disabled(key.trimmed.isEmpty)

            if let url = provider.consoleURL {
                Link(destination: url) {
                    Label("Get a key from \(provider.displayName)", systemImage: "arrow.up.right.square")
                }
                .font(.subheadline)
            }
        }
    }
}

#Preview {
    NavigationStack {
        AISettingsView()
    }
    .environment(AppDependencies.preview())
}
