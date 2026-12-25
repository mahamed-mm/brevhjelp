import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// OCR returns a blank beside each sign of a number: `dd. mm. yy - nnnnn`.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number with blanks beside its signs (ruling P201)")
struct BlanksBesideASignTests {
  private let token = RedactedText.token

  /// `dd`, `mm`, `yy` and the last five digits of a number, written in every form.
  private func forms(_ n: String) -> [String] {
    let digits = Array(n)
    let (d, m, y) = (String(digits[0..<2]), String(digits[2..<4]), String(digits[4..<6]))
    let last = String(digits[6...])
    let split = "\(digits[6...8].map(String.init).joined()) \(digits[9])\(digits[10])"
    return [
      "\(d). \(m). \(y) - \(last)", "\(d) . \(m) . \(y) \(last)", "\(d) . \(m) . \(y) - \(last)",
      "\(d). \(m). \(y) \u{2013} \(last)", "\(d). \(m). \(y) \u{2014} \(last)",
      "\(d). \(m). \(y) \u{2022} \(last)", "\(d). \(m). \(y) \u{B7} \(last)",
      "\(d). \(m). \(y) | \(last)", "\(d) / \(m) / \(y) - \(last)", "\(d) - \(m) - \(y) - \(last)",
      "\(d). \(m). \(y). - \(split)", "\(d) . \(m) . \(y) -\n\(last)",
      "\(d)\u{A0}.\u{2009}\(m)\t.\u{A0}\(y)  -  \(last)",
    ]
  }

  private func becomes(_ expected: String, _ text: String) throws -> Bool {
    let result = try Redact.text(text)
    return result.text.value == expected && result.report.count == 1
      && Redact.spansAreTokens(result)
  }

  @Test func aValidNumberIsRemovedWithoutALabel() throws {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    for trial in 0..<300 {
      let kind = GeneratedIDNumbers.Kind.allCases[trial % 3]
      let number = ModeV.digitString(GeneratedIDNumbers.make(kind, using: &rng))
      for form in forms(number) where try !becomes("Se \(token) i dag", "Se \(form) i dag") {
        missed += 1
      }
    }
    #expect(missed == 0)
  }

  /// Never valid: only the label can remove these.
  @Test(arguments: ["01020312345", "45060710100", "31129912400"])
  func aMisreadNumberIsRemovedBehindALabel(_ number: String) throws {
    for form in forms(number) {
      for label in ["Fødselsnummer: ", "|Fnr| ", "Identitetsnummer: "] {
        #expect(try becomes("\(label)\(token) Oslo", "\(label)\(form) Oslo"), "\(form)")
      }
      let alone = try Redact.text("Se \(form) i dag")
      #expect(alone.report.count == 0, "\(form)")
    }
  }

  /// What was found before stays found when a figure stands behind a sign.
  @Test func aFigureBehindTheNumberHidesNothing() throws {
    for rest in ["  -  12 barn", "  -  1 500 kr", "  -  05. 12. 27"] {
      #expect(try becomes("Fnr: \(token)\(rest)", "Fnr: 010203  12345\(rest)"), "\(rest)")
    }
  }

  @Test(arguments: [
    "Frist 05.12.2026 - 12.12.2026", "Frist 05. 12. 2026 - 12. 12. 2026", "Frist 05. 12. 2026",
    "Tlf 22 33 44 55", "KID 0102031234567 - 1 500 kr", "Beløp 1 500 , 2 300 , 4 500 kr",
    "Tid 10 : 00 - 12 : 00", "Org.nr. 123 456 789", "Time: 05. 12. 2026 - 12:00",
    "Forfall: 05. 12. 2026 - 500 kr", "Time: 05 . 12 . 2026 / 12.00", "Beløp 500 - 05. 12. 2026",
    "Kl. 12:00 - 05. 12. 2026", "Perioden 05. 12. 26 - 12. 12. 26", "Se 05. 12. 2026 \u{2014} 10",
  ])
  func otherFiguresStayNearALabel(_ text: String) throws {
    for before in ["Fnr. sendt. ", ""] {
      let result = try Redact.text(before + text)
      #expect(result.report.count == 0)
    }
  }

  /// The date stays also when it passes the checksum together with the figure beside it.
  @Test func noFigureMakesADateANumber() throws {
    var lost = 0
    for figure in 100...999 {
      for text in ["Frist 05. 12. 2026 - \(figure) kr", "Rad \(figure) - 05. 12. 2026"]
      where try Redact.text(text).report.count != 0 {
        lost += 1
      }
    }
    #expect(lost == 0)
  }

  /// Only a real date is spared: the groups of a figure can look the same.
  @Test(arguments: ["45. 12. 2026 - 500", "05. 13. 2026 - 500", "05. 12. 2126 - 500"])
  func figuresThatAreNoDateAreARunBehindALabel(_ figures: String) throws {
    #expect(try becomes("Fnr: \(token) Oslo", "Fnr: \(figures) Oslo"))
  }

  /// The most blanks and signs a page can hold: the time must not grow with their square.
  @Test(arguments: [" ", ". ", " . ", "1 . ", "1          -", "12          ", "\n"])
  func aLongPageOfBlanksIsQuick(_ piece: String) {
    let page = String(repeating: piece, count: PageLimits.maxCharacters / piece.count)
    let time = ContinuousClock().measure { _ = NorwegianIDRule().ranges(in: "7\(page)7") }
    #expect(time < .seconds(20))
  }
}
