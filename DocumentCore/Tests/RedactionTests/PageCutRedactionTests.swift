import DocumentText
import TestMaterial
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
      ("BolSso", "Beløp og annet"), ("BolS12", "Beløp og annet"), ("123456", "Innen 14 dager"),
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

  /// A due date above the last lines of a cut page stays, and so do other figures.
  @Test(arguments: [
    ["05.12.2026", "Forfallsdato"], ["05.12.2026", "Forfallsdato", "Beløp"],
    ["| 05.12.2026 |", "Forfallsdato"], ["12 345,00", "Beløp"], ["12345", "Rad 1", "Beløp"],
    ["1234", "Beløp"], ["12S4S", "Beløp"], ["123456", "Navn", "Beløp"],
    ["12345", "Navn", "Adresse", "Beløp"],
    ["Ref 12345", "Beløp"],
    ["Frist 05.12.2026 12345", "Beløp"], ["05.12.2026 ref. 12345", "Beløp"],
    ["05/12/2026 12345", "Beløp"],
    ["05.12.2026", "Beløp (1 vare)"], ["12345", "Rad (1) 1", "Beløp"],
  ])
  func pageCutKeepsADueDate(_ lines: [String]) throws {
    let text = try cutText(lines)
    #expect(text.hasSuffix("x\n" + lines.joined(separator: "\n")))
  }

  /// Five digits that may belong to a heading behind the cut go, and nothing beside them.
  @Test(arguments: [
    ["05.12.2026 12345", "Fødselsdato"], ["05.12.2026 | 12345 |", "Fødselsdato", "Personnu"],
    ["05.12.2026", "12345", "Fødse"], ["05.12.2026", "|12345|", "Født", "Pers"],
    ["05.12.2026 1234S", "Personnumm"], ["05.12.2026", "12345", "Født (6 siffer)", "Pers"],
    ["05.12.2026", "12345", "Født (6 sif"], ["05.12.2026 12345|", "Født"],
    ["05.12.2026 |12345", "Født"],
  ])
  func pageCutTakesOnlyTheFiveDigits(_ lines: [String]) throws {
    let text = try cutText(lines)
    #expect(text.contains("05.12.2026"))
    let holdsOtherDigits = text.replacing("05.12.2026", with: "").replacing("(6", with: "")
      .contains { $0.isNumber }
    #expect(!holdsOtherDigits)
    #expect(text.hasSuffix(lines.last!))
  }

  /// Only what can belong to one number goes: no other six digits before the first six, none above
  /// a line with a digit, no part of a longer figure and no word.
  @Test(arguments: [
    (["Ref 123456 010203", "Navn"], ["Ref 123456", "Navn"]),
    (["Ref 123456", "010203", "Navn"], ["Ref 123456", "Navn"]),
    (["123456", "Rad 1", "12345", "Navn"], ["123456", "Rad 1", "Navn"]),
    (["1234567", "12345", "Navn"], ["1234567", "Navn"]),
    (["BolSso", "12345", "Navn"], ["BolSso", "Navn"]),
  ])
  func pageCutTakesTheDigitsOfOneNumber(_ lines: [String], _ left: [String]) throws {
    #expect(try cutText(lines).hasSuffix("x\n" + left.joined(separator: "\n")))
  }

  /// The text of a page that is cut right behind `lines`.
  private func cutText(_ lines: [String]) throws -> String {
    let length = lines.joined(separator: "\n").count
    let filler = String(repeating: "x", count: PageLimits.maxCharacters - length - 1)
    let page = Redact.page(1, [filler] + lines.dropLast() + [lines.last! + "x og mer"])
    return PageLimits.apply(try RecognizedDocument(pages: [page])).document.joinedText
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
    ("a heading below", { "01.02.1990\n\($0.suffix(5))\nPersonnummer" }),
    ("two headings below", { "01.02.1990\n| \($0.suffix(5)) |\nFødselsdato\nPersonnummer" }),
    ("a heading below, date beside", { "\n01.02.1990 \($0.suffix(5))\nFødselsdato Personnummer" }),
    ("two below, date beside", { "\n|01.02.1990|\($0.suffix(5))|\nFødselsdato\nPersonnr" }),
    (
      "a heading with a note",
      {
        "\($0.prefix(6))\nPersonnr. (5 siffer)\n\($0.suffix(5))"
      }
    ),
    (
      "two headings with notes below",
      {
        "01.02.1990\n\($0.suffix(5))\nFødselsdato (6 siffer)\nPersonnr. (5 siffer)"
      }
    ),
    (
      "two headings above, eight digits",
      {
        "Fødselsdato\nPersonnummer\n01021990\n\($0.suffix(5))"
      }
    ),
    ("two lines", { "\($0.prefix(6))\n\($0.suffix(5))" }),
    ("two lines, edge", { "\($0.prefix(6))\n| \($0.suffix(5)) |" }),
    ("two lines, dash", { "\($0.prefix(6))-\n\($0.suffix(5))" }),
    ("two lines, dots", { "\(pairs($0, ".")).\n\($0.suffix(5))" }),
    ("two lines, spaces", { "Født \(pairs($0, " "))\n\($0.suffix(5))" }),
    ("an edge behind", { "\($0.prefix(6)) \($0.suffix(5))|" }),
    ("an edge between", { "\($0.prefix(6)) |\($0.suffix(5))" }),
    ("an edge between and behind", { "\($0.prefix(6)) | \($0.suffix(5))|" }),
    ("two lines, edge behind the first", { "\($0.prefix(6)) |\n\($0.suffix(5))" }),
    ("dots, an edge behind", { "\(pairs($0, ".")) \($0.suffix(5))|" }),
    ("a box for each digit", { $0.map(String.init).joined(separator: " ") }),
    ("boxes behind a labelled date", { "Fnr 01.02.1990 \(boxes($0.suffix(5)))" }),
    ("brackets behind the label", { "01.02.1990 Personnummer (\($0.suffix(5)))" }),
    ("a box for each digit, |", { $0.map(String.init).joined(separator: " | ") }),
    ("a box for each digit, lines", { $0.map(String.init).joined(separator: "\n") }),
  ]

  private static func boxes(_ digits: Substring) -> String {
    digits.map(String.init).joined(separator: " ")
  }

  /// `dd.mm.yy` of a number, with `mark` for the dots.
  private static func pairs(_ number: String, _ mark: String) -> String {
    [number.prefix(2), number.dropFirst(2).prefix(2), number.dropFirst(4).prefix(2)]
      .joined(separator: mark)
  }

  /// Below the number the page goes on, and the cut falls there: it must take no part of the
  /// number that hides the rest from redaction.
  @Test(arguments: surroundings.indices)
  func pageCutBelowANumberLeavesNoMoreThanRedactionDoes(_ index: Int) throws {
    let (name, write) = Self.surroundings[index]
    var rng = SystemRandomNumberGenerator()
    var leaked = 0
    for _ in 0..<5 {
      let number = ModeV.digitString(
        try #require(GeneratedIDNumbers.make(.fodselsnummer, matching: [10: 5], using: &rng)))
      let written = write(number)
      let whole = "x \(written)\nNavn og adresse\nPostnummer og sted\nTelefon"
      let left = try Redact.text(whole).text.value.count(where: \.isNumber)
      let lines = whole.split(separator: "\n").map(String.init)
      let doc = try RecognizedDocument(pages: [Redact.page(1, lines)])
      for budget in written.count + 2..<whole.count {
        let cut = PageLimits.apply(doc, budget: budget)
        let text = Redact.engine.redact(cut.document).text.value
        if text.count(where: \.isNumber) > left { leaked += 1 }
      }
    }
    #expect(leaked == 0, "\(name)")
  }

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
      // A whole date of birth may stay. A part of one does until the cut has passed it.
      let rest = text.replacing("01.02.1990", with: "").replacing("01021990", with: "")
        .replacing(/\([56] ?[sifer]*/, with: "")
      if rest.contains(where: \.isNumber) {
        leaked.append(offset)
      }
    }
    #expect(leaked.isEmpty, "\(name): digits left at offsets \(leaked)")
  }
}
