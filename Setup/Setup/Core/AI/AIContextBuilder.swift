//
//  AIContextBuilder.swift
//  setup
//
//  Chooses what leaves the device.
//
//  Sending the whole inventory with every question would be easy and wrong: it
//  costs tokens, adds latency, widens the privacy exposure and gives the model
//  more room to talk about things nobody asked about. This file decides what is
//  actually relevant to one question and sends only that.
//
//  Three rules hold everywhere:
//
//  1. Serial numbers cannot be sent. `GearSnapshot` has no field for one.
//  2. Prices are sent only when the question is about money.
//  3. Where items are left out, the model is told how many, so it never mistakes
//     a filtered view for the whole setup.
//

import Foundation

// MARK: - Focus

enum AIContextFocus: Sendable {
    /// An insight about one item, seen against the rest of the setup.
    case item(UUID)
    /// Advice about something the person is thinking of buying.
    case purchase(query: String)
    /// A free-form question.
    case question(String)

    var freeText: String {
        switch self {
        case .item: ""
        case .purchase(let query): query
        case .question(let text): text
        }
    }
}

// MARK: - Result

struct AIContext: Sendable {
    /// The block of text that becomes the first half of the user message.
    var text: String
    /// Exactly which items were described. A response may only refer to these —
    /// anything else it names is a fabrication and gets dropped.
    var includedIDs: Set<UUID>
    var includedCount: Int
    var omittedCount: Int
}

// MARK: - Builder

struct AIContextBuilder: Sendable {

    /// The most items to describe in one request. Beyond this, relevance ranking
    /// decides and the remainder is summarised as a count.
    var maxItems: Int = 40

    init(maxItems: Int = 40) {
        self.maxItems = maxItems
    }

    func build(
        focus: AIContextFocus,
        inventory: [GearSnapshot],
        assessments: [UUID: LifecycleAssessment] = [:],
        asOf now: Date = Date()
    ) -> AIContext {

        guard !inventory.isEmpty else {
            return AIContext(
                text: "The person has not recorded anything in their setup yet.",
                includedIDs: [],
                includedCount: 0,
                omittedCount: 0
            )
        }

        let includePrices = mentionsMoney(focus.freeText)
        let includeLocations = mentionsPlace(focus.freeText)
        let selected = select(focus: focus, inventory: inventory)
        let omitted = inventory.count - selected.count

        var lines: [String] = []
        lines.append("THE PERSON'S SETUP (facts they recorded themselves)")
        lines.append("")
        lines.append(overview(inventory, asOf: now))
        lines.append("")

        if let focusItem = focusedItem(focus: focus, inventory: inventory) {
            lines.append("THE ITEM IN QUESTION")
            lines.append(describe(
                focusItem,
                assessment: assessments[focusItem.id],
                includePrice: includePrices,
                includeLocation: includeLocations,
                includeNotes: true,
                inventory: inventory,
                now: now
            ))
            lines.append("")
        }

        let rest = selected.filter { $0.id != focusedItem(focus: focus, inventory: inventory)?.id }
        if !rest.isEmpty {
            lines.append("RELEVANT ITEMS")
            for item in rest {
                lines.append(describe(
                    item,
                    assessment: assessments[item.id],
                    includePrice: includePrices,
                    includeLocation: includeLocations,
                    includeNotes: false,
                    inventory: inventory,
                    now: now
                ))
            }
            lines.append("")
        }

        if omitted > 0 {
            lines.append("\(omitted) further \(omitted == 1 ? "item" : "items") in this setup are not described above because they are not relevant to this question. Do not assume they do not exist.")
            lines.append("")
        }

        if !includePrices {
            lines.append("Purchase prices were not included, because this question is not about cost. Do not estimate them.")
        }

        return AIContext(
            text: lines.joined(separator: "\n"),
            includedIDs: Set(selected.map(\.id)),
            includedCount: selected.count,
            omittedCount: omitted
        )
    }

    // MARK: Selection

    private func focusedItem(focus: AIContextFocus, inventory: [GearSnapshot]) -> GearSnapshot? {
        guard case .item(let id) = focus else { return nil }
        return inventory.first { $0.id == id }
    }

    /// Ranks the inventory against the question and keeps the top `maxItems`.
    private func select(focus: AIContextFocus, inventory: [GearSnapshot]) -> [GearSnapshot] {
        guard inventory.count > maxItems || !focus.freeText.isEmpty || isItemFocus(focus) else {
            return inventory
        }

        let scored = inventory.map { item in
            (item: item, score: relevance(of: item, to: focus, inventory: inventory))
        }

        let ranked = scored
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                // Stable, meaningful tiebreak: devices before accessories, then newest.
                if lhs.item.kind != rhs.item.kind { return lhs.item.kind == .device }
                return lhs.item.dateAdded > rhs.item.dateAdded
            }

        // Anything scoring zero is genuinely unrelated; drop it rather than pad
        // the request out to `maxItems`.
        let relevant = ranked.filter { $0.score > 0 }
        let kept = relevant.isEmpty ? ranked : relevant
        return Array(kept.prefix(maxItems).map(\.item))
    }

    private func isItemFocus(_ focus: AIContextFocus) -> Bool {
        if case .item = focus { return true }
        return false
    }

    private func relevance(of item: GearSnapshot, to focus: AIContextFocus, inventory: [GearSnapshot]) -> Int {
        var score = 0

        switch focus {
        case .item(let id):
            if item.id == id { return 1_000 }
            guard let subject = inventory.first(where: { $0.id == id }) else { break }
            if subject.linkedGearIDs.contains(item.id) { score += 60 }
            if item.linkedGearIDs.contains(id) { score += 60 }
            if CompatibilityEngine.canConnect(subject, item) { score += 25 }
            if item.category == subject.category { score += 20 }
            if item.group == subject.group { score += 10 }

        case .purchase(let query), .question(let query):
            let terms = keywords(in: query)
            let haystack = item.searchableText.lowercased()
            for term in terms where haystack.contains(term) {
                score += 30
            }
            // A question about buying is nearly always a question about the
            // devices the thing would join, so devices keep a small floor.
            if item.kind == .device { score += 5 }
            if item.isFavorite { score += 3 }
        }

        return score
    }

    /// Words worth matching on. Short and structural words are noise.
    private func keywords(in text: String) -> [String] {
        let stopWords: Set<String> = [
            "the", "a", "an", "and", "or", "but", "for", "with", "without", "should",
            "would", "could", "have", "has", "had", "do", "does", "did", "is", "are",
            "was", "were", "be", "been", "my", "me", "i", "you", "your", "it", "its",
            "this", "that", "these", "those", "to", "of", "in", "on", "at", "by",
            "from", "about", "buy", "get", "need", "want", "new", "any", "some",
            "what", "which", "when", "how", "why", "if", "can", "will", "am"
        ]
        return text
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 && !stopWords.contains($0) }
    }

    // MARK: Rendering

    private func overview(_ inventory: [GearSnapshot], asOf now: Date) -> String {
        let devices = inventory.filter { $0.kind == .device }.count
        let accessories = inventory.count - devices
        let groups = Dictionary(grouping: inventory, by: \.group)
            .sorted { $0.value.count > $1.value.count }
            .prefix(5)
            .map { "\($0.key.displayName) (\($0.value.count))" }
            .joined(separator: ", ")
        return "Overall: \(devices) devices and \(accessories) accessories. Largest areas: \(groups)."
    }

    private func describe(
        _ item: GearSnapshot,
        assessment: LifecycleAssessment?,
        includePrice: Bool,
        includeLocation: Bool,
        includeNotes: Bool,
        inventory: [GearSnapshot],
        now: Date
    ) -> String {
        var parts: [String] = []
        parts.append("- id: \(item.id.uuidString)")
        parts.append("  name: \(item.name)")
        if !item.brand.isEmpty { parts.append("  brand: \(item.brand)") }
        if !item.modelIdentifier.isEmpty { parts.append("  model: \(item.modelIdentifier)") }
        parts.append("  category: \(item.category.displayName) (\(item.kind.displayName.lowercased()))")

        if let age = item.ageInMonths(asOf: now) {
            parts.append("  age: \(LifecycleEngine.formattedAge(months: age)), typical service life \(item.effectiveServiceLifeMonths / 12) years")
        } else {
            parts.append("  age: unknown — no purchase date recorded")
        }

        parts.append("  condition: \(item.condition.displayName) (the owner's own assessment)")

        if !item.connectors.isEmpty {
            parts.append("  connects over: \(item.connectors.map(\.displayName).joined(separator: ", "))")
        }
        if let assessment {
            parts.append("  setup's local assessment: \(assessment.status.displayName)")
        }
        if item.isUnderWarranty(asOf: now), let expiry = item.warrantyExpiry {
            parts.append("  under warranty until: \(expiry.formatted(date: .abbreviated, time: .omitted))")
        }
        if includePrice, let price = item.purchasePrice {
            let code = item.currencyCode ?? Locale.current.currency?.identifier ?? "USD"
            parts.append("  paid: \(price.formatted(.currency(code: code)))")
        }
        if includeLocation, !item.location.isEmpty {
            parts.append("  kept: \(item.location)")
        }
        if includeNotes, !item.notes.isEmpty {
            parts.append("  owner's notes: \(item.notes.prefix(200))")
        }

        let links = item.linkedGearIDs.compactMap { id in
            inventory.first { $0.id == id }?.name
        }
        if !links.isEmpty {
            parts.append("  the owner uses it with: \(links.joined(separator: ", "))")
        }

        return parts.joined(separator: "\n")
    }

    // MARK: Sensitivity

    private func mentionsMoney(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let lowered = text.lowercased()
        let markers = [
            "cost", "price", "pricing", "budget", "spend", "spent", "money", "worth",
            "value", "expensive", "cheap", "afford", "wasting", "waste", "£", "$", "€",
            "insurance", "resale", "sell", "invest"
        ]
        return markers.contains { lowered.contains($0) }
    }

    private func mentionsPlace(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let lowered = text.lowercased()
        let markers = ["desk", "room", "office", "home", "studio", "travel", "bag", "where", "kitchen", "bedroom", "living"]
        return markers.contains { lowered.contains($0) }
    }
}
