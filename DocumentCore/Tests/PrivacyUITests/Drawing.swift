import SwiftUI
import Testing

@testable import PrivacyUI

/// A view as it is drawn on white, for tests that ask where things end up on the screen. All of
/// it is in points.
///
/// A phone has two or three pixels to a point, and widths in halves or thirds. At a scale of 1
/// every width is whole, and a fault in the rounding does not show (P66).
@MainActor struct Drawing {
  let size: CGSize
  private let scale: CGFloat
  private let columns: Int
  private let lines: Int
  private let pixels: [UInt8]

  init(width: CGFloat, scale: CGFloat = 3, @ViewBuilder _ content: () -> some View) throws {
    let renderer = ImageRenderer(
      content: content()
        .frame(width: width, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .background(.white)
        .environment(\.colorScheme, .light))
    renderer.scale = scale
    let image = try #require(renderer.cgImage)
    self.scale = scale
    (columns, lines) = (image.width, image.height)
    size = CGSize(width: CGFloat(columns) / scale, height: CGFloat(lines) / scale)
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
    let all = CGRect(origin: .zero, size: size)
    let part = area.intersection(all)
    guard !part.isEmpty else { return nil }
    return points(
      pixelBox(
        ink, columns: Int((part.minX * scale).rounded())..<Int((part.maxX * scale).rounded()),
        lines: Int((part.minY * scale).rounded())..<Int((part.maxY * scale).rounded())))
  }

  /// The boxes of that colour from top to bottom, where an empty row of pixels parts two boxes.
  func rows(_ ink: Ink) -> [CGRect] {
    var rows: [CGRect] = []
    for line in 0..<lines {
      guard let row = pixelBox(ink, columns: 0..<columns, lines: line..<line + 1) else { continue }
      if let last = rows.last, last.maxY == row.minY {
        rows[rows.count - 1] = last.union(row)
      } else {
        rows.append(row)
      }
    }
    return rows.compactMap(points)
  }

  private func pixelBox(_ ink: Ink, columns: Range<Int>, lines: Range<Int>) -> CGRect? {
    var (left, right, top, bottom) = (Int.max, Int.min, Int.max, Int.min)
    pixels.withUnsafeBufferPointer { pixels in
      for y in lines {
        for x in columns {
          let pixel = (y * self.columns + x) * 4
          let (red, green, blue) = (pixels[pixel], pixels[pixel + 1], pixels[pixel + 2])
          let isInk =
            switch ink {
            case .black: red < 100 && green < 100 && blue < 100
            case .red: red > 200 && green < 80 && blue < 80
            }
          if isInk {
            (left, right) = (min(left, x), max(right, x + 1))
            (top, bottom) = (min(top, y), max(bottom, y + 1))
          }
        }
      }
    }
    guard left < right else { return nil }
    return CGRect(x: left, y: top, width: right - left, height: bottom - top)
  }

  private func points(_ box: CGRect?) -> CGRect? {
    box.map {
      CGRect(
        x: $0.minX / scale, y: $0.minY / scale, width: $0.width / scale, height: $0.height / scale)
    }
  }
}

/// Where the lines of text in a view end up, in points. Nothing is drawn, and so this is fast
/// enough for every screen and text size.
@available(iOS 18, *)
@MainActor struct TextLines {
  private final class Store {
    var layouts: [(text: Text.Layout, origin: CGPoint)] = []
    var size = CGSize.zero
  }

  let size: CGSize
  /// Also of texts that are only there to be measured.
  fileprivate let layouts: [(text: Text.Layout, origin: CGPoint)]

  init(width: CGFloat, scale: CGFloat = 3, @ViewBuilder _ content: () -> some View) {
    let store = Store()
    let renderer = ImageRenderer(
      content: content().overlayPreferenceValue(Text.LayoutKey.self) { layouts in
        GeometryReader { proxy in
          let _ = {
            store.layouts = layouts.map { ($0.layout, proxy[$0.origin]) }
            store.size = proxy.size
          }()
          Color.clear
        }
      }
      .frame(width: width, alignment: .topLeading)
      .fixedSize(horizontal: false, vertical: true))
    renderer.scale = scale
    renderer.render(rasterizationScale: scale) { _, _ in }
    (size, layouts) = (store.size, store.layouts)
  }

  /// The box around each line that is seen. A text that is only measured stands where the seen one
  /// starts, and is shorter. The space of a paragraph is a single character, and so words of one
  /// character are left out too.
  var boxes: [CGRect] {
    func length(_ layout: Text.Layout) -> Int {
      layout.reduce(0) { $0 + $1.reduce(0) { $0 + $1.characterIndices.count } }
    }
    let texts = layouts.map { (layout: $0.text, origin: $0.origin, length: length($0.text)) }
    return texts.enumerated().flatMap { index, text -> [CGRect] in
      let isSeen =
        text.length > 1
        && !texts.enumerated().contains { other, longer in
          longer.origin == text.origin
            && (longer.length, -other) > (text.length, -index)
        }
      guard isSeen else { return [] }
      return text.layout.map {
        $0.typographicBounds.rect.offsetBy(dx: text.origin.x, dy: text.origin.y)
      }
    }
  }

  /// How far the last line ends below the view. It is negative when there is room under it.
  var overhang: CGFloat { (boxes.map(\.maxY).max() ?? 0) - size.height }

  /// The lines that are printed over another.
  var overprints: [String] {
    let boxes = boxes.map { $0.insetBy(dx: 1, dy: 1) }
    return boxes.indices.flatMap { index in
      boxes[..<index].filter { $0.intersects(boxes[index]) }.map { "\(boxes[index]) on \($0)" }
    }
  }
}

/// The lines in which the view draws `text`, as a person sees them, or none when it draws another
/// text or cuts it. A hyphen that the system adds where it breaks a word is "‐".
@available(iOS 18, *)
@MainActor func drawnLines(
  of text: String, width: CGFloat, @ViewBuilder _ content: () -> some View
) throws -> [String] {
  let drawn = TextLines(width: width, content)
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

  static let screens: [CGFloat] = [375, 390, 402, 430, 440]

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
  @available(iOS 18, *)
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
      let own = TextLines(width: width) { style(Text(verbatim: piece)).fixedSize() }.size.width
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

/// Letter text with a date, which no line may break when one line can hold it.
struct LetterDate: Sendable, CustomTestStringConvertible {
  let text: String
  /// "23. januar"
  let beforeYear: String
  let year: String

  var testDescription: String { text }
  /// As `SourceQuote` draws it.
  var quoted: Self { Self(text: "«" + text + "»", beforeYear: beforeYear, year: year) }

  /// In every form, first, last and in the middle.
  static let samples = [
    Self(text: "Dato: 12.12.2026", beforeYear: "12.12.", year: "2026"),
    Self(text: "23.01.2027 er siste frist.", beforeYear: "23.01.", year: "2027"),
    Self(text: "Du må klage innen 23.01.2027, sier NAV.", beforeYear: "23.01.", year: "2027"),
    Self(text: "Møtet er 12. 12. 2026, kl. 10.", beforeYear: "12. 12.", year: "2026"),
    Self(text: "Klag innen 23. januar 2027.", beforeYear: "23. januar", year: "2027"),
    Self(text: "Vi ringer 23. september 2027 i Oslo", beforeYear: "23. september", year: "2027"),
    Self(text: "Janaayo 23, 2027", beforeYear: "Janaayo 23,", year: "2027"),
  ]

  /// What is wrong with these lines, for text that has `width` on each of them.
  @available(iOS 18, *)
  @MainActor func faults(
    in lines: [String], width: CGFloat, @ViewBuilder _ style: (Text) -> some View
  ) -> [String] {
    func own(_ piece: String) -> CGFloat {
      TextLines(width: width) { style(Text(verbatim: piece)).fixedSize() }.size.width
    }
    func bare(_ text: String) -> String { text.filter { $0 != " " && $0 != "‐" } }
    var faults: [String] = []
    if bare(lines.joined()) != bare(text) { faults.append("not the whole text") }
    if lines.contains(where: { ",.»".contains($0.first ?? ",") }) {
      faults.append("a mark first on a line")
    }
    let space = text.contains(beforeYear + " ") ? " " : ""
    let date = beforeYear + space + year
    guard let place = text.range(of: date) else { return faults + ["no date"] }
    // With the marks that touch it.
    let opening = text[..<place.lowerBound].reversed().prefix { $0 != " " }.reversed()
    let closing = text[place.upperBound...].prefix { $0 != " " }
    let width = (whole: own(opening + date + closing), day: own(opening + beforeYear), line: width)
    if lines.contains(where: { $0.contains(date) }) || abs(width.whole - width.line) <= 1 {
      return faults
    }
    if width.whole < width.line {
      return faults + ["\(date) is broken and takes only \(width.whole)"]
    }
    // Within a point it can go both ways.
    if abs(width.day - width.line) <= 1 { return faults }
    var expected = [[opening + beforeYear, year]]
    if width.day > width.line {
      // One break has to be inside the day and the month. Then the year is alone, or with the day
      // as in "23, 2027", but never with the month: "september 2027" is another date.
      let parts = (opening + beforeYear).split(separator: " ").map(String.init)
      expected = [parts + [year]]
      if let last = parts.last, last.contains(where: \.isNumber) {
        expected.append(parts.dropLast() + [last + " " + year])
      }
    }
    let isThere = expected.contains { expected in
      lines.indices.contains { start in
        let shown = lines[start...].prefix(expected.count)
        return shown.count == expected.count && shown.dropLast() == expected.dropLast()
          && shown.last?.hasPrefix(expected.last ?? "") == true
      }
    }
    return isThere
      ? faults : faults + ["\(date), \(width.whole) wide, is not on lines as \(expected)"]
  }
}
