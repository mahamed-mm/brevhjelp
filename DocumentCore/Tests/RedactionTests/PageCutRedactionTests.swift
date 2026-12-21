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
}
