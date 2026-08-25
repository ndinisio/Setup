//
//  GearRow.swift
//  setup
//
//  One item in a list. Name first, everything else subordinate — and the status
//  only when it is actually saying something, so a healthy setup shows a calm list
//  rather than a wall of ticks.
//

import SwiftUI

struct GearRow: View {
    let gear: GearSnapshot
    var status: LifecycleStatus?
    var showsCategoryIcon: Bool = true

    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 28

    var body: some View {
        HStack(spacing: 12) {
            if showsCategoryIcon {
                Image(systemName: gear.category.symbolName)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(width: iconWidth)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(gear.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(gear.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if gear.isFavorite {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Favourite"))
            }

            // Only shown once there is something to say. An "excellent" badge on
            // every row is noise that makes the two rows that matter invisible.
            if let status, status >= .monitor {
                LifecycleStatusIndicator(status: status)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    List {
        GearRow(gear: PreviewData.laptop, status: .excellent)
        GearRow(gear: PreviewData.drive, status: .overdue)
    }
}
