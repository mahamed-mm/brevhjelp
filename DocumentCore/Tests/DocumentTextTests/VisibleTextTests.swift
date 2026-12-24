import CoreGraphics
import Testing

@testable import DocumentText

/// What is drawn is what is read: a line has no character that the reader cannot see (P128).
@Suite struct VisibleTextTests {
  private func read(_ string: String) -> [UInt32] {
    TextLine(string: string, boundingBox: .zero, confidence: 1).string.unicodeScalars.map(\.value)
  }

  /// Draws nothing, or turns the text beside it around.
  private static let unseen: [ClosedRange<UInt32>] = [
    // Control characters, without the tab and the line breaks.
    0x00...0x08, 0x0E...0x1F, 0x7F...0x84, 0x86...0x9F,
    // Soft hyphen, joiners and letters without a shape.
    0xAD...0xAD, 0x34F...0x34F, 0x115F...0x1160, 0x17B4...0x17B5, 0x180B...0x180F,
    0x3164...0x3164, 0xFFA0...0xFFA0,
    // Direction.
    0x61C...0x61C, 0x200E...0x200F, 0x202A...0x202E, 0x2066...0x2069,
    // Zero width.
    0x200B...0x200D, 0x2060...0x2065, 0x206A...0x206F, 0xFEFF...0xFEFF,
    // Variation selectors, tags, the marks of notes, the place of a picture.
    0xFE00...0xFE0F, 0xE0000...0xE0FFF, 0xFFF0...0xFFFC,
    // Shapes of music and shorthand, and Apple's own marks.
    0x1BCA0...0x1BCA3, 0x1D173...0x1D17A, 0xF850...0xF850, 0xF85F...0xF86B, 0xF870...0xF87F,
  ]

  @Test func whatCannotBeSeenIsNotRead() {
    var left: [UInt32] = []
    for value in Self.unseen.joined() {
      guard let scalar = Unicode.Scalar(value) else { continue }
      if read("a\(scalar)1") != [0x61, 0x31] { left.append(value) }
    }
    #expect(left == [], "\(left.map { String($0, radix: 16) })")
  }

  @Test(arguments: [
    "Beløp:\u{A0}1\u{202F}180\tkr", "to\nlinjer\r\nog\ren", "e\u{301} A\u{30A} 1\u{20E3}",
    "«æøå» – 100 % \u{2014} Page 2 \u{2014}", "\u{645}\u{631}\u{62D}\u{628}\u{627}", " innrykk  ",
    "", "\u{1F1F3}\u{1F1F4} \u{1F44D}\u{1F3FD} \u{1F600}",
  ])
  func whatCanBeSeenStays(text: String) {
    #expect(read(text) == text.unicodeScalars.map(\.value))
  }

  /// The rules for ID numbers know a line feed.
  @Test(arguments: ["\u{B}", "\u{C}", "\u{85}", "\u{2028}", "\u{2029}"])
  func everyLineBreakIsALineFeed(lineBreak: String) {
    #expect(read("a\(lineBreak)1") == [0x61, 0x0A, 0x31])
  }

  /// A cell of braille without dots looks like a space, and the rules know one.
  @Test func aBlankBrailleCellIsASpace() {
    #expect(read("a\u{2800}1\u{2800}\u{2801}") == [0x61, 0x20, 0x31, 0x20, 0x2801])
  }

  /// The rules for ID numbers know the digits `0` to `9` only.
  @Test func fullWidthDigitsAreOrdinaryDigits() {
    let fullWidth = String(
      String.UnicodeScalarView((0xFF10...0xFF19).compactMap(Unicode.Scalar.init)))
    #expect(read(fullWidth) == Array(0x30...0x39))
    // What stands beside them in the table are no digits.
    #expect(read("\u{FF0F}\u{FF1A}") == [0xFF0F, 0xFF1A])
  }

  /// An emoji of several parts comes apart, and each part that has a shape stays.
  @Test(arguments: [
    // A family, a flag of Wales, a red heart, a keycap.
    ("\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}", "\u{1F468}\u{1F469}\u{1F467}"),
    ("\u{1F3F4}\u{E0067}\u{E0062}\u{E0077}\u{E006C}\u{E0073}\u{E007F}", "\u{1F3F4}"),
    ("\u{2764}\u{FE0F}", "\u{2764}"), ("1\u{FE0F}\u{20E3}", "1\u{20E3}"),
  ])
  func anEmojiOfSeveralPartsComesApart(emoji: String, parts: String) {
    #expect(read(emoji) == parts.unicodeScalars.map(\.value))
  }
}
