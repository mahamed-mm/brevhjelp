import SwiftUI
import Testing

@testable import PrivacyUI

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
  private(set) var layouts: [(text: Text.Layout, origin: CGPoint)] = []
  func store(_ layouts: [(Text.Layout, CGPoint)]) { self.layouts = layouts }
}

/// The lines in which the view draws `text`, as a person sees them, or none when it draws another
/// text or cuts it. A hyphen that the system adds where it breaks a word is "‐".
@available(iOS 18, *)
@MainActor func drawnLines(
  of text: String, width: CGFloat, @ViewBuilder _ content: () -> some View
) throws -> [String] {
  let drawn = DrawnLayouts()
  _ = try Drawing(width: width) {
    content().overlayPreferenceValue(Text.LayoutKey.self) { layouts in
      GeometryReader { proxy in
        let _ = drawn.store(layouts.map { ($0.layout, proxy[$0.origin]) })
        Color.clear
      }
    }
  }
  // A layout does not tell its text, only the place of each character in it. So the text is found
  // by the lengths of its pieces: one, or one for each piece of the flow.
  func length(_ layout: Text.Layout) -> Int {
    let places = layout.flatMap { $0.flatMap(\.characterIndices) }
    guard !layout.isTruncated, let first = places.min(), let last = places.max() else { return 0 }
    return first.distance(to: last) + 1
  }
  let flow = FlowItem.items(of: [.text(text)]).map { item in
    if case .word(let word) = item.content { (word, item.gap.spaces) } else { ("", 0) }
  }
  for form in [[(LineBreaks.forAWideLine(text), 0)], [(text, 0)], flow] {
    let lengths = form.map(\.0.utf16.count)
    let starts = drawn.layouts.indices.filter { start in
      drawn.layouts[start...].prefix(form.count).map { length($0.text) } == lengths
    }
    guard let start = starts.first else { continue }
    var lines: [(baseline: CGFloat, pieces: [(x: CGFloat, spaces: Int, text: String)])] = []
    for ((layout, origin), (piece, spaces)) in zip(drawn.layouts[start...], form) {
      let units = Array(piece.utf16)
      let first = layout.flatMap { $0.flatMap(\.characterIndices) }.min()!
      for (number, line) in layout.enumerated() {
        var places = line.flatMap(\.characterIndices).map { first.distance(to: $0) }
        let next = layout.dropFirst(number + 1).first?.first?.characterIndices.first
        // The hyphen has the place of the character after it, on the next line.
        let isHyphenated = next != nil && places.last == next.map { first.distance(to: $0) }
        if isHyphenated { places.removeLast() }
        let words =
          String(decoding: places.map { units[$0] }, as: UTF16.self)
          .filter { !["\u{200B}", "\u{2060}", "\u{2066}"].contains($0) } + (isHyphenated ? "‐" : "")
        let baseline = origin.y + line.origin.y
        if number == 0, let above = lines.last, abs(above.baseline - baseline) < 2 {
          lines[lines.count - 1].pieces.append((origin.x, spaces, words))
        } else {
          lines.append((baseline, [(origin.x, 0, words)]))
        }
      }
    }
    return lines.map { line in
      // From left to right, wherever the piece stands in the text.
      line.pieces.sorted { $0.x < $1.x }
        .map { String(repeating: " ", count: $0.spaces) + $0.text }.joined()
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
  }
  return []
}

/// Letter text, and the pieces of it that no line may break when one line can hold them.
struct Letter: Sendable, CustomTestStringConvertible {
  let text: String
  /// Numbers of several groups, and addresses. Every word is a piece too.
  let pieces: [String]

  var testDescription: String { text }

  /// Every way of being too wide, each with other text that is not.
  static let samples = [
    Letter(text: "Ring oss på +47 12 34 56 78 innen tre uker.", pieces: ["+47 12 34 56 78"]),
    Letter(
      text: "Utbetalt 1 180 2 360 12 500 3 000 4 500 9 000 fra 01.12.2026. Hilsen NAV i dag.",
      pieces: ["01.12.2026."]),
    Letter(
      text: "Fra 01.12.2026 12 34 56 78 kl. 10–12, se www.skatteetaten.no/klage innen 3 uker.",
      pieces: ["01.12.2026", "10–12,", "www.skatteetaten.no/klage"]),
    Letter(
      text: "Skriv til innbetaling@skatteetaten.no eller +4712345678 om arbeidsavklaringspenger.",
      pieces: ["innbetaling@skatteetaten.no", "+4712345678"]),
  ]

  /// What is wrong with these lines, for text that has `width` on each of them.
  @MainActor func faults(
    in lines: [String], width: CGFloat, @ViewBuilder _ style: (Text) -> some View
  ) throws -> [String] {
    var faults: [String] = []
    let words = text.split(separator: " ").map(String.init)
    if lines.map({ $0.replacing("‐", with: "") }).joined().filter({ $0 != " " })
      != text.filter({ $0 != " " })
    {
      faults.append("not the whole text")
    }
    for piece in words + pieces where !lines.contains(where: { $0.contains(piece) }) {
      let renderer = ImageRenderer(content: style(Text(verbatim: piece)).fixedSize())
      let own = CGFloat(try #require(renderer.cgImage).width)
      // Within a point it can go both ways.
      if own + 1 < width { faults.append("\(piece) is broken and takes only \(own)") }
    }
    let unbroken = lines.joined().filter { $0 != " " }
    for piece in pieces where !unbroken.contains(piece.filter { $0 != " " }) {
      faults.append("a hyphen in \(piece)")
    }
    if lines.last?.contains(where: { $0.isLetter || $0.isNumber }) != true {
      faults.append("a mark alone on the last line")
    }
    return faults
  }
}
