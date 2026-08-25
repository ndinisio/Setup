//
//  InventorySearch.swift
//  setup
//
//  Matching, kept out of the views so it can be tested directly.
//
//  Everything a person might reasonably type is searched: names, brands, models,
//  categories, the group a category sits in, where they keep it, their own notes,
//  and connector names — so "USB-C" and "thunderbolt" find hardware even when
//  neither word appears in any name.
//

import Foundation

enum InventorySearch {

    /// Filters and ranks. Ranking matters more than it looks: a person typing
    /// "mac" wants their Mac first, not a MagSafe cable that happens to match.
    static func results(for query: String, in inventory: [GearSnapshot]) -> [GearSnapshot] {
        let terms = normalise(query)
        guard !terms.isEmpty else { return inventory }

        return inventory
            .compactMap { item -> (item: GearSnapshot, score: Int)? in
                let score = score(item, terms: terms)
                return score > 0 ? (item, score) : nil
            }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.item.name.localizedCaseInsensitiveCompare(rhs.item.name) == .orderedAscending
            }
            .map(\.item)
    }

    /// Every term must match something, so a two-word query narrows rather than widens.
    private static func score(_ item: GearSnapshot, terms: [String]) -> Int {
        var total = 0
        for term in terms {
            let termScore = score(item, term: term)
            guard termScore > 0 else { return 0 }
            total += termScore
        }
        return total
    }

    private static func score(_ item: GearSnapshot, term: String) -> Int {
        let name = item.name.lowercased()
        if name == term { return 120 }
        if name.hasPrefix(term) { return 90 }
        if name.contains(term) { return 70 }
        if item.brand.lowercased().contains(term) { return 50 }
        if item.modelIdentifier.lowercased().contains(term) { return 45 }
        if item.category.displayName.lowercased().contains(term) { return 35 }
        if item.group.displayName.lowercased().contains(term) { return 25 }
        if item.connectors.contains(where: { $0.displayName.lowercased().contains(term) }) { return 20 }
        if item.location.lowercased().contains(term) { return 15 }
        if item.notes.lowercased().contains(term) { return 10 }
        return 0
    }

    private static func normalise(_ query: String) -> [String] {
        query
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .map { $0.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "-"))) }
            .filter { !$0.isEmpty }
    }
}
