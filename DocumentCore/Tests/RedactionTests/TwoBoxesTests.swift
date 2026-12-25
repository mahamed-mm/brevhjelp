import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// Forms print a number in two boxes, "Fødselsdato | Personnummer". The line between them is
/// read as `|`, `I`, `l` or `!`, and it is no part of the number.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number in two boxes, or with a dash (ruling P84)")
struct TwoBoxesTests {
  private let token = RedactedText.token
  /// Never valid, so only the label rule can remove it.
  private let first = "010203"
  private let last = "12345"

  /// The text that `write` makes of the two parts of a fresh number, drawn again until the
  /// number is the only valid one in the text (`isFound`), or none is.
  private func text(
    matching required: [Int: Int] = [:], isFound: Bool = true,
    _ write: (Substring, Substring) -> String
  ) throws -> String {
    var rng = SystemRandomNumberGenerator()
    while true {
      let number = ModeV.digitString(
        try #require(GeneratedIDNumbers.make(.fodselsnummer, matching: required, using: &rng)))
      let text = write(number.prefix(6), number.suffix(5))
      if SlowSearch.validNumbers(in: text).count == (isFound ? 1 : 0) { return text }
    }
  }

  private func becomes(_ expected: String, _ text: String, count: Int = 1) throws -> Bool {
    let result = try Redact.text(text)
    return result.text.value == expected && result.report.count == count
      && Redact.spansAreTokens(result)
  }

  @Test(arguments: SlowSearch.lines)
  func aLineBetweenTheTwoPartsIsLeftOut(_ line: Character) throws {
    var missed = 0
    for gap in [
      "\(line)", " \(line) ", "\(line) ", " \(line)", "  \(line)  ", "\n\(line)\n", " \(line)\n",
      "\r\n\(line) ", "\u{00A0}\(line)\t",
    ] {
      for (before, after) in [("", ""), ("3 | ", " | 05.12.2026"), ("7|", "|7"), ("3 ", " 4")] {
        for _ in 0..<5 {
          let text = try text { "Se \(before)\($0)\(gap)\($1)\(after) i dag" }
          if try !becomes("Se \(before)\(token)\(after) i dag", text) { missed += 1 }
        }
      }
    }
    #expect(missed == 0)
  }

  /// A line beside a digit 1 that is read as a line too: `|` is the line in one reading and the
  /// digit in the other.
  @Test func bothReadingsOfALineAreTried() throws {
    var missed = 0
    for _ in 0..<10 {
      // The digit alone, with no line.
      let digit = try text(matching: [6: 1]) { "Se \($0)|\($1.dropFirst()) i dag" }
      let lineAndDigit = try text(matching: [6: 1]) { "Se \($0)||\($1.dropFirst()) i dag" }
      let digitAndLine = try text(matching: [5: 1]) { "Se \($0.dropLast())I | \($1) i dag" }
      for text in [digit, lineAndDigit, digitAndLine]
      where try !becomes("Se \(token) i dag", text) {
        missed += 1
      }
    }
    #expect(missed == 0)
  }

  @Test func aLineAnywhereElseIsNoSeparator() throws {
    let writings: [(Substring, Substring) -> String] = [
      { "Se \($0.dropLast()) | \($0.suffix(1))\($1) i dag" },
      { "Se \($0)\($1.prefix(1)) | \($1.dropFirst()) i dag" },
      { "Se \($0.prefix(4))|\($0.suffix(2))\($1) i dag" },
      { "Se \($0.prefix(4)) | \($0.suffix(2)) | \($1) i dag" },
      { "Se \($0) | | \($1) i dag" },
    ]
    var changed = 0
    for write in writings {
      for _ in 0..<5 {
        let text = try text(isFound: false, write)
        if try !becomes(text, text, count: 0) { changed += 1 }
      }
    }
    #expect(changed == 0)
  }

  @Test func theOtherLimitsHold() throws {
    // Six separators with the line, then seven. The blanks beside the line are part of it (P201).
    let six = try text {
      "Se \($0.prefix(2))  \($0.dropFirst(2)) | \($1.prefix(3))   \($1.suffix(2)) i dag"
    }
    #expect(try becomes("Se \(token) i dag", six))
    let writings: [(Substring, Substring) -> String] = [
      { "Se \($0.prefix(2))   \($0.dropFirst(2)) | \($1.prefix(3))   \($1.suffix(2)) i dag" },
      { "Se \($0)-| \($1) i dag" },
      { "Se 7\($0) | \($1) i dag" },
      { "Se \($0) | \($1)7 i dag" },
    ]
    for write in writings {
      let text = try text(isFound: false, write)
      #expect(try becomes(text, text, count: 0))
    }
  }

  /// With a label the number goes whatever its checksum: a misread digit does not matter.
  @Test(arguments: SlowSearch.lines)
  func aLabelRemovesTheNumberWhateverItsChecksum(_ line: Character) throws {
    for gap in ["\(line)", " \(line) ", " \(line)\n"] {
      let number = first + gap + last
      #expect(try becomes("Se \(number) i dag", "Se \(number) i dag", count: 0))
      #expect(try becomes("Fødselsnummer: \(token)", "Fødselsnummer: \(number)"))
      #expect(
        try becomes(
          "Navn Fødselsnr\n3 | \(token) | 05.12.2026", "Navn Fødselsnr\n3 | \(number) | 05.12.2026")
      )
    }
    // Only 6 and 5: other figures beside a label stay.
    for figures in ["12 345 | 23 456", "1 234 \(line) 56 789 123"] {
      #expect(try becomes("Fnr: \(figures)", "Fnr: \(figures)", count: 0))
    }
  }

  @Test(arguments: SlowSearch.dashes)
  func aDashCountsLikeTheHyphen(_ dash: Character) throws {
    var missed = 0
    for gap in ["\(dash)", " \(dash) ", "\(dash)\n"] {
      for _ in 0..<5 {
        let text = try text { "Se \($0)\(gap)\($1) i dag" }
        if try !becomes("Se \(token) i dag", text) { missed += 1 }
      }
      #expect(try becomes("Fnr \(token)", "Fnr \(first)\(gap)\(last)"))
    }
    #expect(missed == 0)
    let two = try text(isFound: false) { "Se \($0)\(dash)\(dash)\($1) i dag" }
    #expect(try becomes(two, two, count: 0))
  }

  /// A dash and more digits behind a labelled number do not hide it from the label rule.
  @Test(arguments: SlowSearch.dashes)
  func aDashBehindALabelledNumberHidesNothing(_ dash: Character) throws {
    #expect(
      try becomes(
        "Fnr \(token) \(dash) 2026", "Fnr \(first) \(last) \(dash) 2026"))
    #expect(
      try becomes("Fnr 2026 \(dash) \(token)", "Fnr 2026 \(dash) \(first) \(last)"))
  }

  /// The page number and the dash of `— Page 2 —` never join the number after it.
  @Test func aPageMarkerIsNeverCrossed() throws {
    var rng = SystemRandomNumberGenerator()
    let marker = PageMarker.literal(page: 2)
    func redact(_ one: String, _ two: String) throws -> (
      text: RedactedText, report: RedactionReport
    ) {
      Redact.engine.redact(
        try RecognizedDocument(pages: [Redact.page(1, [one]), Redact.page(2, [two])]))
    }
    var wrong = 0
    for _ in 0..<25 {
      let a = ModeV.digitString(GeneratedIDNumbers.make(.fodselsnummer, using: &rng))
      let b = ModeV.digitString(GeneratedIDNumbers.make(.dNumber, using: &rng))
      let beside = try redact(
        "Se \(a.prefix(6)) \(a.suffix(5))", "\(b.prefix(6)) | \(b.suffix(5)) og")
      if beside.text.value != "Se \(token)\n\(marker)\n\(token) og" || beside.report.count != 2 {
        wrong += 1
      }
      // The parts of one number on two pages, and a number whose first digit is the page number.
      let split = try redact("Se \(a.prefix(6))", "\(a.suffix(5)) og")
      let two = ModeV.digitString(
        try #require(GeneratedIDNumbers.make(.fodselsnummer, matching: [0: 2], using: &rng)))
      let joined = try redact("Se", "\(two.dropFirst()) og")
      if split.report.count != 0 || joined.report.count != 0 { wrong += 1 }
    }
    #expect(wrong == 0)
    let labelled = try redact("Fødselsnummer", "010203 1234 og")
    #expect(labelled.text.value == "Fødselsnummer\n\(marker)\n010203 1234 og")
    let before = try redact("Fødselsnummer \(first) \(last)", "12 og")
    #expect(before.text.value == "Fødselsnummer \(token)\n\(marker)\n12 og")
  }

  /// The checksum decides without a label. These never pass it.
  @Test(arguments: [
    "Sum 12 345 | 23 456 | 34 567", "Rad 010203 | 12345 | 311299 | 12411", "Rad 1|450607|10100|2",
    "Side 2 \u{2014} 010203 12345", "Perioden 01.02.03 \u{2014} 12345",
  ])
  func otherFiguresStay(_ text: String) throws {
    #expect(try becomes(text, text, count: 0))
  }
}
