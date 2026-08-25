//
//  GearImage.swift
//  setup
//
//  Photos are stored small.
//
//  A photo of a laptop on a desk is an aide-mémoire, not a photograph anyone will
//  print. Storing an original at full camera resolution would put tens of
//  megabytes into the store for a thumbnail nobody sees larger than 76 points.
//

import UIKit

enum GearImage {

    static func prepared(from data: Data, maxDimension: CGFloat = 1024, quality: CGFloat = 0.8) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > maxDimension else {
            return image.jpegData(compressionQuality: quality)
        }

        let scale = maxDimension / longestSide
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
