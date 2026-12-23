import DocumentText
import Testing

@testable import Redaction

/// R45: the page cut runs before redaction. When the cut falls inside an ID number whose last
/// digits were read as confusable letters, the true digits kept must not survive redaction.
/// Privacy: generated numbers stay in memory; assertion messages name only the offset.
@Suite("Page cut then redaction")
struct PageCutRedactionTests {
  private static let letterFor: [Int: (digit: Int, letter: Character)] = [
    0: (0, "O"), 1: (1, "l"), 2: (5, "S"),
  ]

  @Test(arguments: 1...3)
  func pageCutAtConfusableLeavesNoIDPrefix(confusableDigits: Int) throws {
    var rng = SystemRandomNumberGenerator()
    // The last `confusableDigits` digits are 0, 1, 5 in turn, written as O, l, S.
    var required: [Int: Int] = [:]
    var letters = ""
    for i in 0..<confusableDigits {
      let entry = Self.letterFor[i]!
      required[11 - confusableDigits + i] = entry.digit
      letters.append(entry.letter)
    }
    let number = try #require(
      GeneratedIDNumbers.make(.fodselsnummer, matching: required, using: &rng))
    let trueCount = 11 - confusableDigits
    let digits = number.prefix(trueCount).map(String.init).joined()
    let prefix = String(digits.prefix(9))
    let written = String(digits.prefix(6)) + " " + String(digits.dropFirst(6)) + " " + letters

    var leaked: [Int] = []
    for offset in 0...written.count {
      let filler = String(repeating: "x", count: PageLimits.maxCharacters - offset - 1)
      let doc = try RecognizedDocument(pages: [
        Redact.page(1, [filler + " " + written + " slutt"])
      ])
      let cut = PageLimits.apply(doc)
      let redacted = Redact.engine.redact(cut.document).text.value
      let digitsOnly = redacted.filter(\.isNumber)
      if digitsOnly.contains(prefix.prefix(min(9, trueCount))) { leaked.append(offset) }
    }
    #expect(leaked.isEmpty, "digit prefix survived at offsets \(leaked)")
  }

  /// The part above a heading goes only when it can be the first part of a number.
  @Test func pageCutBelowAHeadingKeepsOtherFigures() throws {
    for (figures, below) in [
      ("05.12.2026", "Beløp og annet"), ("12 345,00", "Beløp og annet"),
      ("1234567", "Beløp og annet"), ("12345", "Beløp og annet"),
      // Six letters that can all be digits, and a line below with a digit.
      ("BolSso", "Beløp og annet"), ("123456", "Innen 14 dager"),
    ] {
      let kept = "Frist \(figures)\n\(below)"
      let filler = String(repeating: "x", count: PageLimits.maxCharacters - kept.count - 1)
      let doc = try RecognizedDocument(pages: [
        Redact.page(1, [filler, "Frist \(figures)", "\(below) som står her"])
      ])
      let cut = PageLimits.apply(doc)
      #expect(cut.truncated)
      #expect(cut.document.joinedText.hasSuffix(kept), "\(figures)")
    }
  }

  /// How a number whose last digit is 5 can stand beside look-alikes and other digits. In some,
  /// the words that end it hold no true digit once the cut has taken their last character.
  private static let surroundings: [(name: String, write: @Sendable (String) -> String)] = [
    ("7|N", { "7|\($0)" }),
    ("7|N spaced", { "7|\($0.prefix(6)) \($0.suffix(5))" }),
    ("N|7", { "\($0)|7" }),
    ("N spaced, S2024", { "\($0.prefix(6)) \($0.suffix(5))S2024" }),
    ("last digit in SD7", { "\($0.prefix(6)) \($0.dropFirst(6).prefix(4)) SD7" }),
    ("last digit in -S|7", { "\($0.prefix(6)) \($0.dropFirst(6).prefix(4)) -S|7" }),
    ("last digit in -SD7", { "\($0.prefix(6)) \($0.dropFirst(6).prefix(4)) -SD7" }),
    ("two boxes, |", { "\($0.prefix(6))|\($0.suffix(5))" }),
    ("two boxes, |, spaced", { "\($0.prefix(6)) | \($0.suffix(5))" }),
    ("two boxes, I, spaced", { "\($0.prefix(6)) I \($0.suffix(5))" }),
    ("two boxes, l against the second", { "\($0.prefix(6)) l\($0.suffix(5))" }),
    ("two boxes in a table", { "3 | \($0.prefix(6)) | \($0.suffix(5)) | 05.12.2026" }),
    ("two boxes, | on a line of its own", { "\($0.prefix(6))\n|\n\($0.suffix(5))" }),
    ("em dash", { "\($0.prefix(6)) \u{2014} \($0.suffix(5))" }),
    ("a heading between", { "\($0.prefix(6))\nPersonnummer\n\($0.suffix(5))" }),
    ("a heading between, words", { "Født \($0.prefix(6))\nFødt i Oslo\n\($0.suffix(5))" }),
    ("a heading between, box edges", { "| \($0.prefix(6)) |\n| Født |\n| \($0.suffix(5)) |" }),
    ("a heading between, glued edges", { "|\($0.prefix(6))|\nFødt\n|\($0.suffix(5))|" }),
    ("a heading between, look-alikes", { "\($0.prefix(6))\nIlO\n\($0.suffix(5))" }),
    ("a box for each digit", { $0.map(String.init).joined(separator: " ") }),
    ("a box for each digit, |", { $0.map(String.init).joined(separator: " | ") }),
    ("a box for each digit, lines", { $0.map(String.init).joined(separator: "\n") }),
  ]

  @Test(arguments: surroundings.indices)
  func pageCutBesideALookAlikeLeavesNoDigits(_ index: Int) throws {
    let (name, write) = Self.surroundings[index]
    var rng = SystemRandomNumberGenerator()
    let number = ModeV.digitString(
      try #require(GeneratedIDNumbers.make(.fodselsnummer, matching: [10: 5], using: &rng)))
    let written = write(number)
    #expect(!Redact.noValidRun(in: written), "\(name)")
    #expect(!NorwegianIDRule().ranges(in: written).isEmpty, "\(name)")

    var leaked: [Int] = []
    for offset in 0...written.count {
      let filler = String(repeating: "x", count: PageLimits.maxCharacters - offset - 1)
      let lines = "\(filler) \(written) slutt".split(separator: "\n").map(String.init)
      let doc = try RecognizedDocument(pages: [Redact.page(1, lines)])
      let text = Redact.engine.redact(PageLimits.apply(doc).document).text.value
      if text.contains(where: \.isNumber) { leaked.append(offset) }
    }
    #expect(leaked.isEmpty, "\(name): digits left at offsets \(leaked)")
  }
}
