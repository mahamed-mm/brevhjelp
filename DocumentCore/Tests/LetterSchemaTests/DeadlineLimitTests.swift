import Foundation
import Redaction
import Schema
import Testing

@testable import LetterSchema

private struct LimitVector: Decodable {
  enum Check: String, Decodable {
    case timeLimit = "time_limit"
    case letterDate = "letter_date"
  }
  /// A case that is expected as it is and is not solved.
  enum Known: String, Decodable {
    case wrongDatePasses = "wrong_date_passes"
    case rightDateLost = "right_date_lost"
  }

  let id: String
  let check: Check
  let letterType: LetterType?
  let text: String
  let quote: String?
  let deadline: String?
  let letterDate: String?
  let expected: String
  let known: Known?

  enum CodingKeys: String, CodingKey {
    case id, check, text, quote, deadline, expected, known
    case letterType = "letter_type"
    case letterDate = "letter_date"
  }

  var answer: LetterExplanation {
    let isLimit = check == .timeLimit
    return explanation(
      type: letterType ?? .vedtak, letterDate: letterDate,
      letterDateQuote: isLimit ? nil : quote, deadline: deadline,
      deadlineQuote: isLimit ? quote : nil)
  }
}

private func explanation(
  type: LetterType = .vedtak, letterDate: String? = nil, letterDateQuote: String? = nil,
  deadline: String? = nil, deadlineQuote: String? = nil, english: String = "en"
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: nil, senderKey: .annet, senderSourceQuote: nil,
    letterType: type, letterTypeSourceQuote: nil, letterDate: letterDate,
    letterDateSourceQuote: letterDateQuote, summarySo: "so", summaryNbEasy: "nb",
    summaryEn: english, deadline: deadline, deadlineSourceQuote: deadlineQuote,
    deadlineBasis: deadline.map { _ in .absolute }, whatToDo: [],
    contact: Contact(phone: nil, email: nil, sourceQuote: nil),
    officialLink: OfficialLink(domain: nil, url: nil), confidence: .high,
    confidenceReasons: [], uncertainFields: [], needsHumanHelp: false,
    originalLanguageDetected: .nb)
}

/// Rulings P199 and P203: an absolute deadline is a time limit of the letter, and a letter date
/// has its quote. `proxy/tests/test_deadline_limit.py` runs the same file.
@Suite struct DeadlineLimitTests {
  private static func vectors(_ check: LimitVector.Check) throws -> [LimitVector] {
    try loadVectors("deadline-limit-vectors", as: LimitVector.self).filter { $0.check == check }
  }

  @Test func timeLimitVectors() throws {
    let vectors = try Self.vectors(.timeLimit)
    #expect(vectors.count == 257)
    #expect(vectors.filter { $0.known == .wrongDatePasses }.count == 20)
    #expect(vectors.filter { $0.known == .rightDateLost }.count == 13)
    for v in vectors {
      let r = QuoteGuard.apply(to: v.answer, text: try redacted(v.text))
      if v.expected == "pass" {
        #expect(r == v.answer, "limit vector \(v.id)")
      } else {
        #expect(r.deadline == nil, "limit vector \(v.id)")
        #expect(r.deadlineSourceQuote == nil, "limit vector \(v.id)")
        #expect(r.deadlineBasis == nil, "limit vector \(v.id)")
        #expect(r.confidence == .medium, "limit vector \(v.id)")
        #expect(r.confidenceReasons == [.quoteNotFound], "limit vector \(v.id)")
      }
    }
  }

  @Test func letterDateVectors() throws {
    let vectors = try Self.vectors(.letterDate)
    #expect(vectors.count == 7)
    for v in vectors {
      let r = QuoteGuard.apply(to: v.answer, text: try redacted(v.text))
      if v.expected == "pass" {
        #expect(r == v.answer, "date vector \(v.id)")
      } else {
        #expect(r.letterDate == nil, "date vector \(v.id)")
        #expect(r.letterDateSourceQuote == nil, "date vector \(v.id)")
        #expect(r.uncertainFields == [.letterDate], "date vector \(v.id)")
        #expect(r.confidence == .high, "date vector \(v.id)")
        #expect(r.confidenceReasons.isEmpty, "date vector \(v.id)")
      }
    }
  }

  /// `DateGuard` takes the deadline that `QuoteGuard` left as proof, so a refused one is none.
  @Test(arguments: ["Svar innen 23. januar 2027.", "Du må svare innen 3 uker fra brevets dato."])
  func aRefusedDeadlineIsNoProof(limit: String) throws {
    let received = "Vi mottok søknaden din 03.11.2026."
    let text = try redacted("\(received) \(limit)")
    func guarded(_ english: String) -> LetterExplanation {
      let answer = explanation(deadline: "2026-11-03", deadlineQuote: received, english: english)
      return DateGuard.apply(to: QuoteGuard.apply(to: answer, text: text), text: text)
    }
    let wrong = guarded("You must answer by 3 November 2026.")
    #expect(wrong.deadline == nil)
    #expect(wrong.confidence == .low)
    #expect(wrong.confidenceReasons == [.quoteNotFound])
    // The date itself is in the letter and may be named as what it is.
    let right = guarded("The office got your application on 3 November 2026.")
    #expect(right.deadline == nil)
    #expect(right.confidence == .medium)
  }

  /// Rulings P204 and P209: the texts of the AI and the deadline are read against the same table.
  @Test func aTableOfLabelsThroughBothGuards() throws {
    func guarded(_ letter: String, _ deadline: String, _ english: String) throws
      -> LetterExplanation
    {
      let text = try redacted(letter)
      let quote = try #require(letter.split(separator: "\n").last.map(String.init))
      let answer = explanation(deadline: deadline, deadlineQuote: quote, english: english)
      return DateGuard.apply(to: QuoteGuard.apply(to: answer, text: text), text: text)
    }
    let two = "Fakturadato Forfallsdato\n01.12.2026 15.12.2026"
    for (deadline, english) in [
      ("2026-12-01", "Pay by 1 December 2026."), ("2026-12-15", "Pay by 15 December 2026."),
    ] {
      let refused = try guarded(two, deadline, english)
      #expect(refused.deadline == nil, "\(deadline)")
      #expect(refused.confidence == .low, "\(deadline)")
    }
    let one = "Forfallsdato Beløp KID\n15.12.2026 1 200,00 1234567"
    let kept = try guarded(one, "2026-12-15", "Pay by 15 December 2026.")
    #expect(kept.deadline == "2026-12-15")
    #expect(kept.confidence == .high)
  }

  /// Many labels, dates and periods without the end of a sentence.
  @Test(arguments: [
    "Fakturadato Forfallsdato 01.12.2026 15.12.2026 ", "Frist for klage Kunde ", "er 3 uker ",
    "Du har fram til 1. desember 2026 ", "Beløpet må være på konto ",
  ])
  func linearOnManyLabels(piece: String) throws {
    func seconds(_ length: Int) throws -> Double {
      let quote = "Vi mottok søknaden din 03.11.2026."
      let text = try redacted(quote + " " + String(repeating: piece, count: length / piece.count))
      let answer = explanation(deadline: "2026-11-03", deadlineQuote: quote)
      return processorSeconds { _ = QuoteGuard.apply(to: answer, text: text) }
    }
    #expect(try seconds(40_000) < 3)
  }

  /// 40 000 characters without a time limit: the letter is read for both kinds.
  @Test func linearOnALongLetter() throws {
    let quote = "Vi mottok søknaden din 03.11.2026."
    let text = try redacted(
      quote + String(repeating: " Det tok 3 uker, og innen er et ord.", count: 1_100))
    let answer = explanation(deadline: "2026-11-03", deadlineQuote: quote)
    var guarded: LetterExplanation?
    let time = processorSeconds { guarded = QuoteGuard.apply(to: answer, text: text) }
    #expect(guarded == answer)
    #expect(time < 3)
  }
}
