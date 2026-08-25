//
//  GearEditorView.swift
//  setup
//
//  One form, used to add and to edit.
//
//  Adding something is the most frequent thing a person does here, so the form
//  asks for one thing — a name — and treats everything else as optional. A
//  twenty-field wall on the way in is how inventories end up empty.
//
//  The AI lookup sits at the top as an offer, not a gate. It fills only blank
//  fields, shows what it filled, and the person sees every value before anything
//  is saved.
//

import SwiftUI
import SwiftData
import PhotosUI

struct GearEditorView: View {

    /// `nil` creates; anything else edits in place.
    var gear: Gear?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDependencies.self) private var dependencies

    @State private var draft = GearDraft()
    @State private var hasLoadedDraft = false
    @State private var photoItem: PhotosPickerItem?
    @State private var identification: IdentificationState = .idle
    @State private var lookupQuery = ""
    @State private var hasSaved = false

    @ScaledMetric(relativeTo: .body) private var thumbnailSize: CGFloat = 60

    private enum IdentificationState {
        case idle
        case loading
        case applied(ProductIdentification)
        case failed(AIError)
    }

    private var isEditing: Bool { gear != nil }

    private var repository: GearRepository {
        GearRepository(context: modelContext)
    }

    var body: some View {
        NavigationStack {
            Form {
                if !isEditing {
                    lookupSection
                }
                basicsSection
                classificationSection
                connectorsSection
                conditionSection
                purchaseSection
                detailsSection
                photoSection
            }
            .navigationTitle(isEditing ? "Edit" : "Add Equipment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!draft.isValid)
                }
            }
            .task {
                // Loaded once. Re-seeding on every appearance would discard edits
                // when the sheet redraws.
                guard !hasLoadedDraft else { return }
                if let gear { draft = GearDraft(gear: gear) }
                hasLoadedDraft = true
            }
            .onChange(of: photoItem) { _, newValue in
                Task { await loadPhoto(newValue) }
            }
            .sensoryFeedback(SetupFeedback.saved.sensoryFeedback, trigger: hasSaved)
        }
    }

    // MARK: Lookup

    @ViewBuilder
    private var lookupSection: some View {
        Section {
            switch identification {
            case .idle, .failed:
                HStack {
                    TextField("Product name", text: $lookupQuery)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { startLookup() }
                    Button("Look Up") { startLookup() }
                        .buttonStyle(.borderless)
                        .disabled(lookupQuery.trimmed.isEmpty || !dependencies.ai.isConfigured)
                }
                if case .failed(let error) = identification {
                    AIErrorView(error: error, retry: { startLookup() })
                }

            case .loading:
                AIThinkingView(label: "Looking up \(lookupQuery.trimmed)…")

            case .applied(let result):
                VStack(alignment: .leading, spacing: 6) {
                    Label("Filled in from a suggestion", systemImage: "sparkles")
                        .font(.subheadline)
                    if let caveat = result.caveat {
                        Text(caveat)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Check the fields below before saving.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("Start from a product")
        } footer: {
            if dependencies.ai.isConfigured {
                Text("Optional. setup will suggest the details and you confirm them. Nothing is saved until you tap Save.")
            } else {
                Text("Set up an AI provider in Settings to fill these in from a product name. Everything below works without it.")
            }
        }
    }

    // MARK: Fields

    private var basicsSection: some View {
        Section("Name") {
            TextField("What do you call it?", text: $draft.name)
                .textInputAutocapitalization(.words)
            TextField("Brand", text: $draft.brand)
                .textInputAutocapitalization(.words)
            TextField("Model", text: $draft.modelIdentifier)
                .textInputAutocapitalization(.words)
        }
    }

    private var classificationSection: some View {
        Section {
            Picker("Category", selection: categoryBinding) {
                ForEach(CategoryGroup.allCases) { group in
                    Section(group.displayName) {
                        ForEach(group.categories) { category in
                            Label(category.displayName, systemImage: category.symbolName)
                                .tag(category)
                        }
                    }
                }
            }
            .pickerStyle(.navigationLink)

            Picker("Type", selection: kindBinding) {
                ForEach(GearKind.allCases, id: \.self) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .pickerStyle(.segmented)
        } footer: {
            Text("Devices do things on their own. Accessories serve them. It only affects how setup counts and talks about it.")
        }
    }

    private var connectorsSection: some View {
        Section {
            NavigationLink {
                ConnectorPickerView(selection: $draft.connectors)
            } label: {
                LabeledContent("Connects over") {
                    Text(connectorSummary)
                        .foregroundStyle(.secondary)
                }
            }
        } footer: {
            Text("This is what setup uses to work out what plugs into what, and what you have nothing to charge.")
        }
    }

    private var conditionSection: some View {
        Section {
            Picker("Condition", selection: $draft.condition) {
                ForEach(GearCondition.allCases) { condition in
                    VStack(alignment: .leading) {
                        Text(condition.displayName)
                        Text(condition.detail)
                    }
                    .tag(condition)
                }
            }
            .pickerStyle(.navigationLink)
        } footer: {
            Text("Your judgement counts for more than age here. You can see the thing; setup can't.")
        }
    }

    private var purchaseSection: some View {
        Section("Purchase") {
            Toggle("I know when I got it", isOn: $draft.hasPurchaseDate)
            if draft.hasPurchaseDate {
                DatePicker(
                    "Purchased",
                    selection: $draft.purchaseDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
            }

            HStack {
                Text("Price")
                Spacer()
                TextField("Optional", text: $draft.priceText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                Text(draft.currencyCode)
                    .foregroundStyle(.secondary)
            }

            Toggle("Has a warranty", isOn: $draft.hasWarranty)
            if draft.hasWarranty {
                DatePicker(
                    "Warranty ends",
                    selection: $draft.warrantyExpiry,
                    displayedComponents: .date
                )
            }
        }
    }

    private var detailsSection: some View {
        Section {
            DisclosureGroup("More details") {
                TextField("Where you keep it", text: $draft.location)
                    .textInputAutocapitalization(.sentences)

                Toggle("Set my own service life", isOn: $draft.usesCustomServiceLife)
                if draft.usesCustomServiceLife {
                    Stepper(
                        "Expect it to last \(draft.serviceLifeYears) \(draft.serviceLifeYears == 1 ? "year" : "years")",
                        value: $draft.serviceLifeYears,
                        in: 1...20
                    )
                }

                TextField("Serial number", text: $draft.serialNumber)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Anything worth remembering", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...6)
                }
            }
        } footer: {
            Text("Serial numbers stay on this device and are never sent to an AI provider.")
        }
    }

    private var photoSection: some View {
        Section {
            HStack(spacing: 14) {
                GearThumbnail(imageData: draft.imageData, symbolName: draft.category.symbolName)
                    .frame(width: thumbnailSize, height: thumbnailSize)

                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Text(draft.imageData == nil ? "Add a Photo" : "Change Photo")
                }

                Spacer(minLength: 0)

                if draft.imageData != nil {
                    Button("Remove", role: .destructive) {
                        draft.imageData = nil
                        photoItem = nil
                    }
                    .font(.subheadline)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: Bindings

    private var categoryBinding: Binding<GearCategory> {
        Binding(get: { draft.category }, set: { draft.setCategory($0) })
    }

    private var kindBinding: Binding<GearKind> {
        Binding(get: { draft.kind }, set: { draft.setKind($0) })
    }

    private var connectorSummary: String {
        switch draft.connectors.count {
        case 0: String(localized: "None")
        case 1...2: draft.connectors.map(\.displayName).sorted().joined(separator: ", ")
        default: "\(draft.connectors.count) selected"
        }
    }

    // MARK: Actions

    private func startLookup() {
        let query = lookupQuery.trimmed
        guard !query.isEmpty, dependencies.ai.isConfigured else { return }
        Task {
            identification = .loading
            do {
                let result = try await dependencies.ai.identify(product: query)
                draft.apply(result)
                identification = .applied(result)
            } catch let error as AIError {
                identification = .failed(error)
            } catch {
                identification = .failed(.allProvidersFailed)
            }
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        draft.imageData = GearImage.prepared(from: data)
    }

    private func save() {
        guard draft.isValid else { return }
        if let gear {
            draft.apply(to: gear)
            repository.save()
        } else {
            repository.insert(draft.makeGear())
        }
        hasSaved = true
        dismiss()
    }
}

// MARK: - Add

/// Adding is the same form with nothing in it. Kept as its own name because that
/// is what the rest of the app is asking for when it presents this.
struct AddGearView: View {
    var body: some View {
        GearEditorView(gear: nil)
    }
}

#Preview("Add") {
    AddGearView()
        .modelContainer(PreviewData.container)
        .environment(AppDependencies.preview())
}
