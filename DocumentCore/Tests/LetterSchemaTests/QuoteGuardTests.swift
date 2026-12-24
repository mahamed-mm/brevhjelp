import DocumentText
import Foundation
import Redaction
import Testing

@testable import LetterSchema

private let letter =
  "NAV Arbeid og ytelser Dato: 10.12.2026 Vedtak om dagpenger "
  + "Du må betale innen 20.12.2026 ellers følger det kostnader. "
  + "Klagefristen er 6 uker fra dato. Vennligst ring oss på 55 55 33 33 eller skriv til "
  + "post@eksempel.no for spørsmål. Du må sende meldekort hver 14. dag."

private func base(
  sender: String? = "NAV Arbeid og ytelser",
  senderKey: SenderKey = .nav,
  senderQuote: String? = "NAV Arbeid og ytelser",
  typeQuote: String? = "Vedtak om dagpenger",
  letterDate: String? = "2026-12-10",
  letterDateQuote: String? = "Dato: 10.12.2026",
  deadline: String? = "2026-12-20",
  deadlineQuote: String? = "Du må betale innen 20.12.2026 ellers",
  basis: DeadlineBasis? = .absolute,
  whatToDo: [String] = ["Du må sende meldekort hver 14. dag."],
  contact: Contact = Contact(
    phone: "+47 55 55 33 33", email: nil, sourceQuote: "ring oss på 55 55 33 33 eller"),
  link: OfficialLink = OfficialLink(domain: .navNo, url: nil),
  confidence: Confidence = .high,
  reasons: [ConfidenceReason] = []
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: sender, senderKey: senderKey, senderSourceQuote: senderQuote,
    letterType: .vedtak, letterTypeSourceQuote: typeQuote, letterDate: letterDate,
    letterDateSourceQuote: letterDateQuote, summarySo: "so", summaryNbEasy: "nb",
    summaryEn: "en", deadline: deadline, deadlineSourceQuote: deadlineQuote,
    deadlineBasis: basis,
    whatToDo: whatToDo.map {
      WhatToDo(textSo: "so", textNbEasy: "nb", textEn: "en", sourceQuote: $0, uncertain: false)
    },
    contact: contact, officialLink: link,
    confidence: confidence, confidenceReasons: reasons, uncertainFields: [],
    needsHumanHelp: false, originalLanguageDetected: .nb)
}

private struct SenderPhoneVector: Decodable {
  enum Field: String, Decodable { case sender, phone, link }

  let id: String
  let field: Field
  let value: String
  let senderKey: SenderKey?
  let domain: DomainKey?
  let text: String
  let quote: String?
  let expected: String

  enum CodingKeys: String, CodingKey {
    case id, field, value, domain, text, quote, expected
    case senderKey = "sender_key"
  }
}

private func guarded(_ e: LetterExplanation) throws -> LetterExplanation {
  QuoteGuard.apply(to: e, text: try redacted(letter))
}

@Suite struct QuoteGuardTests {
  @Test func validExplanationUnchanged() throws {
    let e = base()
    #expect(try guarded(e) == e)
  }

  @Test func absoluteDeadlineDateMismatchNulled() throws {
    let r = try guarded(base(deadline: "2026-12-21"))
    #expect(r.deadline == nil)
    #expect(r.deadlineBasis == nil)
    #expect(r.deadlineSourceQuote == nil)
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  @Test func absoluteQuoteNotInTextNulled() throws {
    let r = try guarded(base(deadlineQuote: "Betal innen 20.12.2026 for å unngå gebyr"))
    #expect(r.deadline == nil)
    #expect(r.confidence == .medium)
  }

  @Test func anchoredDeadlineAccepted() throws {
    let e = base(
      deadline: "2027-01-21", deadlineQuote: "Klagefristen er 6 uker fra dato.",
      basis: .relativeAnchored)
    #expect(try guarded(e) == e)
  }

  @Test func anchoredDeadlineRecomputed() throws {
    let r = try guarded(
      base(
        deadline: "2027-01-22", deadlineQuote: "Klagefristen er 6 uker fra dato.",
        basis: .relativeAnchored))
    #expect(r.deadline == nil)
    #expect(r.deadlineBasis == nil)
    #expect(r.deadlineSourceQuote == nil)
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  /// The arithmetic is right, but the letter never says the period starts at its date.
  @Test(arguments: [
    "Klagefristen er 6 uker.", "Klagefristen er 6 uker fra du mottok vedtaket.",
    "Vedtaket ble fattet 3. november 2026. Klagefristen er 6 uker fra dato.",
  ])
  func anchoredWithoutLetterDateStartNulled(sentence: String) throws {
    let e = base(deadline: "2027-01-21", deadlineQuote: sentence, basis: .relativeAnchored)
    let text = letter.replacingOccurrences(of: "Klagefristen er 6 uker fra dato.", with: sentence)
    let r = QuoteGuard.apply(to: e, text: try redacted(text))
    #expect(r.deadline == nil)
    #expect(r.deadlineSourceQuote == nil)
    #expect(r.deadlineBasis == nil)
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  @Test func anchoredWithoutPeriodNulled() throws {
    let r = try guarded(
      base(
        deadline: "2027-01-21", deadlineQuote: "Du må betale innen 20.12.2026 ellers",
        basis: .relativeAnchored))
    #expect(r.deadline == nil)
  }

  @Test func unanchoredWithDeadlineNulled() throws {
    let r = try guarded(
      base(
        deadline: "2027-01-21", deadlineQuote: "Klagefristen er 6 uker fra dato.",
        basis: .relativeUnanchored))
    #expect(r.deadline == nil)
    #expect(r.deadlineBasis == nil)
    #expect(r.deadlineSourceQuote == nil)
    #expect(r.confidenceReasons == [.quoteNotFound])
  }

  @Test func unanchoredWithoutDeadlineKept() throws {
    let e = base(
      deadline: nil, deadlineQuote: "Klagefristen er 6 uker fra dato.",
      basis: .relativeUnanchored)
    #expect(try guarded(e) == e)
  }

  @Test func contactDigitsMustAppear() throws {
    let ok = try guarded(base())
    #expect(ok.contact.phone == "+47 55 55 33 33")
    let e = base(
      contact: Contact(
        phone: "+47 55 55 33 34", email: "post@eksempel.no",
        sourceQuote: "ring oss på 55 55 33 33 eller"))
    let r = try guarded(e)
    #expect(r.contact == Contact(phone: nil, email: nil, sourceQuote: nil))
    #expect(r.confidenceReasons.contains(.noContact))
    #expect(r.confidenceReasons.contains(.quoteNotFound))
    #expect(r.confidence == .medium)
  }

  /// Pipeline 7.2 names `+47` only, and the proxy keeps `0047` (Phase 9 ruling R8).
  @Test func only47IsStripped() throws {
    let text = try redacted("Har du spørsmål, kan du ringe oss på 12 34 56 78.")
    func phone(after given: String) -> String? {
      let contact = Contact(
        phone: given, email: nil, sourceQuote: "kan du ringe oss på 12 34 56 78")
      return QuoteGuard.apply(to: base(contact: contact), text: text).contact.phone
    }
    #expect(phone(after: "+47 12 34 56 78") == "+47 12 34 56 78")
    #expect(phone(after: "0047 12 34 56 78") == nil)
  }

  /// The name, the number and the link the letter proves, shared with the proxy.
  @Test func senderPhoneVectors() throws {
    let vectors = try loadVectors("sender-phone-vectors", as: SenderPhoneVector.self)
    #expect(vectors.count == 291)
    for v in vectors {
      if v.field == .link {
        let domain = try #require(v.domain)
        let link = OfficialLink(
          domain: domain, url: Allowlist.canonicalURL(for: domain).absoluteString)
        let e = base(
          sender: v.value, senderKey: try #require(v.senderKey), senderQuote: v.quote, link: link)
        let r = AllowlistGuard.apply(to: QuoteGuard.apply(to: e, text: try redacted(v.text)))
        let isKept = v.expected == "pass"
        #expect(
          r.officialLink == (isKept ? link : OfficialLink(domain: nil, url: nil)),
          "sender-phone vector \(v.id)")
        #expect(r.confidenceReasons.contains(.linkDropped) == !isKept, "vector \(v.id)")
        continue
      }
      let isSender = v.field == .sender
      let contact = Contact(
        phone: isSender ? nil : v.value, email: nil, sourceQuote: isSender ? nil : v.quote)
      let e = base(
        sender: isSender ? v.value : nil, senderQuote: isSender ? v.quote : nil, typeQuote: nil,
        letterDate: nil, letterDateQuote: nil, deadline: nil, deadlineQuote: nil, basis: nil,
        whatToDo: [], contact: contact)
      let r = QuoteGuard.apply(to: e, text: try redacted(v.text))
      #expect((r == e) == (v.expected == "pass"), "sender-phone vector \(v.id)")
    }
  }

  @Test func contactEmailCaseInsensitive() throws {
    let e = base(
      contact: Contact(
        phone: nil, email: "Post@Eksempel.no", sourceQuote: "skriv til post@eksempel.no for"))
    #expect(try guarded(e) == e)
  }

  @Test func failingWhatToDoItemRemoved() throws {
    let r = try guarded(
      base(whatToDo: ["Du må sende meldekort hver 14. dag.", "Ring oss i morgen tidlig"]))
    #expect(r.whatToDo.count == 1)
    #expect(r.confidenceReasons == [.quoteNotFound])
    let none = try guarded(base(whatToDo: ["Ring oss i morgen tidlig"]))
    #expect(none.whatToDo.isEmpty)
  }

  @Test func senderQuoteFailure() throws {
    let r = try guarded(base(senderQuote: "Helse og omsorgsetaten"))
    #expect(r.senderSourceQuote == nil)
    #expect(r.uncertainFields == [.sender])
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  /// Exactly what a quote that is not in the letter does.
  @Test func senderNameNotInQuote() throws {
    let r = try guarded(base(sender: "NAV", senderQuote: "Arbeid og ytelser"))
    #expect(r.sender == "NAV")
    #expect(r.senderSourceQuote == nil)
    #expect(r.uncertainFields == [.sender])
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  /// A quote without a name claims no name; a name without a quote stays unproven.
  @Test func noSenderOrNoQuoteUntouched() throws {
    for e in [base(sender: nil), base(senderQuote: nil)] {
      #expect(try guarded(e) == e)
    }
  }

  @Test func letterTypeQuoteFailure() throws {
    let r = try guarded(base(typeQuote: "Vedtak om uføretrygd"))
    #expect(r.letterTypeSourceQuote == nil)
    #expect(r.uncertainFields == [.letterType])
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  @Test func letterDateFailureTakesAnchoredDeadline() throws {
    let e = base(
      letterDateQuote: "Dato: 11.12.2026",
      deadline: "2027-01-21", deadlineQuote: "Klagefristen er 6 uker fra dato.",
      basis: .relativeAnchored)
    let r = try guarded(e)
    #expect(r.letterDate == nil)
    #expect(r.letterDateSourceQuote == nil)
    #expect(r.uncertainFields == [.letterDate])
    #expect(r.deadline == nil)
    #expect(r.deadlineBasis == nil)
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.confidence == .medium)
  }

  @Test func letterDateMismatchNullsDate() throws {
    let r = try guarded(base(letterDate: "2026-12-11"))
    #expect(r.letterDate == nil)
    #expect(r.uncertainFields == [.letterDate])
    #expect(r.deadline == "2026-12-20")
  }

  @Test func capOnlyLowersHigh() throws {
    for level in [Confidence.medium, .low] {
      let r = try guarded(base(deadline: "2026-12-21", confidence: level))
      #expect(r.confidence == level)
    }
  }

  @Test func quoteNotFoundAddedOnceAndFieldsNotDuplicated() throws {
    let e = LetterExplanation(
      schemaVersion: "1.0", sender: nil, senderKey: .nav, senderSourceQuote: "finnes ikke her",
      letterType: .vedtak, letterTypeSourceQuote: "finnes heller ikke", letterDate: nil,
      letterDateSourceQuote: nil, summarySo: "", summaryNbEasy: "", summaryEn: "",
      deadline: nil, deadlineSourceQuote: nil, deadlineBasis: nil, whatToDo: [],
      contact: Contact(phone: nil, email: nil, sourceQuote: nil),
      officialLink: OfficialLink(domain: nil, url: nil), confidence: .high,
      confidenceReasons: [.quoteNotFound], uncertainFields: [.sender],
      needsHumanHelp: false, originalLanguageDetected: .nb)
    let r = try guarded(e)
    #expect(r.confidenceReasons == [.quoteNotFound])
    #expect(r.uncertainFields == [.sender, .letterType])
  }

  /// Schema 4.1 allows 8 reasons. The reasons a check has set stay; the last of the others
  /// makes room (Phase 9 ruling R7).
  @Test func reasonsStayAtEight() throws {
    let r = try guarded(
      base(
        deadline: "2026-12-21",
        reasons: [
          .ocrNoisy, .noSender, .noLetterDate, .conflictingDates, .digitsBlanked,
          .advicePatternDetected, .schemaInvalid, .linkDropped,
        ]))
    #expect(
      r.confidenceReasons == [
        .ocrNoisy, .noSender, .noLetterDate, .digitsBlanked, .advicePatternDetected,
        .schemaInvalid, .linkDropped, .quoteNotFound,
      ])
  }

  /// A failed contact sets two reasons, and both must survive a full list.
  @Test func failedContactKeepsBothReasonsAtEight() throws {
    let r = try guarded(
      base(
        contact: Contact(phone: "99 99 99 99", email: nil, sourceQuote: "ring oss på 55 55 33 33"),
        reasons: [
          .ocrNoisy, .textTooShort, .noSender, .senderUnclear, .letterTypeUnclear,
          .noLetterDate, .noDeadlineFound, .conflictingDates,
        ]))
    #expect(
      r.confidenceReasons == [
        .ocrNoisy, .textTooShort, .noSender, .senderUnclear, .letterTypeUnclear,
        .noLetterDate, .noContact, .quoteNotFound,
      ])
  }

  @Test func allFixturesStable() throws {
    for id in Fixtures.ids {
      let (letterText, json) = try Fixtures.letterAndJSON(id)
      let explanation = try JSONDecoder().decode(LetterExplanation.self, from: json)
      let lines = letterText.split(separator: "\n", omittingEmptySubsequences: true).map {
        TextLine(string: String($0), boundingBox: .zero, confidence: 1)
      }
      let document = try RecognizedDocument(
        pages: [RecognizedPage(number: 1, lines: lines)])
      let text = RedactionEngine(rules: [NorwegianIDRule()]).redact(document).text
      let result = QuoteGuard.apply(to: explanation, text: text)
      #expect(result == explanation, "fixture \(id)")
    }
  }
}
