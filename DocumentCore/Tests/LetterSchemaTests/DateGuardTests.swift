import DocumentText
import Foundation
import Redaction
import Schema
import Testing

@testable import LetterSchema

/// An answer that says `text` in one place, about a letter without other claims.
private func answer(
  _ text: String, deadline: String? = nil, confidence: Confidence = .high,
  reasons: [ConfidenceReason] = []
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: nil, senderKey: .annet, senderSourceQuote: nil,
    letterType: .informasjon, letterTypeSourceQuote: nil, letterDate: nil,
    letterDateSourceQuote: nil, summarySo: "so", summaryNbEasy: "nb", summaryEn: text,
    deadline: deadline, deadlineSourceQuote: deadline.map { _ in "innen 3 uker fra brevets dato" },
    deadlineBasis: deadline.map { _ in .relativeAnchored }, whatToDo: [],
    contact: Contact(phone: nil, email: nil, sourceQuote: nil),
    officialLink: OfficialLink(domain: nil, url: nil), confidence: confidence,
    confidenceReasons: reasons, uncertainFields: [], needsHumanHelp: false,
    originalLanguageDetected: .nb)
}

private func isKept(_ text: String, letter: String, deadline: String? = nil) throws -> Bool {
  let answer = answer(text, deadline: deadline)
  let guarded = DateGuard.apply(to: answer, text: try redacted(letter))
  if guarded == answer { return true }
  #expect(guarded.confidence == .low)
  #expect(guarded.confidenceReasons == [.quoteNotFound])
  #expect(guarded.needsHumanHelp)
  return false
}

@Suite struct DateGuardTests {
  /// (letter, AI text, kept)
  static let cases: [(String, String, Bool)] = [
    ("Frist: 23.01.2027", "Reply by 23 January 2027.", true),
    ("Frist: 23.01.2027", "Reply by 23 January.", true),
    ("Frist: 23.01.2027", "Reply by 24 January 2027.", false),
    ("Frist: 23.01.2027", "Reply by 23 February.", false),
    ("Frist: 23.01.2027", "Reply by 23 January 2028.", false),
    ("Frist: 23.01.27", "Reply by 23 January 2027.", true),
    ("Frist: 23.01.27", "Reply by 23 January 2028.", false),
    // The year is not in the letter, so it is a guess.
    ("Frist: 23. januar", "Reply by 23 January.", true),
    ("Frist: 23. januar", "Reply by 23 January 2027.", false),
    // A month needs its month in the letter, with the year when the text gives one.
    ("Frist: 23.01.2027", "The money comes in January 2027.", true),
    ("Pengene kommer i januar 2027.", "The money comes in January 2027.", true),
    ("Pengene kommer i januar.", "The money comes in January 2027.", false),
    ("Pengene kommer i januar 2027.", "The money comes in January.", true),
    ("Pengene kommer i januar 2027.", "The money comes in February.", false),
    ("Pengene kommer i januar 2027.", "The money comes on 1 January 2027.", false),
    // Every day of a list or a range counts.
    ("Møter 1. og 15. januar 2027", "Meetings on 1 January 2027 and 15 January.", true),
    ("Møter 1. og 15. januar 2027", "Between 1 and 16 January.", false),
    ("Møter 1. og 15. januar 2027", "Between 2 and 15 January.", false),
    ("Fra 15. desember til 15. januar 2027", "From 15 December 2026.", true),
    ("Fra 15. desember til 15. januar 2027", "From 15 December to 15 January 2027.", true),
    ("Fra 15. desember til 15. januar 2027", "From 15 December 2027.", false),
    ("1. januar og, senere, frist 15. januar 2027", "1 and 15 January 2027.", true),
    // Digits that are a time or an amount never prove a date, but may be repeated.
    ("Møtet er kl. 09.10.", "The meeting is at 09.10.", true),
    ("Møtet er kl. 09:10.", "The meeting is at 09.10.", true),
    ("Møtet er kl. 09.10.", "Reply by 9 October.", false),
    ("Møtet er kl. 09.10.", "Reply by 09.10.", false),
    ("Du får 7,5 av dem.", "You get 7.5 of them.", true),
    ("Side 1/2", "Reply by 1 February.", false),
    ("Saksnummer SAK-2027-01-23", "Reply by 23 January 2027.", false),
    ("Saksnummer SAK-2027-01-23", "The case number is SAK-2027-01-23.", true),
    // The letter's text decides, also when the camera misread it.
    ("Frist: 28.01.2027", "Reply by 23 January 2027.", false),
    ("Frist: 23.O1.2027", "Reply by 23 January 2027.", false),
    // No date at all.
    ("Svar innen 6 uker.", "Reply today or within 6 weeks, before the end of the month.", true),
  ]

  @Test(arguments: cases.indices)
  func ruling(_ index: Int) throws {
    let (letter, text, expected) = Self.cases[index]
    #expect(try isKept(text, letter: letter) == expected, "\(letter) | \(text)")
  }

  /// A deadline worked out from the letter's date is not printed, but it was checked.
  @Test func theKeptDeadlineIsProof() throws {
    let letter = "Dato: 02.12.2026. Svar innen 3 uker fra brevets dato."
    #expect(try isKept("Reply by 23 December 2026.", letter: letter, deadline: "2026-12-23"))
    #expect(try isKept("Reply by 23 December.", letter: letter, deadline: "2026-12-23"))
    #expect(try !isKept("Reply by 24 December 2026.", letter: letter, deadline: "2026-12-23"))
    #expect(try !isKept("Reply by 23 December 2026.", letter: letter))
  }

  @Test func reasonsAreKept() throws {
    let before = answer("Reply by 1 May 2027.", confidence: .medium, reasons: [.ocrNoisy])
    let after = DateGuard.apply(to: before, text: try redacted("Ingen dato."))
    #expect(after.confidence == .low)
    #expect(after.confidenceReasons == [.ocrNoisy, .quoteNotFound])
    #expect(after.ownTexts == before.ownTexts)
  }

  /// 40 000 characters on both sides, all dates.
  @Test func linearOnALongLetter() throws {
    let letter = try redacted(String(repeating: "1.1.2027 og 2. mai, ", count: 2_000))
    let answer = answer(String(repeating: "2 May and 1 January 2027, ", count: 1_500))
    let time = processorSeconds { _ = DateGuard.apply(to: answer, text: letter) }
    #expect(time < 3)
  }
}

/// Ruling P123, 2.
@Suite struct WordlessTextTests {
  private static let fields = ["summary_so", "summary_nb_easy", "summary_en"]
  private static let itemFields = ["text_so", "text_nb_easy", "text_en"]

  @Test(arguments: ["", " ", "\n\t\u{00A0}", "\u{200B}", "...", "—", "123", "🙂", "- 1. -"])
  func aTextWithoutAWordIsInvalid(text: String) throws {
    for field in Self.fields {
      #expect(throws: SchemaFailure.invalid) { try decode { $0[field] = text } }
    }
    for field in Self.itemFields {
      #expect(throws: SchemaFailure.invalid) {
        try decode {
          var items = $0["what_to_do"] as? [[String: Any]] ?? []
          items[items.count - 1][field] = text
          $0["what_to_do"] = items
        }
      }
    }
  }

  @Test func aShortTextIsValid() throws {
    for text in ["Haa.", "Å", "العربية", "ትግርኛ"] {
      #expect(try decode { $0["summary_so"] = text }.summarySo == text)
    }
    #expect(try decode { $0["what_to_do"] = [Any]() }.whatToDo.isEmpty)
  }

  private func decode(_ change: (inout [String: Any]) -> Void) throws -> LetterExplanation {
    let json = try JSONSerialization.jsonObject(with: Fixtures.letterJSON("L01"))
    var object = try #require(json as? [String: Any])
    change(&object)
    return try SchemaDecoding.decode(
      LetterExplanation.self, from: JSONSerialization.data(withJSONObject: object))
  }
}
