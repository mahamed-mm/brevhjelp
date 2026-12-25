import TestMaterial
import Testing

@testable import Redaction

/// One negative control of evals/README.md 6.3. Tests are named by `id` only.
struct NegativeControl: Sendable, CustomTestStringConvertible {
  let id: String
  let text: String
  var testDescription: String { id }
}

/// N01–N11 verbatim, plus N11's 11-digit form that 6.3 requires in addition.
let negativeControlSet: [NegativeControl] = [
  .init(id: "N01", text: "Telefon: 12 34 56 78"),
  .init(id: "N02", text: "KID: 0102031234567"),
  .init(id: "N03", text: "Kontonummer: 1234 56 78903"),
  .init(id: "N04", text: "Saksnummer: 20261220001"),
  .init(id: "N05", text: "Dato: 01.02.2003"),
  .init(id: "N06", text: "Beløp: 12 345,00 kr"),
  .init(id: "N07", text: "Postboks 1234, 0001 Oslo"),
  .init(id: "N08", text: "Org.nr. 123 456 789"),
  .init(id: "N09", text: "SOSIALHJELP 2026"),
  .init(id: "N10", text: "Referanse 2026/12345-6"),
  .init(id: "N11", text: "KID-nummer: 0102031234567"),
  .init(id: "N11-11", text: "KID-nummer: 01020312345"),
]

@Suite("Negative controls (evals 6.3)")
struct NegativeControlTests {
  private let token = RedactedText.token

  @Test func setIsComplete() {
    #expect(negativeControlSet.count == 12)
    let ids = (1...11).map { $0 < 10 ? "N0\($0)" : "N\($0)" } + ["N11-11"]
    #expect(negativeControlSet.map(\.id) == ids)
  }

  /// Mode I: the string as written is left byte-identical. Mode V: it stays
  /// byte-identical in a text that also carries a generated valid number on the
  /// next line, which is removed.
  @Test(arguments: negativeControlSet)
  func negativeControls(_ n: NegativeControl) throws {
    let alone = try Redact.text(n.text)
    let identical = Array(alone.text.value.utf8) == Array(n.text.utf8)
    #expect(identical, "\(n.id)")
    #expect(alone.report.count == 0, "\(n.id)")

    var rng = SystemRandomNumberGenerator()
    var survived = true
    var generated: [[Int]] = []
    for trial in 0..<25 {
      let kind = GeneratedIDNumbers.Kind.allCases[trial % 3]
      let number = GeneratedIDNumbers.make(kind, using: &rng)
      generated.append(number)
      let digits = ModeV.digitString(number)
      let result = try Redact.text("\(n.text)\nog \(digits.prefix(6)) \(digits.suffix(5))")
      let expected = "\(n.text)\nog \(token)"
      if Array(result.text.value.utf8) != Array(expected.utf8) || result.report.count != 1 {
        survived = false
      }
    }
    #expect(survived, "\(n.id)")
    let committed = RepositoryDigits.containsAny(generated)
    #expect(!committed, "\(n.id)")
  }
}
