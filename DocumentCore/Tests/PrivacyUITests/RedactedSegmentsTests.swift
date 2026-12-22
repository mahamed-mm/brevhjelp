import DocumentText
import Redaction
import Testing

@testable import PrivacyUI

/// Controller ruling R4: a `RedactedText` through the public no-redaction path.
func makeRedacted(_ string: String) throws -> RedactedText {
  let line = TextLine(string: string, boundingBox: .zero, confidence: 1)
  let document = try RecognizedDocument(pages: [RecognizedPage(number: 1, lines: [line])])
  return RedactionEngine(rules: []).redact(document).text
}

@Suite struct RedactedSegmentsTests {
  let token = RedactedText.token

  @Test func segmentsSplitOnToken() throws {
    let text = try makeRedacted("a \(token) b")
    #expect(RedactedSegments.segments(of: text) == [.text("a "), .chip, .text(" b")])
  }

  @Test func segmentsAdjacentTokens() throws {
    let text = try makeRedacted("\(token)\(token) x")
    #expect(RedactedSegments.segments(of: text) == [.chip, .chip, .text(" x")])
  }

  @Test func segmentsNoToken() throws {
    let text = try makeRedacted("plain text")
    #expect(RedactedSegments.segments(of: text) == [.text("plain text")])
  }

  @Test func segmentsTokenAtEdges() throws {
    let text = try makeRedacted("\(token) mid \(token)")
    #expect(RedactedSegments.segments(of: text) == [.chip, .text(" mid "), .chip])
  }

  /// Letter text that was saved or sent is a plain string with the same token.
  @Test func displayTextSplitsLikeRedactedText() throws {
    for string in ["a \(token) b", "\(token)\(token) x", "plain text", "\(token)", ""] {
      let text = try makeRedacted(string)
      #expect(
        RedactedSegments.segments(ofDisplayText: string) == RedactedSegments.segments(of: text),
        "\(string)")
    }
    #expect(
      RedactedSegments.segments(ofDisplayText: "nr. \(token).")
        == [.text("nr. "), .chip, .text(".")])
  }
}
