//
//  GearThumbnail.swift
//  setup
//
//  A photo of the item where there is one, and its category symbol where there
//  isn't. The fallback is deliberately the same shape and weight as the photo, so
//  a mixed grid doesn't look half-finished.
//

import SwiftUI
import UIKit

struct GearThumbnail: View {
    let imageData: Data?
    let symbolName: String
    var cornerRadius: CGFloat = 12

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.quaternary)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let imageData, let image = UIImage(data: imageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: symbolName)
                        .font(.title)
                        .foregroundStyle(.secondary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            // The photo is decoration beside a name that already says what this is.
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        GearThumbnail(imageData: nil, symbolName: "laptopcomputer")
        GearThumbnail(imageData: nil, symbolName: "headphones")
    }
    .frame(height: 120)
    .padding()
}
