//
//  InventoryGrid.swift
//  setup
//
//  The second of two layouts, and it exists for one reason: once items have
//  photos, a grid is genuinely faster to scan than a list. Where there's no photo
//  it falls back to the category symbol rather than an empty frame.
//
//  Columns are adaptive rather than a fixed count, so the same code is right on a
//  small iPhone, a large one, an iPad, and at accessibility text sizes.
//

import SwiftUI

struct InventoryGrid: View {
    let items: [GearSnapshot]
    let assessments: [UUID: LifecycleAssessment]
    /// Photos are looked up on demand rather than carried in every snapshot —
    /// snapshots are rebuilt constantly and must stay small.
    var imageData: (UUID) -> Data? = { _ in nil }

    @ScaledMetric(relativeTo: .body) private var minimumTileWidth: CGFloat = 108

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: minimumTileWidth), spacing: 12)]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(items) { item in
                    NavigationLink(value: GearRoute.gear(item.id)) {
                        GearTile(
                            gear: item,
                            status: assessments[item.id]?.status,
                            imageData: imageData(item.id)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

private struct GearTile: View {
    let gear: GearSnapshot
    var status: LifecycleStatus?
    var imageData: Data?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                GearThumbnail(imageData: imageData, symbolName: gear.category.symbolName)

                if let status, status >= .monitor {
                    LifecycleStatusIndicator(status: status)
                        .padding(6)
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(gear.name)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(gear.category.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        InventoryGrid(items: PreviewData.gear, assessments: [:])
    }
}
