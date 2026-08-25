//
//  SettingsView.swift
//  setup
//
//  A conventional settings hierarchy, built from `Form`, `Section` and
//  `NavigationLink`. Nothing here is custom, because nothing here should be:
//  people already know how iOS settings work, and every deviation is something
//  they have to learn for no benefit.
//
//  Presented as a sheet rather than pushed, so it can be reached from any screen
//  that needs it — including from the middle of an AI feature that just told the
//  person a key is missing.
//

import SwiftUI
import SwiftData

struct SettingsView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.persistenceIsEphemeral) private var isEphemeral
    @Environment(AppDependencies.self) private var dependencies

    @AppStorage(PreferenceKey.appearance) private var appearanceRaw = AppAppearance.system.rawValue

    var body: some View {
        NavigationStack {
            Form {
                if isEphemeral {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Running without saving")
                                Text("setup couldn't open its storage, so anything you add now will be lost when you quit. Export before you close the app.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                Section {
                    NavigationLink {
                        AISettingsView()
                    } label: {
                        LabeledContent {
                            Text(aiSummary)
                                .foregroundStyle(.secondary)
                        } label: {
                            Label("AI", systemImage: "sparkles")
                        }
                    }
                } footer: {
                    Text("setup works fully without AI. Adding a key turns on insights, questions and purchase advice.")
                }

                Section {
                    Picker(selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { option in
                            Text(option.displayName).tag(option.rawValue)
                        }
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }

                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        Label("Notifications", systemImage: "bell")
                    }
                }

                Section {
                    NavigationLink {
                        DataSettingsView()
                    } label: {
                        Label("Data", systemImage: "externaldrive")
                    }

                    NavigationLink {
                        PrivacySettingsView()
                    } label: {
                        Label("Privacy", systemImage: "hand.raised")
                    }
                }

                Section {
                    LabeledContent("Version", value: Self.versionString)
                    NavigationLink {
                        AboutView()
                    } label: {
                        Label("About setup", systemImage: "info.circle")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var aiSummary: String {
        dependencies.ai.isConfigured
            ? String(localized: "On")
            : String(localized: "Not set up")
    }

    static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
        .modelContainer(PreviewData.container)
        .environment(AppDependencies.preview())
}
