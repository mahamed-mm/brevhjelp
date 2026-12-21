import CoreGraphics
import UIKit

/// Renders synthetic letter text into a page image. Copy of the RecognitionTests helper
/// (test targets cannot share sources, plan ruling), adapted to take any text.
enum RenderedPages {
  static func page(text: String) -> CGImage {
    let size = CGSize(width: 1240, height: 1754)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      let attributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 30),
        .foregroundColor: UIColor.black,
      ]
      (text as NSString).draw(
        in: CGRect(x: 90, y: 90, width: size.width - 180, height: size.height - 180),
        withAttributes: attributes)
    }
    return image.cgImage!
  }
}
