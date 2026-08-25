//
//  Formatters.swift
//  setup
//

import Foundation

enum SetupFormat {

    /// The currency an item was bought in, falling back to the device's own locale.
    static func currencyCode(for gear: GearSnapshot) -> String {
        gear.currencyCode ?? Locale.current.currency?.identifier ?? "USD"
    }

    static var defaultCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    static func price(_ amount: Double, code: String) -> String {
        amount.formatted(.currency(code: code))
    }

    /// An approximate total. Shown with "about" wherever it appears, because items
    /// without a recorded price are simply missing from it.
    static func approximateTotal(_ inventory: [GearSnapshot]) -> (amount: Double, code: String, itemsCounted: Int)? {
        let priced = inventory.filter { ($0.purchasePrice ?? 0) > 0 }
        guard !priced.isEmpty else { return nil }
        let code = priced.first?.currencyCode ?? defaultCurrencyCode
        let total = priced.reduce(0.0) { $0 + ($1.purchasePrice ?? 0) }
        return (total, code, priced.count)
    }

    static func relativeDate(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }
}
