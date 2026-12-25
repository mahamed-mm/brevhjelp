import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// Forms print a sign between the date of birth and the last five digits: `d d d d d d - d d d d d`.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number with a sign after the sixth digit (P161, P163, P170)")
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

  /// With an ID label in the window one digit or two may be missing or read as a letter (P163).
  @Test(arguments: SlowSearch.boxSigns)
  func aMisreadOrMissingDigitBehindALabelChangesNothing(_ sign: Character) throws {
    // Every digit has a look-alike here, and none but the prefix is one of a real number.
    let digits = (first + last).map(String.init)
    let letters = [
      "0": ["O", "o", "Q"], "1": ["l", "I", "!", "í"], "2": ["Z", "z"], "5": ["S", "s"],
    ]
    let labels = [
      "Fødselsnummer: ", "Fødselsnummer oppgis her: ", "Fnr. (11 siffer)\n", "D-nummer søker\n",
      "Personnummer: ",
    ]
    func row(_ boxes: [String], _ gap: String, _ middle: String) -> String {
      let (six, five) = (boxes.prefix(6), boxes.suffix(5))
      return six.filter { !$0.isEmpty }.joined(separator: gap) + middle
        + five.filter { !$0.isEmpty }.joined(separator: gap)
    }
    var missed: Set<String> = []
    for label in labels {
      for gap in [" ", " | "] {
        for middle in ["\(sign)", " \(sign) ", " \(sign)\n"] {
          for i in digits.indices {
            for seen in [""] + (letters[digits[i]] ?? []) {
              // Between lines a 1 at the sign or at an end cannot be told from an edge.
              if gap != " ", "lI!".contains(seen), [0, 5, 6, 10].contains(i) { continue }
              var boxes = digits
              boxes[i] = seen
              let text = "\(label)\(row(boxes, gap, middle)) Oslo"
              if try !becomes("\(label)\(token) Oslo", text) { missed.insert("\(i) \(seen)") }
            }
            for other in digits.indices where other > i {
              var boxes = digits
              (boxes[i], boxes[other]) = ("", "")
              let text = "\(label)\(row(boxes, gap, middle)) Oslo"
              if try !becomes("\(label)\(token) Oslo", text) { missed.insert("\(i) \(other)") }
            }
          }
        }
      }
    }
    #expect(missed == [])
    for label in ["Se ", "KID-nummer: ", "Fødselsnummer\nNavn\n"] {
      #expect(try stays("\(label)0 1 0 2 3 \(sign) 1 2 3 4 5 Oslo"))
      #expect(try stays("\(label)0 1 O 2 0 3 \(sign) 1 2 3 4 5 Oslo"))
    }
    // Eight digits, seven true ones, or a part that is too short.
    for row in [
      "0 1 0 2 \(sign) 1 2 3 4", "O 1 O 2 O 3 \(sign) 1 Z 3 4 5", "0 1 0 \(sign) 0 3 1 2 3 4 5",
      "0 1 0 2 0 3 1 \(sign) 2 3", "0 1 A 2 0 3 \(sign) 1 2 3 4 5",
    ] {
      #expect(try stays("Fnr. \(row) Oslo"), "\(row)")
    }
    // A 1 at either end that was read as a letter goes too.
    for one in ["l", "I", "!"] {
      #expect(
        try becomes("Fnr \(token) Oslo", "Fnr \(one) 1 0 2 0 3 \(sign) 1 2 3 4 \(one) Oslo"))
    }
    // The last letter of a word is no box, nor is the first of one.
    #expect(
      try becomes("Fnr fås \(token) so", "Fnr fås 0 1 0 2 3 \(sign) 1 2 3 4 so"))
    // `D` counts as 0 between digits only, and more boxes than eleven leave the nearest.
    #expect(
      try becomes("Fnr \(token) Oslo", "Fnr 0 1 D 2 0 3 \(sign) 1 2 3 4 5 Oslo"))
    #expect(
      try becomes("Fnr D \(token) D Oslo", "Fnr D 1 0 2 0 3 \(sign) 1 2 3 4 D Oslo"))
    #expect(
      try becomes("Fnr 7 7 \(token) Oslo", "Fnr 7 7 0 1 0 2 0 3 \(sign) 1 2 3 4 Oslo"))
  }

  /// The date stays beside a row with a digit missing as well.
  @Test(arguments: SlowSearch.boxSigns)
  func aDateBesideARowWithAMissingDigitStays(_ sign: Character) throws {
    for row in ["0 1 0 2 \(sign) 1 2 3 4 5", "0 1 0 2 3 \(sign) 1 2 3 4"] {
      for date in ["05.02.2027", "0 5 . 0 2 . 2 0 2 7", "0 5 / 0 2 / 2 0 2 7"] {
        // Five boxes behind the year are nine in a row, and those go whole (P100).
        if row.hasPrefix("0 1 0 2 3"), date.hasPrefix("0 ") { continue }
        #expect(try becomes("Fnr \(date) \(token) Oslo", "Fnr \(date) \(row) Oslo"), "\(date)")
      }
    }
    for date in ["05.02.2027", "0 5 . 0 2 . 2 0 2 7", "0 5 / 0 2 / 2 0 2 7"] {
      let row = "0 1 0 2 0 3 \(sign) 1 2 3 4"
      #expect(try becomes("Fnr \(token) \(date) Oslo", "Fnr \(row) \(date) Oslo"), "\(date)")
    }
  }

  // MARK: Digits that look like a date

  /// A number whose digits pass `isWanted`.
  private func digits(
    using rng: inout SystemRandomNumberGenerator, where isWanted: ([Int]) -> Bool
  ) -> [Int] {
    while true {
      let number = GeneratedIDNumbers.make(
        GeneratedIDNumbers.Kind.allCases.randomElement(using: &rng)!, using: &rng)
      if isWanted(number) { return number }
    }
  }

  private func isDayAndMonth(_ four: ArraySlice<Int>) -> Bool {
    CandidateScanner.isDate(four + [2, 0, 2, 7])
  }

  private func row(_ number: [Int], _ sign: Character) -> String {
    let digits = ModeV.digitString(number)
    return "\(boxed(digits.prefix(6))) \(sign) \(boxed(digits.suffix(5)))"
  }

  /// `row` goes as a whole. What stands beside it may go with it (P100).
  private func isRemoved(_ row: String, _ before: String, _ after: String) -> Bool {
    let text = before + row + after
    let start = text.index(text.startIndex, offsetBy: before.count)
    let end = text.index(start, offsetBy: row.count)
    return NorwegianIDRule().ranges(in: text)
      .contains { $0.lowerBound <= start && $0.upperBound >= end }
  }

  /// A valid number goes, also when its own digits are a date together with what stands beside it
  /// (P170).
  @Test(arguments: ["-", "\u{2022}"] as [Character])
  func aValidNumberIsFoundBeforeADateBesideIt(_ sign: Character) {
    var rng = SystemRandomNumberGenerator()
    var missed: [String: Int] = [:]
    for _ in 0..<4_000 {
      let begins = row(digits(using: &rng) { isDayAndMonth($0[6..<10]) }, sign)
      let ends = row(digits(using: &rng) { isDayAndMonth($0[7..<11]) }, sign)
      // Behind a day and a 0 the first four digits are the month and the century.
      let century = row(digits(using: &rng) { $0[0] > 0 && $0[1] == 2 && $0[2] == 0 }, sign)
      let day = boxed(String(Int.random(in: 101...128, using: &rng)).suffix(2))
      let year = filled("2 0 2 #", using: &rng)
      for label in ["Se ", "Fødselsnummer: "] {
        for (row, before, after, name) in [
          (begins, "", " \(year) Oslo", "begins, year"),
          (begins, "", "\n\(year) Oslo", "begins, year below"),
          (begins, "", " S Oslo", "begins, S"), (begins, "", " O Oslo", "begins, O"),
          (ends, "", " \(year) Oslo", "ends, year"),
          (ends, "", "\n\(year) Oslo", "ends, year below"),
          (century, "\(day) 0 ", " Oslo", "three before"),
        ] where !isRemoved(row, label + before, after) {
          missed["\(label)\(name)", default: 0] += 1
        }
      }
    }
    #expect(missed == [:])
  }

  @Test(arguments: ["-", "\u{2022}"] as [Character])
  func twoNumbersBelowEachOtherAreNoDate(_ sign: Character) {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for _ in 0..<400 {
      let upper = row(digits(using: &rng) { isDayAndMonth($0[6..<10]) && $0[10] == 2 }, sign)
      let lower = row(digits(using: &rng) { $0[0] == 0 }, sign)
      for label in ["Se ", "Fødselsnummer: "]
      where !isRemoved(upper, label, "\n\(lower) Oslo")
        || !isRemoved(lower, "\(label)\(upper)\n", " Oslo")
      { missed += 1 }
    }
    #expect(missed == 0)
  }

  // MARK: One part in boxes

  @Test(arguments: SlowSearch.boxSigns)
  func aNumberWithOnePartInBoxesIsRemoved(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for kind in GeneratedIDNumbers.Kind.allCases {
      for middle in around(sign) + ["|\(sign)|", " | \(sign) | "] {
        for gap in [" ", "|", " | "] {
          let (a, b) = number(kind, using: &rng)
          for row in ["\(a)\(middle)\(boxed(b, gap))", "\(boxed(a, gap))\(middle)\(b)"] {
            for (before, after) in [("Se ", " Oslo"), ("", ""), ("Nr. ", ", 05.12.2026")]
            where try !becomes("\(before)\(token)\(after)", "\(before)\(row)\(after)") {
              missed += 1
            }
          }
        }
      }
    }
    #expect(missed == 0)
    for row in ["\(first) \(sign) \(boxed(last))", "\(boxed(first)) \(sign) \(last)"] {
      #expect(try stays("Se \(row) Oslo"))
      #expect(try becomes("Fødselsnummer: \(token) Oslo", "Fødselsnummer: \(row) Oslo"))
      let far = "Fødselsnummer oppgis her: "
      if SlowSearch.middleSigns.contains(sign) {
        #expect(try stays("\(far)\(row) Oslo"))
      } else {
        #expect(try becomes("\(far)\(token) Oslo", "\(far)\(row) Oslo"))
      }
    }
    #expect(try becomes("Fnr \(token) Oslo", "Fnr O10203 \(sign) \(boxed(last)) Oslo"))
    #expect(try becomes("Fnr \(token) Oslo", "Fnr \(boxed(first)) \(sign) 1234S Oslo"))
    // Around the other signs the label rule takes the ten digits it can reach.
    if SlowSearch.middleSigns.contains(sign) {
      #expect(try stays("Fnr 7\(first) \(sign) \(boxed(last)) Oslo"))
      #expect(try stays("Fnr \(boxed(first)) \(sign) \(last)6 Oslo"))
    }
  }

  // MARK: Dates

  /// Around a bullet or a middle dot a label means only what stands directly behind it (P163):
  /// what follows the number in a line or a list stays.
  @Test(arguments: SlowSearch.middleSigns)
  func aLabelMeansNothingForWhatStandsFurtherOn(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    let number = first + last
    for (before, after) in [
      ("Fnr: \(number) ~ Frist ", "05.12.26 ~ ## ### kr"),
      ("Fnr: \(number)\nFrist ", "05.12.26 ~ ## ### kr"),
      ("Fnr: \(first) \(last) ~ ", "05.12.26 ~ #####"),
      ("Fnr: \(number)\n~ ", "05.12.26\n~ ##### kr"),
      ("Fødselsnummer: se over\n~ ", "### ###\n~ ## ###"),
      ("Fnr. sendt. Org.nr. ", "### ### ### ~ ## ###"),
      ("Fnr: ukjent. Tlf ", "## ## ## ## ~ #####"),
      ("Fødselsnummer oppgis her: ", "###### ~ #####"),
    ] {
      var changed = 0
      for _ in 0..<200 {
        var rest = ""
        repeat {
          rest = filled(after, using: &rng).replacing("~", with: String(sign))
        } while !SlowSearch.validNumbers(in: rest).isEmpty
        let start = before.replacing("~", with: String(sign))
        let hasNumber = before.contains(last)
        let expected = start.replacing(number, with: token)
          .replacing("\(first) \(last)", with: token)
        if try !becomes(expected + rest, start + rest, count: hasNumber ? 1 : 0) { changed += 1 }
      }
      #expect(changed == 0, "\(before)\(after)")
    }
    for label in [
      "Fødselsnummer ", "Fnr.: ", "D-nummer\n", "Fnr. (11 siffer): ", "Pers. nr | ",
      "rødselsnummer ",
    ] {
      let row = "\(first) \(sign) \(last)"
      #expect(try becomes("\(label)\(token) Oslo", "\(label)\(row) Oslo"), "\(label)")
    }
  }

  /// Random figures: about 1 in 121 would pass the checksum together with a part of the date.
  /// `~` is the sign.
  @Test(arguments: SlowSearch.boxSigns)
  func noDateLosesAPart(_ sign: Character) throws {
    var rng = SystemRandomNumberGenerator()
    var forms = [
      "0 5 0 2 2 0 2 7 ~ # # # # #", "0 5 . 0 2 . 2 0 2 7 ~ # # # # #",
      "0 5 0 2 2 0 2 7 ~ # # # #", "0 5 0 2 2 0 2 7 ~ # # #", "# # ~ 0 5 0 2 2 0 2 7",
      "0 5 0 2 ~ 2 0 2 7", "O 5 0 2 2 0 2 7 ~ # # # # #", "3 O 5 0 2 2 0 2 7 ~ # # # # #",
      "0 5 0 2 2 0 2 7 ~ #####", "0 5 . 0 2 . 2 0 2 7 ~ #####", "0 5 . 0 2 2 0 2 7 ~ #####",
      "0 5 . 0 2 . 2 0 2 7 ~ # # . # #", "###### ~ 0 5 . 0 2 . 2 0 2 7",
      "# # # # # # ~ 05.02.2027",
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
        "05/02/2027 ~ # # # # #", "05 02 2027 ~ # # # # #", "05022027 ~ ###",
        "###### ~ 0 5 0 2 2 0 2 7", "###### ~ 1 2 0 2 2 7", "05~02~2027 ###", "05022027 ~ #####",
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
      "Rad # # # # # # / # # # # #", "Rad # # # # # # : # # # # #",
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
        "010203~1234", "01023~12345", "0102~20271", "010203~123405022027", "050220270102~12345",
        "\(number.first)~\(number.last)202#",
      ])
      let sign = pick(["", " ", "\n", " | ", "|"]) + pick(signs) + pick(["", " ", "\n", " | "])
      let parts = filled(digits, using: &rng).split(separator: "~").map { part -> String in
        if Int.random(in: 0...3, using: &rng) == 0 { return String(part) }
        // Now and then a digit is dropped or read as a letter.
        let read = part.map { c -> String in
          let letters = SlowSearch.lookAlikes.filter { $0.digit == c.wholeNumberValue }
          switch Int.random(in: 0...23, using: &rng) {
          case 0: return ""
          case 1: return letters.randomElement(using: &rng).map { String($0.seen) } ?? "x"
          default: return String(c)
          }
        }
        return read.filter { !$0.isEmpty }.joined(separator: gap)
      }
      text += parts.joined(separator: sign)
      text += pick([
        " ", "\n", " 2 barn ", "\n2 barn ", " 05.02.2027 ", " kr ", " | ", "3 ", " S ", " O ",
      ])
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
