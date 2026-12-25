import ExplainClient
import Foundation
import LetterSchema
import Redaction
import TestMaterial
import Testing

/// All end-to-end suites nest here so they run one at a time: the disk snapshot and the
/// log read must not see another pipeline test's activity.
@Suite(.serialized) enum Pipeline {}

extension Pipeline {
  @Suite struct EndToEndTests {
    @Test func fullChainL01() async throws {
      var rng = SystemRandomNumberGenerator()
      let number = GeneratedIDNumbers.fodselsnummer(using: &rng)
      let stub = try await LocalStub(mode: .respond(status: 200, body: L01.response()))
      defer { stub.stop() }

      let run = try await Chain.run(L01.pages(idNumber: number), endpoint: stub.endpoint)

      // Exactly one request, and it is the request the chain built.
      #expect(stub.bodies == [run.letter.request.body])
      let body = String(decoding: run.letter.request.body, as: UTF8.self)
      // Bools only, so a failure can never print the number or the letter text.
      let carriesToken = body.contains(RedactedText.token)
      let leaksNumber = body.contains(number)
      #expect(carriesToken)
      #expect(!leaksNumber)
      #expect(run.letter.removedCount == 1)

      // The sent `text` is the redacted text, page count 2, schema 1.0, nothing else.
      let object = try #require(
        try JSONSerialization.jsonObject(with: run.letter.request.body) as? [String: Any])
      #expect(Set(object.keys) == ["schema_version", "text", "page_count"])
      let textMatches = (object["text"] as? String) == run.letter.text.value
      #expect(textMatches)
      #expect(object["page_count"] as? Int == 2)
      #expect(object["schema_version"] as? String == "1.0")

      #expect(run.readBack.sender?.value == "NAV")
      // Ruling R9: OCR text is not byte-identical to the fixture, so quotes may fail and
      // the exact variant can move; it must not fall back to the "not sure" screen.
      let variant = try run.result.get().variant
      #expect(variant != .lowConfidenceA)
    }
  }
}
