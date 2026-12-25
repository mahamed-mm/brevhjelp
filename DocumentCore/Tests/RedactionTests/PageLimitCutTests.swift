import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// Review M1, end to end: `PageLimits` cuts an over-long page before redaction. Whatever
/// part of a generated valid number falls at the cut, nothing of it reaches the
/// `RedactedText`. Counts only: the numbers are never printed.
@Suite struct PageLimitCutTests {
  @Test func cutAcrossAGeneratedNumberLeavesNoDigits() throws {
    var rng = SystemRandomNumberGenerator()
    var clean = 0
    var cases = 0
    for offset in 0...13 {
      for kind in GeneratedIDNumbers.Kind.allCases {
        let number = ModeV.digitString(GeneratedIDNumbers.make(kind, using: &rng))
        let spaced = String(number.prefix(6)) + " " + String(number.suffix(5))
        for form in [number, spaced] {
          let filler = String(repeating: "x", count: PageLimits.maxCharacters - offset - 1)
          let doc = try RecognizedDocument(pages: [
            Redact.page(1, [filler + " " + form + " slutt"])
          ])
          let text = Redact.engine.redact(PageLimits.apply(doc).document).text.value
          cases += 1
          if !text.contains(where: \.isNumber) && Redact.noValidRun(in: text) { clean += 1 }
        }
      }
    }
    #expect(cases == 84)
    #expect(clean == cases)
  }
}
