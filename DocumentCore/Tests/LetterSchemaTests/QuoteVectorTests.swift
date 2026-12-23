import DocumentText
import Foundation
import Redaction
import Testing

@testable import LetterSchema

private struct NormalisationVector: Decodable {
  let id: String
  let input: String
  let expected: String
  let rule: String
}

private struct MatchVector: Decodable {
  let id: String
  let text: String
  let quote: String
  let expected: String
  let reason: String
}

private struct AnchorVector: Decodable {
  let id: String
  let text: String
  let quote: String
  let expected: String
  let letterDate: String?

  enum CodingKeys: String, CodingKey {
    case id, text, quote, expected
    case letterDate = "letter_date"
  }
}

private func loadVectors<T: Decodable>(_ name: String, as type: T.Type) throws -> [T] {
  let url = try #require(
    Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors"))
  return try JSONDecoder().decode([T].self, from: Data(contentsOf: url))
}

/// Mints a `RedactedText` from an arbitrary string through the public
/// "no redaction" path (empty rule list).
func redacted(_ text: String) throws -> RedactedText {
  let page = RecognizedPage(
    number: 1, lines: [TextLine(string: text, boundingBox: .zero, confidence: 1)])
  let document = try RecognizedDocument(pages: [page])
  return RedactionEngine(rules: []).redact(document).text
}

@Suite struct QuoteVectorTests {
  @Test func normalisationVectors() throws {
    let vectors = try loadVectors("quote-normalisation-vectors", as: NormalisationVector.self)
    #expect(vectors.count == 24)
    for v in vectors {
      let actual = QuoteNormaliser.normalise(v.input)
      #expect(
        Array(actual.unicodeScalars) == Array(v.expected.unicodeScalars),
        "normalisation vector \(v.id)")
    }
  }

  @Test func matchVectors() throws {
    let vectors = try loadVectors("quote-match-vectors", as: MatchVector.self)
    #expect(vectors.count == 17)
    for v in vectors {
      let ok = QuoteCheck.verifies(v.quote, in: try redacted(v.text))
      #expect(ok == (v.expected == "pass"), "match vector \(v.id)")
    }
  }

  /// The start of a counted deadline, shared with the proxy (pipeline 7.2).
  @Test func deadlineAnchorVectors() throws {
    let vectors = try loadVectors("deadline-anchor-vectors", as: AnchorVector.self)
    #expect(vectors.count == 230)
    for v in vectors {
      // The same default as in proxy/tests/test_anchor.py.
      let date = try #require(NorwegianDates.components(iso: v.letterDate ?? "2026-11-24"))
      let ok = DeadlineAnchor.startsAtLetterDate(
        v.quote, in: try redacted(v.text), letterDate: date)
      #expect(ok == (v.expected == "pass"), "anchor vector \(v.id)")
    }
  }

  @Test func minimumLengthBoundary() throws {
    let text = try redacted("Frist: abcdefgh og mer tekst")
    #expect(!QuoteCheck.verifies("abcdefg", in: text))
    #expect(QuoteCheck.verifies("abcdefgh", in: text))
  }

  @Test func minimumLengthCountsScalars() throws {
    // "x" + combining acute has no precomposed form: 4 graphemes, 8 scalars.
    let eight = "x\u{0301}x\u{0301}x\u{0301}x\u{0301}"
    let seven = "x\u{0301}x\u{0301}x\u{0301}x"
    let text = try redacted("før " + eight + " etter")
    #expect(QuoteNormaliser.normalise(eight).unicodeScalars.count == 8)
    #expect(QuoteCheck.verifies(eight, in: text))
    #expect(!QuoteCheck.verifies(seven, in: text))
  }
}
