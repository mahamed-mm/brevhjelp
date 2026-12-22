import DocumentText
import Foundation
import LetterPipeline
import LetterSchema
import Redaction
import Testing

/// The safety order: page limit, redaction, request, then quote guard, link guard, routing
/// (review M7). Public API only, as the app uses it.
@Suite struct PrepareTests {
  @Test func twelvePagesArePreparedAsTen() throws {
    let pages = (1...12).map { "Dette er side nummer \($0) av brevet." }
    let letter = LetterPipeline.prepare(try Letter.document(pages: pages))
    #expect(letter.wasTruncated)
    #expect(letter.removedCount == 0)
    let sent = try sentObject(letter)
    #expect(sent["page_count"] as? Int == 10)
    let text = try #require(sent["text"] as? String)
    #expect(PageMarker.pages(in: text) == Array(2...10))
    #expect(text.contains("side nummer 10 av"))
    #expect(!text.contains("side nummer 11 av"))
  }

  @Test func idNumberNeverInRequest() throws {
    var rng = SystemRandomNumberGenerator()
    let number = GeneratedIDNumbers.fodselsnummer(using: &rng)
    let letter = LetterPipeline.prepare(
      try Letter.document(pages: ["NAV\nFødselsnummer: \(number)\nVedtak", "Side to."]))
    #expect(letter.removedCount == 1)
    #expect(!letter.wasTruncated)
    // Bools only, so a failure can never print the number.
    let body = String(decoding: letter.request.body, as: UTF8.self)
    let carriesToken = body.contains(RedactedText.token)
    let leaksNumber = body.contains(number) || letter.text.value.contains(number)
    #expect(carriesToken)
    #expect(!leaksNumber)
  }

  /// What the app may show as "this is sent" is what is sent, in the pinned payload.
  @Test func requestCarriesThePreparedText() throws {
    let letter = LetterPipeline.prepare(try Letter("L05").document)
    let sent = try sentObject(letter)
    #expect(Set(sent.keys) == ["schema_version", "text", "page_count"])
    #expect(sent["text"] as? String == letter.text.value)
    #expect(sent["page_count"] as? Int == 2)
    let version = try #require(sent["schema_version"] as? String)
    #expect(LetterExplanation.knownSchemaVersions.contains(version))
  }

  private func sentObject(_ letter: PreparedLetter) throws -> [String: Any] {
    try #require(try JSONSerialization.jsonObject(with: letter.request.body) as? [String: Any])
  }
}

@Suite struct ConcludeTests {
  @Test func foreignLinkIsDropped() throws {
    let bank = try Letter("L18")
    let link = ["domain": "nav.no", "url": "https://www.nav.no/"]
    let result = conclude(try bank.answer(changing: ["official_link": link]), for: bank)
    let explanation = try #require(result.explanation)
    #expect(explanation.senderKey == .bank)
    #expect(explanation.officialLink == OfficialLink(domain: nil, url: nil))
    #expect(explanation.confidenceReasons.contains(.linkDropped))
  }

  @Test func quoteNotInLetterDropsDeadline() throws {
    let letter = try Letter("L06")
    #expect(conclude(try letter.answer(), for: letter).explanation?.deadline == "2027-02-15")

    let invented = ["deadline_source_quote": "Du må klage innen 15. februar 2027."]
    let result = conclude(try letter.answer(changing: invented), for: letter)
    let explanation = try #require(result.explanation)
    #expect(explanation.letterType == .vedtak)
    #expect(explanation.deadline == nil)
    #expect(explanation.deadlineSourceQuote == nil)
    #expect(explanation.confidenceReasons.contains(.quoteNotFound))
    #expect(result.variant == .lowConfidenceB)
  }

  @Test func schemaInvalidIsVariantA() throws {
    let letter = LetterPipeline.prepare(try Letter("L06").document)
    let result = LetterPipeline.conclude(.schemaInvalid, for: letter)
    #expect(result.explanation == nil)
    #expect(result.variant == .lowConfidenceA)
  }

  /// Variant B's heading says "We understood who sent this" (R10).
  @Test func missingSenderNeverRoutesToB() throws {
    let letter = try Letter("L06")
    let noDeadline: [String: Any] = [
      "deadline": NSNull(), "deadline_source_quote": NSNull(), "deadline_basis": NSNull(),
    ]
    let noSender: [String: Any] = ["sender": NSNull(), "sender_source_quote": NSNull()]
    func variant(_ changes: [String: Any]) throws -> ResultVariant {
      conclude(try letter.answer(changing: changes), for: letter).variant
    }
    #expect(try variant(noDeadline) == .lowConfidenceB)
    #expect(try variant(noDeadline.merging(noSender) { $1 }) == .lowConfidenceA)
    // A missing sender alone does not turn a full result into "not sure".
    #expect(try variant(noSender) == .result)
  }

  /// The table in evals/tools/test_routing.py. A correct answer also passes both guards as is.
  @Test(arguments: Letter.ids)
  func lettersRouteAsTheEvalsSay(id: String) throws {
    let letter = try Letter(id)
    let answer = try letter.answer()
    let result = conclude(answer, for: letter)
    let expected: ResultVariant =
      switch id {
      case "L01", "L13": .lowConfidenceB
      case "L20": .lowConfidenceA
      default: .result
      }
    #expect(result.variant == expected)
    #expect(result.explanation == answer)
  }

  /// A saved letter is rebuilt from its explanation alone and gets the same variant.
  @Test(arguments: Letter.ids)
  func rebuiltResultIsEqual(id: String) throws {
    let letter = try Letter(id)
    let result = conclude(try letter.answer(), for: letter)
    #expect(LetterResult(explanation: result.explanation) == result)
  }

  private func conclude(_ answer: LetterExplanation, for letter: Letter) -> LetterResult {
    LetterPipeline.conclude(.valid(answer), for: LetterPipeline.prepare(letter.document))
  }
}

@Suite struct DescriptionTests {
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"

  @Test func preparedLetterShowsCountsOnly() throws {
    let letter = LetterPipeline.prepare(try Letter.document(pages: ["Hei \(Self.canary)"]))
    #expect(letter.text.value.contains(Self.canary))
    #expect(
      "\(letter)"
        == "PreparedLetter(characters: 26, removed: 0, bytes: \(letter.request.body.count), "
        + "truncated: false)")
    expectNoCanary(in: letter)
    #expect(!(letter as Any is any Encodable))
  }

  @Test func letterResultShowsVariantOnly() throws {
    let explanation = try Letter("L06").answer(changing: [
      "sender": Self.canary, "summary_nb_easy": Self.canary,
      "contact": ["phone": Self.canary, "email": Self.canary, "source_quote": Self.canary],
    ])
    let result = LetterResult(explanation: explanation)
    #expect(result.explanation?.sender == Self.canary)
    #expect("\(result)" == "LetterResult(variant: result)")
    #expect("\(LetterResult(explanation: nil))" == "LetterResult(variant: lowConfidenceA)")
    expectNoCanary(in: result)
  }

  private func expectNoCanary(in value: some Any) {
    var dumped = ""
    dump(value, to: &dumped)
    dump([Optional(value)], to: &dumped)
    let shown = [
      "\(value)", String(describing: value), String(reflecting: value),
      String(reflecting: [Optional(value)]), dumped,
    ]
    #expect(!shown.contains { $0.contains(Self.canary) })
    #expect(Mirror(reflecting: value).children.isEmpty)
  }
}
