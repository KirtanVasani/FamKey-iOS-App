import UIKit

/// Turns a chosen photo into a small square JPEG, so it fits in the family's data and loads fast.
enum AvatarImage {
    static let side: CGFloat = 320
    /// Firestore documents are capped at 1 MB; the security rules allow photos up to 300 KB.
    static let maxBytes = 250_000

    static func prepared(from image: UIImage) -> Data? {
        let shortest = min(image.size.width, image.size.height)
        guard shortest > 0 else { return nil }
        // Crop the middle square, then shrink it.
        let scale = side / shortest
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
        for quality in [0.8, 0.6, 0.4] {
            if let data = square.jpegData(compressionQuality: quality), data.count <= maxBytes {
                return data
            }
        }
        return nil
    }

    static func prepared(from data: Data) -> Data? {
        UIImage(data: data).flatMap(prepared(from:))
    }
}
