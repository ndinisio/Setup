//
//  SetupHealthView.swift
//  setup
//
//  Five dimensions, each with a rating and a reason. No score.
//
//  "87 out of 100" implies a calculation precise enough to defend, and no honest
//  calculation of a person's technology is. Named dimensions say more and claim
//  less — and each one is followed by the sentence explaining it, because a rating
//  nobody can interrogate is decoration.
//

import SwiftUI

struct SetupHealthView: View {
    let digest: SetupDigest

    var body: some View {
        List {
            Section {
                ForEach(digest.health.dimensions) { dimension in
                    DimensionRow(dimension: dimension)
                }
            } footer: {
                Text("Worked out on this device from what you've recorded. No AI involved, and nothing here leaves your iPhone.")
            }

            if !digest.findings.isEmpty {
                Section("What stood out") {
                    ForEach(digest.findings) { finding in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(finding.title)
                            Text(finding.detail)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            if let total = SetupFormat.approximateTotal(digest.inventory) {
                Section {
                    LabeledContent("Recorded value") {
                        Text(SetupFormat.price(total.amount, code: total.code))
                    }
                } footer: {
                    Text("Adds up what you paid for the \(total.itemsCounted) of \(digest.inventory.count) items with a price recorded. It isn't what they're worth now.")
                }
            }
        }
        .navigationTitle("Setup Health")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DimensionRow: View {
    let dimension: HealthDimension

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(dimension.axis.displayName)
                    .font(.body)
                Spacer(minLength: 12)
                HealthRatingLabel(rating: dimension.rating)
                    .font(.subheadline)
                    .labelStyle(.titleAndIcon)
            }
            Text(dimension.reason)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(dimension.axis.displayName): \(dimension.rating.displayName). \(dimension.reason)"))
    }
}

#Preview {
    NavigationStack {
        SetupHealthView(digest: PreviewData.digest)
    }
}
