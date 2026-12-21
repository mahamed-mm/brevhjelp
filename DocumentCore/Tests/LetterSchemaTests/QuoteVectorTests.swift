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

private func loadVectors<T: Decodable>(_ name: String, as type: T.Type) throws -> [T] {
  let url = try #require(
    Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors"))
  return try JSONDecoder().decode([T].self, from: Data(contentsOf: url))
}

/// Mints a `RedactedText` from an arbitrary string through the public
/// "no redaction" path (empty rule list).
private func redacted(_ text: String) throws -> RedactedText {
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
}
