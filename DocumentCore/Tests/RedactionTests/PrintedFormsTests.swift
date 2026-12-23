import DocumentText
import Testing

@testable import Redaction

/// Forms print a number in more pieces than one: with a heading between the parts, with a box for
/// each digit, or with the date of birth and the last five digits apart.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number under two headings, in digit boxes or beside a date (P98 to P105)")
struct PrintedFormsTests {
  private let token = RedactedText.token
  /// Never valid together, so the checksum cannot remove them.
  private let first = "010203"
  private let last = "12345"

  /// The text that `write` makes of a fresh number, drawn again until nothing in the text is a
  /// valid number in one piece: what must happen is then known exactly.
  private func text(
    matching required: [Int: Int] = [:], _ write: (Substring, Substring) -> String
  ) throws -> String {
    var rng = SystemRandomNumberGenerator()
    while true {
      let number = ModeV.digitString(
        try #require(GeneratedIDNumbers.make(.fodselsnummer, matching: required, using: &rng)))
      let text = write(number.prefix(6), number.suffix(5))
      if SlowSearch.validNumbers(in: text).isEmpty { return text }
    }
  }

  private func becomes(_ expected: String, _ text: String, count: Int = 1) throws -> Bool {
    let result = try Redact.text(text)
    return result.text.value == expected && result.report.count == count
      && Redact.spansAreTokens(result)
  }

  private func stays(_ text: String) throws -> Bool { try becomes(text, text, count: 0) }

  /// Each digit apart from the next.
  private func boxed(_ digits: some StringProtocol, _ gap: String = " ") -> String {
    digits.map(String.init).joined(separator: gap)
  }

  // MARK: P98, a heading between the parts

  @Test(arguments: [
    "Fødselsdato", "Personnummer", "Født", "Personnr", "Fødselsnummer", "Personnummer (siste)",
    "  Født  ", "og", "| Født |",
  ])
  func bothPartsAroundAHeadingAreRemoved(_ heading: String) throws {
    var missed = 0
    for (end, start) in [
      ("\n", "\n"), ("\r\n", "\r\n"), (" \n", "\n "), (" |\n", "\n| "), ("|\n", "\n|"),
      (" I\n", "\nl "), ("\u{00A0}\n", "\n\t"),
    ] {
      for _ in 0..<5 {
        let text = try text { "Navn \($0)\(end)\(heading)\(start)\($1) Oslo" }
        let expected = "Navn \(token)\(end)\(heading)\(start)\(token) Oslo"
        if try !becomes(expected, text, count: 2) { missed += 1 }
      }
    }
    #expect(missed == 0)
  }

  /// A digit of either part is read as a letter.
  @Test func aMisreadDigitInEitherPartChangesNothing() throws {
    var missed = 0
    for _ in 0..<10 {
      let text = try text(matching: [5: 1, 6: 5, 8: 0]) {
        "\($0.dropLast())l\nFødt\nS\($1.dropFirst().prefix(1))O\($1.suffix(2))"
      }
      if try !becomes("\(token)\nFødt\n\(token)", text, count: 2) { missed += 1 }
      // Seven true digits are too few.
      let few = try self.text(matching: [3: 1, 4: 5, 5: 1, 6: 5]) {
        "\($0.prefix(3))lSl\nFødt\nS\($1.dropFirst())"
      }
      if try !stays(few) { missed += 1 }
    }
    #expect(missed == 0)
  }

  @Test func otherPartsAroundALineStay() throws {
    let writings: [(Substring, Substring) -> String] = [
      { "\($0)\nFødt\nNavn\n\($1)" },
      { "\($0)\nFødt 5 siffer\n\($1)" },
      { "\($0) x\nFødt\n\($1)" },
      { "\($0)\nFødt\nx \($1)" },
      { "\($0), \nFødt\n\($1)" },
      { "7\($0)\nFødt\n\($1)" },
      { "\($0)\nFødt\n\($1)7" },
      { "\($0.prefix(4)) \($0.suffix(2))\nFødt\n\($1)" },
      { "\($0) ||\nFødt\n\($1)" },
      { "\($0)\n\(PageMarker.literal(page: 2))\n\($1)" },
    ]
    var changed = 0
    for write in writings {
      for _ in 0..<5 where try !stays(text(write)) { changed += 1 }
    }
    #expect(changed == 0)
    // The checksum decides.
    #expect(try stays("\(first)\nFødt\n\(last)"))
  }

  // MARK: P99, the last five digits behind their label

  /// The last letter of a misread label can look like a line, and a line can stand behind it.
  @Test(arguments: ["Personnummel", "PersonnummerI", "Personnummel |", "Personnummel:\n|"])
  func aMisreadLabelMayEndLikeALine(_ label: String) throws {
    #expect(try becomes("\(label) \(token) Oslo", "\(label) \(last) Oslo"))
  }

  @Test(arguments: ["personnummer", "pers.nr", "personnr", "p.nr", "pnr", "personnummeret"])
  func aLabelRemovesTheLastFiveDigits(_ label: String) throws {
    for spelling in labelVariants(label) + [label.capitalized] {
      for gap in [" ", ": ", ". ", ":\n", "\n", "\r\n  ", " | ", "\n|", " ..... ", "\u{00A0}"] {
        // `|1234` is five as well, so there the line would go too.
        for five in gap.hasSuffix("|") ? [last, "l2345"] : [last, "1234S", "l2345"] {
          let before = "Fødselsdato 01.02.1990 \(spelling)\(gap)"
          #expect(try becomes("\(before)\(token) Oslo", "\(before)\(five) Oslo"), "\(spelling)")
        }
      }
    }
    #expect(try becomes("Født/\(label) \(token)", "Født/\(label) \(last)"))
  }

  @Test(arguments: [
    "Personnummer 1234", "Personnummer 123456", "Personnummer 1234567", "Personnummer 12S4S",
    "Personnummer er 12345", "Personnummer\n\n12345", "Personnummer || 12345",
    "Personnummer, 12345", "Personnummer 2 12345", "Kundepersonnr 12345", "Fødselsdato 12345",
    "Fødselsnummer 12345", "D-nummer 12345", "Du har et personnummer. Ring oss på 12 34 56 78",
    "Oppgi personnummer når du ringer. Postboks 12345",
  ])
  func otherFiguresAfterALabelStay(_ text: String) throws {
    #expect(try stays(text))
  }

  /// The label means the whole number where the whole number follows it.
  @Test(arguments: [
    "010203 12345", "01020312345", "12345 010203", "010203 | 12345", "010203\n12345",
  ])
  func aLabelStillRemovesTheWholeNumber(_ number: String) throws {
    #expect(try becomes("Personnummer: \(token) Oslo", "Personnummer: \(number) Oslo"))
  }

  @Test func aLabelOnThePageBeforeMeansNothing() throws {
    let result = Redact.engine.redact(
      try RecognizedDocument(pages: [
        Redact.page(1, ["Født 01.02.1990", "Personnummer"]), Redact.page(2, ["\(last) Oslo"]),
      ]))
    #expect(result.report.count == 0)
  }

  // MARK: P101 and P103, a date beside other figures

  private func randomDigits(_ count: Int, using rng: inout SystemRandomNumberGenerator) -> String {
    (0..<count).map { _ in String(Int.random(in: 0...9, using: &rng)) }.joined()
  }

  /// Random figures: about 1 in 121 would pass the checksum together with a part of the date.
  @Test(arguments: [
    "05.12.2026 #####", "05.12.2026 ## ###", "05.12.2026 | #####", "05.12.2026 I ## ###",
    "05.12.2026\n#####", "# ### ### 05.12.2026", "### 05.12.2026", "### #### 05.12.2026",
    "# ### ### | 05.12.2026", "05.12.2026 ###", "# 05.12.2026 ##", "05.12.2026 ### ####",
    "##.##.### 05.12.2026",
  ])
  func aDateBesideOtherFiguresStays(_ form: String) throws {
    var rng = SystemRandomNumberGenerator()
    var changed = 0
    for _ in 0..<1_000 {
      let text = form.map { $0 == "#" ? randomDigits(1, using: &rng) : String($0) }.joined()
      if try !stays("Frist \(text) kr") { changed += 1 }
    }
    #expect(changed == 0)
  }

  @Test(arguments: [" ", " | ", "\n", "|", " - "])
  func aNumberBesideADateIsRemovedAlone(_ gap: String) throws {
    var rng = SystemRandomNumberGenerator()
    let surroundings = [
      ("05.12.2026\(gap)", ""), ("", "\(gap)05.12.2026"), ("01.02.1990\(gap)", "\(gap)05.12.2026"),
    ]
    var missed = 0
    for _ in 0..<50 {
      let number = ModeV.digitString(GeneratedIDNumbers.make(.fodselsnummer, using: &rng))
      for form in [number, "\(number.prefix(6)) \(number.suffix(5))"] {
        for (before, after) in surroundings {
          let text = "Se \(before)\(form)\(after) i dag"
          if try !becomes("Se \(before)\(token)\(after) i dag", text) { missed += 1 }
        }
      }
    }
    #expect(missed == 0)
  }

  /// Not a date, so the figures may be those of a number.
  @Test(arguments: [
    "32.12.2026", "05.13.2026", "05.12.1899", "05.12.2100", "00.12.2026", "05-12-2026",
  ])
  func whatIsNoDateHidesNoNumber(_ figures: String) throws {
    let hidden = figures.dropFirst(3).filter(\.isNumber)
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    var found = 0
    for _ in 0..<20_000 where found < 3 {
      let five = randomDigits(5, using: &rng)
      guard NorwegianIDChecksum.isValid((hidden + five).map { $0.wholeNumberValue! }) else {
        continue
      }
      found += 1
      for gap in [" ", " | "] {
        let text = "\(figures)\(gap)\(five)"
        if try !becomes("\(figures.prefix(3))\(token)", text) { missed += 1 }
      }
    }
    #expect(missed == 0)
    #expect(found == 3)
  }

  /// With a digit glued to it `05.12.2026` is part of a longer number, not a date.
  @Test(arguments: ["#05.12.2026 ##", "## 05.12.2026#"])
  func aDigitGluedToADateMakesItNone(_ form: String) throws {
    var rng = SystemRandomNumberGenerator()
    var found = 0
    for _ in 0..<20_000 where found < 3 {
      let text = form.map { $0 == "#" ? randomDigits(1, using: &rng) : String($0) }.joined()
      guard NorwegianIDChecksum.isValid(text.compactMap(\.wholeNumberValue)) else { continue }
      found += 1
      #expect(try becomes("Se \(token) i dag", "Se \(text) i dag"))
    }
    #expect(found == 3)
  }

  /// A label before the date announces the number whose last five digits stand behind it.
  @Test(arguments: [" ", " | ", "\n", "|", " - ", "\n| ", "\r\n"])
  func aLabelBeforeADateRemovesTheFiveDigitsBehindIt(_ gap: String) throws {
    for label in ["Fødselsnummer", "Fnr.", "D-nummer:", "Personnummer:", "ID-nummer\n"] {
      let before = "\(label) 01.02.1990\(gap)"
      #expect(try becomes("\(before)\(token) Oslo", "\(before)\(last) Oslo"), "\(label)")
      #expect(try becomes("\(before)\(token) Oslo", "\(before)l2345 Oslo"), "\(label)")
    }
    #expect(try stays("Født 01.02.1990\(gap)\(last) Oslo"))
    #expect(try stays("Fnr\nNavn\n01.02.1990\(gap)\(last) Oslo"))
    #expect(try stays("Fnr 01.02.1990\(gap)123456 Oslo"))
    #expect(try stays("Fnr 01.02.1990\(gap)12S4S Oslo"))
  }

  /// Two rules that find the same five digits remove them once.
  @Test func theLastFiveDigitsCountOnce() throws {
    for text in [
      "Fødselsnummer 01.02.1990 Personnummer \(last)", "01.02.1990\nPersonnummer\n\(last)",
      "Fnr 01.02.1990\nPersonnr\n\(last)", "Personnummer 01.02.1990 | \(last)",
    ] {
      #expect(try becomes(text.replacing(last, with: token), text))
    }
  }

  // MARK: P104, the last five digits above their heading

  @Test(arguments: [
    "Personnummer", "Personnr", "pers.nr.", "  Personnummer (siste)", "| Personnummer |",
    "Fødselsdato Personnummer", "Fødselsdato/personnr", "Fødselsdato\nPersonnummer", "Født\nPnr",
    "\nPersonnummer", "Personnumme", "rersonnummer",
  ])
  func fiveDigitsAboveTheirHeadingAreRemoved(_ heading: String) throws {
    for (before, after) in [
      ("", ""), ("Født\n", ""), ("01.02.1990\n", ""), ("  ", " "), ("| ", " |"), ("|", ""),
      ("01.02.1990 ", ""), ("01.02.1990 | ", " |"), ("Navn\n| 01.02.1990|", "|"),
    ] {
      for end in ["", "\nOslo", "\nOslo 12345", "\n1234", "\n01.02.1990", "\r\n\r\n12345"] {
        let text = "\(before)\(last)\(after)\n\(heading)\(end)"
        let expected = "\(before)\(token)\(after)\n\(heading)\(end)"
        #expect(try becomes(expected, text), "\(heading)")
      }
    }
  }

  @Test(arguments: [
    "Ref 12345\nPersonnummer", "12345 kr\nPersonnummer", "1234\nPersonnummer",
    "123456\nPersonnummer", "12 345\nPersonnummer", "12S4S\nPersonnummer",
    "12345\nPersonnummer 5 siffer", "12345\nFødt 5 siffer\nPersonnummer",
    "12345\nFødt\nNavn\nPersonnummer", "12345\nFødselsnummer", "12345\nPersoner", "12345\nFødt",
    "32.01.1990 12345\nPersonnummer", "Frist 01.02.1990 12345\nPersonnummer",
    "12345 01.02.1990\nPersonnummer", "05.12.2026\nPersonnummer", "12345\nKundepersonnr",
    "01.02.1990\n- 12345\nPersonnummer", "01.02.1990 og 12345\nPersonnummer",
    "| | 12345\nPersonnummer", "12345 | |\nPersonnummer",
  ])
  func otherFiguresAboveAHeadingStay(_ text: String) throws {
    #expect(try stays(text))
  }

  /// Five digits after the label are the ones it names.
  @Test(arguments: [" ", ": ", "\n", " |\n"])
  func aLabelNamesTheFiveDigitsAfterIt(_ gap: String) throws {
    for heading in ["Personnummer", "Fødselsdato Personnummer", "Fødselsdato\nPersonnummer"] {
      let text = "54321\n\(heading)\(gap)"
      #expect(try becomes("\(text)\(token)", "\(text)\(last)"))
    }
  }

  @Test func aHeadingOnTheNextPageMeansNothing() throws {
    let result = Redact.engine.redact(
      try RecognizedDocument(pages: [
        Redact.page(1, ["01.02.1990", last]), Redact.page(2, ["Personnummer"]),
      ]))
    #expect(result.report.count == 0)
  }

  // MARK: P100, one box for each digit

  @Test(arguments: [" ", "|", " | ", "\n", "\n|\n", " I ", "l", "!", "  ", "\u{00A0}", "\r\n"])
  func nineSingleDigitsOrMoreAreRemoved(_ gap: String) throws {
    for digits in ["010203123", "0102031234", "01020312345", "010203123456"] {
      #expect(try becomes("Se \(token) Oslo", "Se \(boxed(digits, gap)) Oslo"))
    }
    #expect(try stays("Se \(boxed("31129912", gap)) Oslo"))
  }

  @Test func aNumberInDigitBoxesWithFiguresBesideItIsRemoved() throws {
    let row = boxed("01020312345")
    #expect(try becomes("| \(token) |", "| \(row) |"))
    #expect(try becomes("3. \(token), 05.12.2026", "3. \(row), 05.12.2026"))
    #expect(try becomes("12 \(token) 34", "12 \(row) 34"))
    #expect(try becomes("Se \(token)", "Se 0 1 | 0 2\n0 3|1 2 | 3 4 5"))
  }

  /// A deadline printed in boxes stays readable.
  @Test(arguments: [
    "0 5 1 2 2 0 2 6", "0|5|1|2|2|0|2|6", "0 5 . 1 2 . 2 0 2 6", "0 5 / 1 2 / 2 0 2 6",
    "0 5 1 2 2 6", "0|5|1|2|2|6", "0 5 . 1 2 . 2 6", "0 5 / 1 2 / 2 6", "05 12 2026",
    "0\n5\n1\n2\n2\n0\n2\n6", "1/2 8/2 5/3 2/4 9/4 6/5",
  ])
  func aDateInBoxesStays(_ date: String) throws {
    #expect(try stays("Frist \(date) kl. 12"))
    #expect(try stays("Frist | \(date) |"))
  }

  @Test(arguments: [" ", "|", " | ", "\n"])
  func aDateBesideAnotherNumberInBoxesStays(_ gap: String) throws {
    let date = boxed("05122026", gap)
    let long = boxed("010203123", gap)
    #expect(try stays("Rad 3\(gap)\(date) Oslo"))
    #expect(try stays("Rad \(date)\(gap)3 Oslo"))
    #expect(try stays("Rad \(date)\(gap)\(boxed("01022027", gap))\(gap)\(date) Oslo"))
    #expect(try becomes("Rad \(date)\(gap)\(token) Oslo", "Rad \(date)\(gap)\(long) Oslo"))
    #expect(try becomes("Rad \(token)\(gap)\(date) Oslo", "Rad \(long)\(gap)\(date) Oslo"))
    // With a label the row is the number that the label announces.
    #expect(try becomes("Fnr \(token) Oslo", "Fnr \(boxed("050719901", gap)) Oslo"))
  }

  /// A year of birth that ends in 19 or 20 makes the first eight digits look like a date.
  @Test func aNumberThatBeginsLikeADateIsRemoved() throws {
    var missed = 0
    for (year, next) in [(1, 9), (2, 0)] {
      for _ in 0..<10 {
        let text = try text(matching: [4: year, 5: next]) { "Se \(boxed($0 + $1)) Oslo" }
        if try !becomes("Se \(token) Oslo", text) { missed += 1 }
      }
    }
    #expect(missed == 0)
  }

  // MARK: All forms

  /// Random texts of parts, headings, labels, dates and boxed digits: exactly what `SlowSearch`
  /// finds is found, and the rule removes all of it.
  @Test func randomTexts() throws {
    var rng = SystemRandomNumberGenerator()
    var different = 0
    var left = 0
    var found = 0
    for _ in 0..<3_000 {
      let text = Self.randomText(using: &rng)
      let offsets = Dictionary(
        uniqueKeysWithValues: zip(Array(text.indices) + [text.endIndex], 0...))
      func range(_ range: Range<String.Index>) -> Range<Int> {
        offsets[range.lowerBound]!..<offsets[range.upperBound]!
      }
      let expected = SlowSearch.printedForms(in: text)
      if Set(PrintedForms.ranges(in: text).map(range)) != expected { different += 1 }
      let removed = NorwegianIDRule().ranges(in: text).map(range)
      found += expected.count
      left += expected.filter { form in !removed.contains { $0.contains(form) } }.count
    }
    #expect(different == 0)
    #expect(left == 0)
    #expect(found > 1_000)
  }

  private static func randomText(using rng: inout SystemRandomNumberGenerator) -> String {
    func pick(_ choices: [String]) -> String { choices.randomElement(using: &rng)! }
    func digits(_ count: Int) -> String {
      (0..<count).map { _ in String(Int.random(in: 0...9, using: &rng)) }.joined()
    }
    let gaps = [" ", " ", "\n", "\n", "\r\n", " | ", "|", "I", ": ", ".", " - ", "", "\t", "||"]
    let words =
      [
        "Født", "Fødselsdato", "Personnummer", "Pnr", "pers.nr.", "Fnr", "Fødselsnummer:", "og",
        "x",
      ]
      + ["Kundepnr", "Personnumme", "Fødse snummer", "personer", "Fødselsdato Personnummel"]
      + [PageMarker.literal(page: 2)]
    var text = ""
    for _ in 0..<Int.random(in: 1...4, using: &rng) {
      let number = ModeV.digitString(GeneratedIDNumbers.make(.fodselsnummer, using: &rng))
      let date = pick(["05.12.2026", "01.02.1990", "31.13.1990", "05.12.26", "1.2.1990"])
      switch Int.random(in: 0...9, using: &rng) {
      case 0...1:
        text +=
          number.prefix(6) + pick(["\n", " |\n", "\r\n", " \n", ",\n"]) + pick(words + ["", ""])
        text += pick(["\n", "\n| ", "\r\n", "\n\n", "\nl"]) + number.suffix(5)
      case 2: text += date + pick(gaps) + digits(Int.random(in: 4...6, using: &rng))
      case 3: text += pick(words) + pick(gaps) + date + pick(gaps) + digits(5)
      case 4: text += pick(words) + pick(gaps) + digits(Int.random(in: 4...6, using: &rng))
      case 5: text += pick(words) + pick(gaps) + digits(3) + pick(["S", "l", "O"]) + digits(1)
      case 6...7:
        text += pick(["\n", "\n", "\n| ", "\nx "])
        text += pick(["", "", date + pick([" ", " | ", "\n"])])
        text += digits(Int.random(in: 4...6, using: &rng)) + pick(["\n", "\n", " |\n", " x\n"])
        text += pick(["", "", "Født\n", "\n", "Født 7\n"]) + pick(words)
        text += pick(["\n", "\n", " 1\n"]) + pick(["", digits(5), digits(6), "og"])
      default:
        let row = [number, "05122026", digits(3), digits(9)].shuffled(using: &rng)
          .prefix(Int.random(in: 1...3, using: &rng)).joined()
        let gap = pick([" ", "|", " | ", "\n", " l ", "/"])
        text += row.map(String.init).joined(separator: gap)
      }
      text += pick(gaps) + pick(["", "", pick(words), digits(1)]) + pick(gaps)
    }
    return text
  }

  /// The longest row of boxed digits, of labels and of dates that a page can hold.
  @Test(arguments: [
    "7 ", "|", "Pnr ", "01.02.1990 ", "010203\nx\n", "\n", " .", "fnr 01.02.1990 | 12345 ",
    "12345\nx\n", "personnumme/", "/", "12345/",
  ])
  func aLongPageIsQuick(_ piece: String) {
    let page = String(repeating: piece, count: PageLimits.maxCharacters / piece.count)
    let time = ContinuousClock().measure { _ = PrintedForms.ranges(in: page + "7") }
    #expect(time < .seconds(20))
  }
}
