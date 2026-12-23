import UIKit

/// Turns a photo picked from the library into a small square JPEG.
/// Centre-crops, scales to 512 px, and keeps the database light.
enum ContactPhoto {
    static let side: CGFloat = 512

    static func process(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        let square = renderer.image { _ in
            let scale = max(side / image.size.width, side / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(
                x: (side - size.width) / 2,
                y: (side - size.height) / 2,
                width: size.width,
                height: size.height
            ))
        }
        return square.jpegData(compressionQuality: 0.82)
    }
}
