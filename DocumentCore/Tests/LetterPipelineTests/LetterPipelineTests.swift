import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import LetterSchema
import Redaction
import TestMaterial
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

  /// The request has nothing that the text on the screen does not show (P128).
  @Test func unseenCharactersAreNeverInTheRequest() throws {
    let page = "NAV\u{200B} Oslo\u{202E}\nKlage\u{AD}fristen er\u{A0}6 uker\u{E0041}.\u{FEFF}"
    let letter = LetterPipeline.prepare(try Letter.document(pages: [page]))
    let text = try #require(try sentObject(letter)["text"] as? String)
    #expect(
      text.unicodeScalars.map(\.value)
        == "NAV Oslo\nKlagefristen er\u{A0}6 uker.".unicodeScalars.map(\.value))
    #expect(letter.text.value == text)
  }

  /// What the preview shows is what is sent, also where a form is printed in boxes, in full-width
  /// digits or with blank braille cells (P161).
  @Test func anIDNumberInBoxesIsNeverInTheRequest() throws {
    var rng = SystemRandomNumberGenerator()
    let zero = try #require("\u{FF10}".unicodeScalars.first).value
    for gap in [" ", "\u{2800}"] {
      for isFullWidth in [false, true] {
        let number = GeneratedIDNumbers.fodselsnummer(using: &rng).filter(\.isNumber)
        let boxes = number.compactMap(\.wholeNumberValue).map { digit in
          isFullWidth
            ? Unicode.Scalar(zero + UInt32(digit)).map { String($0) } ?? "" : String(digit)
        }
        let row =
          boxes.prefix(6).joined(separator: gap) + "\(gap)-\(gap)"
          + boxes.suffix(5).joined(separator: gap)
        let page = "NAV\nSe \(row) i saken\nFrist \u{FF10}5.02.2027"
        let letter = LetterPipeline.prepare(try Letter.document(pages: [page]))
        let text = try #require(try sentObject(letter)["text"] as? String)
        // Bools only, so a failure can never print the number.
        let isRemoved = text == "NAV\nSe \(RedactedText.token) i saken\nFrist 05.02.2027"
        let isShown = letter.text.value == text
        #expect(isRemoved)
        #expect(isShown)
        #expect(letter.removedCount == 1)
      }
    }
  }

  // The proxy refuses more than 40 000 code points or 49 152 bytes for good: "Try again" sends
  // the same bytes. A removed number grows the text: the token is longer than an ID number.

  @Test func fullLetterStaysWithinTheLimitAfterRedaction() throws {
    var rng = SystemRandomNumberGenerator()
    var pages = ["Fødselsnummer: \(spacedNumber(using: &rng))\nVedtak"]
    pages += Array(repeating: String(repeating: "x", count: 4_000), count: 8) + [""]
    let used = try Letter.document(pages: pages).joinedText.unicodeScalars.count
    pages[9] = String(repeating: "x", count: 40_000 - used)
    let document = try Letter.document(pages: pages)
    #expect(document.joinedText.unicodeScalars.count == 40_000)

    let letter = LetterPipeline.prepare(document)
    #expect(letter.wasTruncated)
    #expect(letter.removedCount == 1)
    try expectWithinLimits(letter, pages: 9)
  }

  @Test func overLongPageStaysWithinTheLimitAfterRedaction() throws {
    var rng = SystemRandomNumberGenerator()
    let page =
      "Fødselsnummer: \(spacedNumber(using: &rng))\n" + String(repeating: "x", count: 41_000)
    let letter = LetterPipeline.prepare(try Letter.document(pages: [page]))
    #expect(letter.wasTruncated)
    #expect(letter.removedCount == 1)
    try expectWithinLimits(letter, pages: 1)
  }

  /// 30 000 characters to Swift, 55 000 code points to the proxy, and over 1.4 bytes for each.
  @Test func combiningCharactersCountAsTheProxyCountsThem() throws {
    let page = String(repeating: "x\u{0301}x\u{0301}x\u{0301}x\u{0301}x\u{0301} ", count: 5_000)
    #expect(page.count == 30_000)
    let letter = LetterPipeline.prepare(try Letter.document(pages: [page]))
    #expect(letter.wasTruncated)
    try expectWithinLimits(letter, pages: 1)
  }

  // 39 000 characters with many Norwegian letters, quotes and line breaks. The text is under
  // 49 152 bytes as UTF-8; the escapes in the JSON body take it over.
  private static let denseLine = "\"Få\" \"øl\" på øya nå, så får også Åse blåbær og eple"

  @Test func denseLetterIsCutToTheBodyLimitAndNoFurther() throws {
    let page = Array(repeating: Self.denseLine, count: 750).joined(separator: "\n")
    #expect(page.unicodeScalars.count == 38_999)
    #expect(page.utf8.count < 49_152)
    let document = try Letter.document(pages: [page])
    #expect(uncutBodySize(document) > 49_152)

    let letter = LetterPipeline.prepare(document)
    #expect(letter.wasTruncated)
    try expectWithinLimits(letter, pages: 1)
    // No character is dropped that would have fitted: the widest here takes two bytes.
    #expect(letter.request.body.count > 49_152 - 2)
  }

  @Test func denseLetterLosesOnlyItsLastPage() throws {
    let page = Array(repeating: Self.denseLine, count: 75).joined(separator: "\n")
    let document = try Letter.document(pages: Array(repeating: page, count: 10))
    #expect(document.joinedText.unicodeScalars.count < 40_000)
    #expect(uncutBodySize(document) > 49_152)

    let letter = LetterPipeline.prepare(document)
    #expect(letter.wasTruncated)
    try expectWithinLimits(letter, pages: 9)
  }

  /// An empty line never costs text: a letter that fits only without them keeps every page and
  /// has none, and one that just fits with them has them all.
  @Test(arguments: Limit.allCases)
  func limitsHoldWithEmptyLines(limit: Limit) throws {
    let full = try fourPages(limit, of: limit.maximum, countingEmptyLines: false)
    let block = LetterPipeline.prepare(try Letter.everyLineApart(full))
    #expect(!block.wasTruncated)
    try expectWithinLimits(block, pages: 4)
    #expect(!block.text.value.contains("\n\n"))
    #expect(limit.size(of: block) == limit.maximum)

    let roomy = try fourPages(limit, of: limit.maximum, countingEmptyLines: true)
    let spaced = LetterPipeline.prepare(try Letter.everyLineApart(roomy))
    #expect(!spaced.wasTruncated)
    try expectWithinLimits(spaced, pages: 4)
    #expect(spaced.text.value.ranges(of: "\n\n").count == Letter.emptyLines(roomy))
    #expect(limit.size(of: spaced) == limit.maximum)
  }

  /// What is sent is decided on the text without empty lines. Compared as booleans.
  @Test func emptyLinesChangeNothingElse() throws {
    var rng = SystemRandomNumberGenerator()
    var documents = try Letter.ids.map { try Letter($0).document }
    let recall = try Letter.recallStrings()
    #expect(recall.count == 30)
    documents += try recall.map {
      try Letter.document(pages: ["Vi viser til brevet.\n\($0)\nMed vennlig hilsen"])
    }
    for limit in Limit.allCases {
      for (size, counted) in [(0, true), (1, true), (0, false), (1, false), (700, false)] {
        documents.append(
          try fourPages(limit, of: limit.maximum + size, countingEmptyLines: counted))
      }
    }
    // One page that is cut to exactly the limit, which leaves no room for an empty line.
    let long = Array(repeating: String(repeating: "x", count: 49), count: 1_000)
    documents.append(try Letter.document(pages: [long.joined(separator: "\n")]))
    // Over both limits once the tokens are in, with numbers all the way, also where the cuts fall.
    let numbers = (0..<1_700).map { _ in "Få nr\n\(spacedNumber(using: &rng)) \"og\"" }
    documents.append(try Letter.document(pages: [numbers.joined(separator: "\n")]))

    var same = 0
    var withEmptyLines = 0
    for document in documents {
      let today = LetterPipeline.prepare(document)
      let apart = LetterPipeline.prepare(try Letter.everyLineApart(document))
      let count = apart.text.value.ranges(of: "\n\n").count
      // Every line end but the two of each page marker.
      let pages = PageMarker.pages(in: today.text.value).count + 1
      let all = today.text.value.count(where: { $0 == "\n" }) - 2 * (pages - 1)
      let allFit =
        Limit.characters.size(of: today) + all <= Limit.characters.maximum
        && Limit.bytes.size(of: today) + 2 * all <= Limit.bytes.maximum
      if count > 0 { withEmptyLines += 1 }
      if !today.text.value.contains("\n\n"),
        apart.text.value.replacing("\n\n", with: "\n") == today.text.value,
        apart.wasTruncated == today.wasTruncated, apart.removedCount == today.removedCount,
        try sentObject(apart)["page_count"] as? Int == sentObject(today)["page_count"] as? Int,
        try sentObject(apart)["text"] as? String == apart.text.value,
        count == (allFit ? all : 0)
      {
        same += 1
      }
    }
    #expect(same == documents.count)
    // The letters, the recall strings, the two that just fit, and those with room again after a
    // cut: four that lost a page and the one with the numbers.
    #expect(withEmptyLines == 20 + 30 + 2 + 4 + 1)
  }

  @Test(arguments: Letter.ids)
  func ordinaryLettersAreSentUncut(id: String) throws {
    let document = try Letter(id).document
    let letter = LetterPipeline.prepare(document)
    #expect(!letter.wasTruncated)
    try expectWithinLimits(letter, pages: document.pageCount)
  }

  /// Five numbers at the top push the second cut back into a row of numbers. Wherever it falls
  /// in that row, which repeats every 19 characters, no digit is left.
  @Test(arguments: 0..<19)
  func numbersNearTheCutLeaveNoDigits(offset: Int) throws {
    var rng = SystemRandomNumberGenerator()
    func row(_ count: Int) -> String {
      (0..<count).map { _ in "nr \(spacedNumber(using: &rng))" }.joined(separator: " og ")
    }
    let top = row(5) + "\n"
    let filler = String(repeating: "x", count: 40_000 - 160 - offset - top.count)
    let page = top + filler + " " + row(12) + " slutt"
    let letter = LetterPipeline.prepare(try Letter.document(pages: [page]))
    #expect(letter.wasTruncated)
    try expectWithinLimits(letter, pages: 1)
    let digitsLeft = letter.text.value.filter(\.isNumber).count
    #expect(digitsLeft == 0)
    let tokens = letter.text.value.ranges(of: RedactedText.token).count
    #expect(letter.removedCount == tokens)
    #expect(tokens > 5, "the cut fell before the row of numbers")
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

  /// A generated number as `DDMMYY NNNNN`, seven characters shorter than the token.
  private func spacedNumber(using rng: inout some RandomNumberGenerator) -> String {
    let number = GeneratedIDNumbers.fodselsnummer(using: &rng)
    return number.prefix(6) + " " + number.dropFirst(6)
  }

  /// The proxy's two size limits.
  enum Limit: CaseIterable {
    case characters, bytes

    var maximum: Int { self == .characters ? 40_000 : 49_152 }

    func size(of letter: PreparedLetter) -> Int {
      self == .characters ? letter.text.value.unicodeScalars.count : letter.request.body.count
    }
  }

  /// Four pages of ordinary lines that come to exactly `size`, with or without an empty line
  /// after every line. The other limit is further away.
  private func fourPages(
    _ limit: Limit, of size: Int, countingEmptyLines: Bool
  ) throws -> RecognizedDocument {
    let line = limit == .characters ? String(repeating: "x", count: 49) : Self.denseLine
    func document(lines: Int, filler: Int = 0) throws -> RecognizedDocument {
      let page = Array(repeating: line, count: lines).joined(separator: "\n")
      let last = page + String(repeating: "x", count: filler)
      return try Letter.document(pages: [page, page, page, last])
    }
    func room(_ document: RecognizedDocument) -> Int {
      let empty = countingEmptyLines ? Letter.emptyLines(document) : 0
      switch limit {
      case .characters: return size - document.joinedText.unicodeScalars.count - empty
      case .bytes: return size - uncutBodySize(document) - 2 * empty
      }
    }
    var lines = 100
    while room(try document(lines: lines + 1)) >= 0 { lines += 1 }
    return try document(lines: lines, filler: room(document(lines: lines)))
  }

  /// The size of the request the whole document would give, with nothing cut or redacted.
  private func uncutBodySize(_ document: RecognizedDocument) -> Int {
    let text = RedactionEngine(rules: []).redact(document).text
    let meta = DocumentMeta(pageCount: document.pageCount)
    return ExplainRequest.make(text: text, meta: meta, schemaVersion: "1.0").body.count
  }

  /// The proxy's checks on body size, text length and page count. Counts only, so a failure
  /// never prints the text.
  private func expectWithinLimits(_ letter: PreparedLetter, pages: Int) throws {
    let bodySize = letter.request.body.count
    #expect(bodySize <= 49_152)
    let sent = try sentObject(letter)
    let text = try #require(sent["text"] as? String)
    let length = text.unicodeScalars.count
    #expect((1...40_000).contains(length))
    let markers = PageMarker.pages(in: text)
    #expect(markers == Array(2..<(pages + 1)))
    #expect(sent["page_count"] as? Int == markers.count + 1)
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

  @Test func aQuoteAcrossAParagraphGapIsVerified() throws {
    let page = "Vedtak om dagpenger\nDu kan klage på vedtaket.\nFristen er 6 uker."
    let document = try Letter.everyLineApart(Letter.document(pages: [page]))
    let text = LetterPipeline.prepare(document).text
    #expect(text.value.contains("vedtaket.\n\nFristen"))
    #expect(QuoteCheck.verifies("Du kan klage på vedtaket. Fristen er 6 uker.", in: text))
    #expect(QuoteCheck.verifies("Du kan klage på vedtaket.\nFristen er 6 uker.", in: text))
    #expect(!QuoteCheck.verifies("Du kan klage på vedtaket.Fristen er 6 uker.", in: text))
    // Every quote of every letter, however its lines are set apart.
    for id in Letter.ids {
      let letter = try Letter(id)
      let answer = try letter.answer()
      let prepared = LetterPipeline.prepare(try Letter.everyLineApart(letter.document))
      #expect(prepared.text.value.contains("\n\n"))
      #expect(LetterPipeline.conclude(.valid(answer), for: prepared).explanation == answer)
    }
  }

  @Test func schemaInvalidIsVariantA() throws {
    let letter = LetterPipeline.prepare(try Letter("L06").document)
    let result = LetterPipeline.conclude(.schemaInvalid, for: letter)
    #expect(result.explanation == nil)
    #expect(result.variant == .lowConfidenceA)
  }

  /// Variant B's heading says "We understood who sent this" (R10), so it needs a sender whose
  /// quote is in the letter (pipeline 8, row 2).
  @Test func unknownSenderNeverRoutesToB() throws {
    let letter = try Letter("L06")
    let noDeadline: [String: Any] = [
      "deadline": NSNull(), "deadline_source_quote": NSNull(), "deadline_basis": NSNull(),
    ]
    let noSender: [String: Any] = ["sender": NSNull(), "sender_source_quote": NSNull()]
    let unverified: [String: Any] = ["sender_source_quote": "Eksempel kommune, Postboks 1"]
    let uncertain: [String: Any] = ["uncertain_fields": ["sender"]]
    func result(_ changes: [String: Any]...) throws -> LetterResult {
      let merged = changes.reduce(into: [:]) { $0.merge($1) { $1 } }
      return conclude(try letter.answer(changing: merged), for: letter)
    }
    #expect(try result(noDeadline).variant == .lowConfidenceB)
    #expect(try result(noDeadline, noSender).variant == .lowConfidenceA)

    let failed = try result(noDeadline, unverified)
    #expect(failed.explanation?.sender == "Skatteetaten")
    #expect(failed.explanation?.senderSourceQuote == nil)
    #expect(failed.variant == .lowConfidenceA)

    // Only marked uncertain: the quote is in the letter, so B stays.
    #expect(try result(noDeadline, uncertain).variant == .lowConfidenceB)
    // An unknown sender alone does not turn a full result into "not sure".
    #expect(try result(noSender).variant == .result)
    #expect(try result(unverified).variant == .result)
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
    let result = LetterResult(alreadyGuarded: explanation)
    #expect(result.explanation?.sender == Self.canary)
    #expect("\(result)" == "LetterResult(variant: result)")
    #expect("\(LetterResult(alreadyGuarded: nil))" == "LetterResult(variant: lowConfidenceA)")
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
