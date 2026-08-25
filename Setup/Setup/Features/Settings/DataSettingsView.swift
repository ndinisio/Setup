//
//  DataSettingsView.swift
//  setup
//
//  Getting the inventory out, back in, and away.
//
//  Export writes plain JSON that opens in any text editor. Import merges by id
//  and never overwrites. Deleting everything is behind a confirmation and says
//  exactly what it will take.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DataSettingsView: View {

    @Query private var gear: [Gear]
    @Environment(\.modelContext) private var modelContext

    @State private var exportURL: URL?
    @State private var isImporting = false
    @State private var importMessage: String?
    @State private var showsDeleteConfirmation = false
    @State private var showsSampleRemoveConfirmation = false

    private var repository: GearRepository {
        GearRepository(context: modelContext)
    }

    private var sampleCount: Int {
        gear.filter(\.isSample).count
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Items", value: "\(gear.count)")
                LabeledContent("Devices", value: "\(gear.filter { $0.kind == .device }.count)")
                LabeledContent("Accessories", value: "\(gear.filter { $0.kind == .accessory }.count)")
            }

            Section {
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("Export Setup", systemImage: "square.and.arrow.up")
                    }
                } else {
                    Label("Export Setup", systemImage: "square.and.arrow.up")
                        .foregroundStyle(.secondary)
                }

                Button {
                    isImporting = true
                } label: {
                    Label("Import Setup", systemImage: "square.and.arrow.down")
                }
            } header: {
                Text("Backup")
            } footer: {
                Text("Exports as JSON, including serial numbers, so it's a complete copy. Importing adds anything not already in your setup and never overwrites what's there.")
            }

            if let importMessage {
                Section {
                    Label(importMessage, systemImage: "checkmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if sampleCount > 0 {
                Section {
                    Button("Remove Example Setup", role: .destructive) {
                        showsSampleRemoveConfirmation = true
                    }
                } header: {
                    Text("Example setup")
                } footer: {
                    Text("\(sampleCount) items in your setup came from the example. Removing them leaves everything you added untouched.")
                }
            } else if gear.isEmpty {
                Section {
                    Button("Add Example Setup") {
                        repository.insertSampleSetup()
                    }
                } footer: {
                    Text("Adds eight clearly-marked example items so you can see how setup works.")
                }
            }

            Section {
                Button("Delete Everything", role: .destructive) {
                    showsDeleteConfirmation = true
                }
                .disabled(gear.isEmpty)
            } footer: {
                Text("Removes every item from this device. Export first if you might want it back.")
            }
        }
        .navigationTitle("Data")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: gear.count) {
            exportURL = makeExportFile()
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .confirmationDialog(
            "Delete your whole setup?",
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete \(gear.count) Items", role: .destructive) {
                repository.deleteEverything()
                importMessage = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
        .confirmationDialog(
            "Remove the example setup?",
            isPresented: $showsSampleRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove \(sampleCount) Items", role: .destructive) {
                repository.removeSampleSetup()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Only the example items are removed. Anything you added stays.")
        }
    }

    // MARK: Export

    /// Written to the temporary directory, which the system clears on its own.
    private func makeExportFile() -> URL? {
        guard !gear.isEmpty, let data = try? repository.exportArchive() else { return nil }
        let name = "setup-\(Date().formatted(.iso8601.year().month().day())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        return url
    }

    // MARK: Import

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure:
            importMessage = String(localized: "That file couldn't be opened.")

        case .success(let urls):
            guard let url = urls.first else { return }

            // A file chosen from outside the app's own container needs its
            // security scope opened before it can be read.
            let needsScope = url.startAccessingSecurityScopedResource()
            defer { if needsScope { url.stopAccessingSecurityScopedResource() } }

            guard let data = try? Data(contentsOf: url) else {
                importMessage = String(localized: "That file couldn't be read.")
                return
            }
            guard let archive = try? SetupArchive.read(from: data) else {
                importMessage = String(localized: "That doesn't look like a setup export.")
                return
            }
            importMessage = repository.importArchive(archive).summary
        }
    }
}

#Preview {
    NavigationStack {
        DataSettingsView()
    }
    .modelContainer(PreviewData.container)
}
