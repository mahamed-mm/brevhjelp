import DocumentText
import Testing

@testable import Redaction

/// Forms print a sign between the date of birth and the last five digits: `d d d d d d - d d d d d`.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number with a sign after the sixth digit (P161)")
struct BoxesWithASignTests {
  private let token = RedactedText.token
  /// Never valid together, so the checksum cannot remove them.
  private let first = "010203"
  private let last = "12345"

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

  private func number(
    _ kind: GeneratedIDNumbers.Kind, using rng: inout SystemRandomNumberGenerator
  ) -> (first: Substring, last: Substring) {
    let digits = ModeV.digitString(GeneratedIDNumbers.make(kind, using: &rng))
    return (digits.prefix(6), digits.suffix(5))
  }

  /// `#` stands for a random digit.
  private func filled(_ form: String, using rng: inout SystemRandomNumberGenerator) -> String {
    form.map { $0 == "#" ? String(Int.random(in: 0...9, using: &rng)) : String($0) }.joined()
  }

  /// With and without spaces around the sign, also where the line breaks beside it.
  private func around(_ sign: Character) -> [String] {
    [
      "\(sign)", " \(sign) ", "\(sign) ", " \(sign)", "  \(sign)  ", "\u{A0}\(sign)\u{2009}",
      "\(sign)\n", "\n\(sign)", "\r\n\(sign) ",
    ]
  }

  // MARK: In boxes

  @Test(arguments: SlowSearch.boxSigns)
  func aNumberInBoxesIsRemoved(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for kind in GeneratedIDNumbers.Kind.allCases {
      for middle in around(sign) + ["|\(sign)|", " | \(sign) | "] {
        for gap in [" ", "  ", "|", " | ", "\u{A0}", "\n"] {
          let number = number(kind, using: &rng)
          let row = boxed(number.first, gap) + middle + boxed(number.last, gap)
          for (before, after) in [
            ("Se ", " Oslo"), ("", ""), ("3. ", ", 05.12.2026"), ("| ", " |"),
          ]
          where try !becomes("\(before)\(token)\(after)", "\(before)\(row)\(after)") {
            missed += 1
          }
        }
      }
    }
    #expect(missed == 0)
  }

  /// With a label the number goes whatever its checksum: a misread digit does not matter.
  @Test(arguments: SlowSearch.boxSigns)
  func aLabelRemovesTheRowWhateverItsChecksum(_ sign: Character) throws {
    for middle in around(sign) {
      let row = boxed(first) + middle + boxed(last)
      for label in [
        "Fødselsnummer: ", "Fnr. ", "D-nummer\n", "Personnummer (11 siffer): ", "rødselsnummer ",
        "Fødselsnummer oppgis her: ",
      ] {
        #expect(try becomes("\(label)\(token) Oslo", "\(label)\(row) Oslo"), "\(label)")
      }
      // Without a label the checksum decides, and the window of a label has an end.
      for before in ["Se ", "KID-nummer: ", "Fødselsnummer\nNavn\n"] {
        #expect(try stays("\(before)\(row) Oslo"), "\(before)")
      }
      #expect(try stays("\(row) Fødselsnummer"))
    }
    // The edge of one box on either side of the sign, no more.
    for middle in ["||\(sign)", " \(sign) | | "] {
      #expect(try stays("Fnr. \(boxed(first))\(middle)\(boxed(last)) Oslo"))
    }
  }

  @Test func twoRowsInOneLetterAreRemoved() throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for _ in 0..<20 {
      let (a, b) = (number(.fodselsnummer, using: &rng), number(.dNumber, using: &rng))
      let text =
        "Søker \(boxed(a.first)) - \(boxed(a.last))\nBarn \(boxed(b.first)).\(boxed(b.last)) Oslo"
      if try !becomes("Søker \(token)\nBarn \(token) Oslo", text, count: 2) { missed += 1 }
    }
    #expect(missed == 0)
  }

  @Test(arguments: SlowSearch.boxSigns)
  func aDateBesideTheRowStays(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for date in ["05.02.2027", boxed("05022027"), "0 5 . 0 2 . 2 0 2 7"] {
      for gap in [" ", "\n", " | "] {
        // By chance the figures can be read as another number or date.
        var number = number(.fodselsnummer, using: &rng)
        while NorwegianIDChecksum.isValid(
          ("05022027" + number.first.prefix(3)).compactMap(\.wholeNumberValue))
          || NorwegianIDChecksum.isValid(
            (number.last.suffix(3) + "05022027").compactMap(\.wholeNumberValue))
          || CandidateScanner.isDate((number.last + "050").compactMap(\.wholeNumberValue))
        { number = self.number(.fodselsnummer, using: &rng) }
        let row = "\(boxed(number.first)) \(sign) \(boxed(number.last))"
        // The year of a date with dots directly before the row makes ten boxes in a row with it, and
        // those go whole (P100).
        let places = [("", "\(gap)\(date)")] + (date.contains(" . ") ? [] : [("\(date)\(gap)", "")])
        for (before, after) in places
        where try !becomes("Se \(before)\(token)\(after) Oslo", "Se \(before)\(row)\(after) Oslo") {
          missed += 1
        }
      }
    }
    #expect(missed == 0)
  }

  /// A list number on the next line is no part of the row, whatever the last five digits are.
  @Test func aDigitOnTheNextLineHidesNothing() throws {
    #expect(try becomes("Fnr \(token)\n2 barn", "Fnr \(boxed(first)) - 0 1 0 2 3\n2 barn"))
  }

  // MARK: Dates

  /// Random figures: about 1 in 121 would pass the checksum together with a part of the date.
  /// `~` is the sign.
  @Test(arguments: SlowSearch.boxSigns)
  func noDateLosesAPart(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var forms = [
      "0 5 0 2 2 0 2 7 ~ # # # # #", "0 5 . 0 2 . 2 0 2 7 ~ # # # # #",
      "0 5 . 0 2 2 0 2 7 ~ # # # # #", "0 5 0 2 2 0 2 7~1 2 0 2 2 0 2 7",
      "0 5 . 0 2 . 2 0 2 7 ~ 1 2 . 0 2 . 2 0 2 7", "0 5 0 2 2 7 ~ 1 2 0 2 2 7",
      "0 5 0 2 2 # ~ 1 2 0 2 2 0 2 #", "0|5|0|2|2|0|2|7|~|#|#|#|#|#", "0 5 ~ 0 2 ~ 2 0 2 7",
      "0 5 ~ 0 2 ~ 2 #", "0\n5\n0\n2\n2\n#\n~\n1\n2\n0\n2\n2\n#",
      "05.02.2027 ~ 12.02.2027", "05.02.2027 ~ # # # # #", "05.02.2027~#####", "05.02.2027 ~ ##:##",
    ]
    // The hyphen and the dot have always been separators in every place.
    if SlowSearch.middleSigns.contains(sign) {
      forms += [
        "05 02 2027 ~ #####", "05/02/2027 ~ #####", "05-02-2027 ~ #####", "05.02.27 ~ ##:##",
        "05022027 ~ ###", "05~02~2027 ###", "05022027 ~ #####",
      ]
    }
    for form in forms {
      var changed = 0
      for trial in 0..<400 {
        let text = filled(form, using: &rng).replacing("~", with: String(sign))
        let before = trial.isMultiple(of: 4) && !form.hasPrefix("05") ? "Fnr. sendt. " : ""
        if try !stays("\(before)Frist \(text) Oslo") { changed += 1 }
      }
      #expect(changed == 0, "\(form)")
    }
  }

  // MARK: Not in boxes

  @Test(arguments: SlowSearch.boxSigns)
  func aSignBetweenTheTwoPartsIsASeparator(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for kind in GeneratedIDNumbers.Kind.allCases {
      for middle in around(sign) {
        let number = number(kind, using: &rng)
        let (a, b) = number
        for form in ["\(a)\(middle)\(b)", "\(a.prefix(2)) \(a.dropFirst(2))\(middle)\(b)"]
        where try !becomes("Se \(token) i dag", "Se \(form) i dag") { missed += 1 }
      }
    }
    #expect(missed == 0)
    for middle in around(sign) {
      let number = first + middle + last
      #expect(try stays("Se \(number) i dag"))
      #expect(try becomes("Fødselsnummer: \(token) Oslo", "Fødselsnummer: \(number) Oslo"))
    }
  }

  /// In lists and between figures a bullet is no separator.
  @Test(arguments: SlowSearch.middleSigns)
  func aMiddleSignElsewhereIsNoSeparator(_ sign: Character) throws {
    for figures in [
      "\(sign) 1500\n\(sign) 2300\n\(sign) 450", "1 500 \(sign) 2 300 \(sign) 450",
      "01\(sign)02\(sign)03\(sign)12345", "01020\(sign)312345", "0102031\(sign)2345",
      "010203\(sign)\(sign)12345", "010203-\(sign)12345", "010203\(sign)1234",
      "010203\(sign)123456",
      "12 34 \(sign) 56 78 90 1",
    ] {
      #expect(try stays("Fnr: \(figures) Oslo"), "\(figures)")
    }
  }

  // MARK: Other figures

  @Test(arguments: SlowSearch.boxSigns)
  func otherFiguresStay(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    for form in [
      "Konto # # # # ~ # # ~ # # # # #", "Tlf. # # # # # # # #", "Tlf. # # ~ # # ~ # # ~ # #",
      "Org.nr. # # # ~ # # # ~ # # #", "Beløp # # # # # ~ # #", "Sak # # # # ~ # # # # # #",
      "Sak # # # # # ~ # # # # # #", "Rad # # # # # # ~ # # # #", "Rad # # # # # # ~ ~ # # # # #",
      "Rad # # # # # # ~ ##### ", "Rad # # # # # # / # # # # #", "Rad # # # # # # : # # # # #",
      "Rad # # # # # # x # # # # #", "Rad ## # # # # ~ # # # # #",
    ] {
      var changed = 0
      for _ in 0..<300 {
        let text = filled(form, using: &rng).replacing("~", with: String(sign))
        if try !stays("\(text) Oslo") { changed += 1 }
      }
      #expect(changed == 0, "\(form)")
    }
  }

  // MARK: Characters that look like others

  /// Full-width digits and blank braille cells do not hide a number (P161).
  @Test func anotherShapeOfDigitOrSpaceHidesNothing() throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for _ in 0..<20 {
      let number = number(.fodselsnummer, using: &rng)
      let wide = (number.first + number.last).compactMap(\.wholeNumberValue)
        .compactMap { Unicode.Scalar(0xFF10 + UInt32($0)) }.map { String($0) }
      let (six, five) = (wide.prefix(6), wide.suffix(5))
      for text in [
        wide.joined(), "\(six.joined()) \(five.joined())", wide.joined(separator: " "),
        "\(six.joined(separator: " ")) - \(five.joined(separator: " "))",
        "\(number.first)\u{2800}\(number.last)",
        "\(boxed(number.first, "\u{2800}"))\u{2800}-\u{2800}\(boxed(number.last, "\u{2800}"))",
      ] where try !becomes("Se \(token) i dag", "Se \(text) i dag") { missed += 1 }
    }
    #expect(missed == 0)
  }

  // MARK: All forms

  /// Random rows, signs, labels and dates: exactly what `SlowSearch` finds is found.
  @Test func randomTexts() throws {
    var rng = SystemRandomNumberGenerator()
    var different = 0
    var left = 0
    var found = 0
    for _ in 0..<3_000 {
      let text = randomText(using: &rng)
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

  private func randomText(using rng: inout SystemRandomNumberGenerator) -> String {
    func pick(_ choices: [String]) -> String { choices.randomElement(using: &rng)! }
    let signs = SlowSearch.boxSigns.map(String.init) + ["/", ":", "||", "x", ""]
    var text = ""
    for _ in 0..<Int.random(in: 1...3, using: &rng) {
      text += pick(["", "", "Fnr ", "Fødselsnummer\n", "Se ", "7 ", "0 5 0 2 2 0 2 7 ", "0 5 . "])
      let number = number(.fodselsnummer, using: &rng)
      let gap = pick([" ", " ", "|", " | ", "\n"])
      let digits = pick([
        "\(number.first)~\(number.last)", "\(number.first)~\(number.last)", "010203~12345",
        "050227~120227", "05022027~#####", "022027~#####", "010203~01023", "#####~######",
        "######~####", "\(number.first)~\(number.last)###", "###\(number.first)~\(number.last)",
      ])
      let sign = pick(["", " ", "\n", " | ", "|"]) + pick(signs) + pick(["", " ", "\n", " | "])
      text += boxed(filled(digits, using: &rng), gap).replacing("\(gap)~\(gap)", with: sign)
      text += pick([" ", "\n", " 2 barn ", "\n2 barn ", " 05.02.2027 ", " kr ", " | ", "3 "])
    }
    return text
  }

  @Test(arguments: [
    "7 ", "7 - ", "-", " \u{2022}", "1 2 3 4 5 6 - ", "1 2 3 4 5 6 - 1 2 3 4 5\n",
    "0 5 0 2 2 0 2 7 \u{B7} ", "010203\u{2022}12345 ",
  ])
  func aLongPageIsQuick(_ piece: String) {
    let page = String(repeating: piece, count: PageLimits.maxCharacters / piece.count)
    let time = ContinuousClock().measure { _ = NorwegianIDRule().ranges(in: page + "7") }
    #expect(time < .seconds(20))
  }
}
