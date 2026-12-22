import SwiftUI
import Testing

/// A view as it is drawn on white, for tests that ask where things end up on the screen.
@MainActor struct Drawing {
  let size: CGSize
  private let pixels: [UInt8]

  init(width: CGFloat, @ViewBuilder _ content: () -> some View) throws {
    let renderer = ImageRenderer(
      content: content()
        .frame(width: width, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .background(.white)
        .environment(\.colorScheme, .light))
    renderer.scale = 1
    let image = try #require(renderer.cgImage)
    size = CGSize(width: image.width, height: image.height)
    var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
    pixels.withUnsafeMutableBytes { bytes in
      CGContext(
        data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
        bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
        .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    self.pixels = pixels
  }

  enum Ink {
    /// Text.
    case black
    /// The chip of a test.
    case red
  }

  /// The smallest box around everything of that colour, or nil when there is none.
  func box(_ ink: Ink, in area: CGRect = .infinite) -> CGRect? {
    var box = CGRect.null
    for y in 0..<Int(size.height) {
      for x in 0..<Int(size.width) where area.contains(CGPoint(x: x, y: y)) {
        let pixel = (y * Int(size.width) + x) * 4
        let (red, green, blue) = (pixels[pixel], pixels[pixel + 1], pixels[pixel + 2])
        let isInk =
          switch ink {
          case .black: red < 100 && green < 100 && blue < 100
          case .red: red > 200 && green < 80 && blue < 80
          }
        if isInk { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) }
      }
    }
    return box.isNull ? nil : box
  }

  /// The boxes of that colour from top to bottom, where an empty row of pixels parts two boxes.
  func rows(_ ink: Ink) -> [CGRect] {
    var rows: [CGRect] = []
    for y in 0..<Int(size.height) {
      guard let row = box(ink, in: CGRect(x: 0, y: CGFloat(y), width: size.width, height: 1))
      else { continue }
      if let last = rows.last, last.maxY == row.minY {
        rows[rows.count - 1] = last.union(row)
      } else {
        rows.append(row)
      }
    }
    return rows
  }
}

@available(iOS 18, *)
private final class DrawnLayouts {
  private(set) var layouts: [Text.Layout] = []
  func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
}

/// The lines in which the view draws one of `texts`, or none when it draws another text or cuts
/// it. A layout does not tell its text, only the place of each character in it.
@available(iOS 18, *)
@MainActor func drawnLines(
  of texts: [String], width: CGFloat, @ViewBuilder _ content: () -> some View
) throws -> [String] {
  let drawn = DrawnLayouts()
  _ = try Drawing(width: width) {
    content().overlayPreferenceValue(Text.LayoutKey.self) { layouts in
      let _ = drawn.store(layouts.map(\.layout))
      Color.clear
    }
  }
  for layout in drawn.layouts {
    let places = layout.map { line in line.flatMap(\.characterIndices) }
    guard let start = places.first?.first, let end = places.last?.last,
      let units = texts.map({ Array($0.utf16) })
        .first(where: { $0.count == start.distance(to: end) + 1 })
    else { continue }
    return places.map { line in
      String(decoding: line.map { units[start.distance(to: $0)] }, as: UTF16.self)
    }
  }
  return []
}
