import Redaction
import Schema
import Testing

@testable import LetterSchema

private struct LengthVector: Decodable {
  enum Language: String, Decodable {
    case so, nb, en
  }
  /// A case that is expected as it is and is not solved.
  enum Known: String, Decodable {
    case wrongLengthPasses = "wrong_length_passes"
    case rightLengthLost = "right_length_lost"
  }

  let id: String
  let letter: String
  let language: Language
  let text: String
  let expected: String
  let known: Known?
}

/// An answer with `text` as its summary in one language, or as the text of its only item.
private func answer(
  _ text: String, in language: LengthVector.Language, asItem: Bool = false,
  confidence: Confidence = .high, reasons: [ConfidenceReason] = []
) -> LetterExplanation {
  func own(_ other: LengthVector.Language) -> String { other == language ? text : "Aa" }
  let item = WhatToDo(
    textSo: own(.so), textNbEasy: own(.nb), textEn: own(.en), sourceQuote: "Aa", uncertain: false)
  return LetterExplanation(
    schemaVersion: "1.0", sender: nil, senderKey: .annet, senderSourceQuote: nil,
    letterType: .informasjon, letterTypeSourceQuote: nil, letterDate: nil,
    letterDateSourceQuote: nil, summarySo: asItem ? "Aa" : own(.so),
    summaryNbEasy: asItem ? "Aa" : own(.nb), summaryEn: asItem ? "Aa" : own(.en),
    deadline: nil, deadlineSourceQuote: nil, deadlineBasis: nil, whatToDo: asItem ? [item] : [],
    contact: Contact(phone: nil, email: nil, sourceQuote: nil),
    officialLink: OfficialLink(domain: nil, url: nil), confidence: confidence,
    confidenceReasons: reasons, uncertainFields: [], needsHumanHelp: false,
    originalLanguageDetected: .nb)
}

/// Ruling P200. `proxy/tests/test_explanation_length.py` reads the same file.
@Suite struct LengthGuardTests {
  @Test func vectors() throws {
    let vectors = try loadVectors("explanation-length-vectors", as: LengthVector.self)
    #expect(vectors.count == 308)
    #expect(vectors.filter { $0.known == .wrongLengthPasses }.count == 27)
    #expect(vectors.filter { $0.known == .rightLengthLost }.count == 14)
    for v in vectors {
      for asItem in [false, true] {
        let before = answer(v.text, in: v.language, asItem: asItem)
        let after = LengthGuard.apply(to: before, text: try redacted(v.letter))
        if v.expected == "pass" {
          #expect(after == before, "length vector \(v.id)")
        } else {
          #expect(after.confidence == .low, "length vector \(v.id)")
          #expect(after.confidenceReasons == [.quoteNotFound], "length vector \(v.id)")
          #expect(after.needsHumanHelp, "length vector \(v.id)")
        }
      }
    }
  }

  @Test func reasonsAndTextsAreKept() throws {
    let before = answer(
      "Reply within 3 weeks.", in: .en, confidence: .medium, reasons: [.ocrNoisy])
    let after = LengthGuard.apply(to: before, text: try redacted("Svar innen 6 uker."))
    #expect(after.confidence == .low)
    #expect(after.confidenceReasons == [.ocrNoisy, .quoteNotFound])
    #expect(after.ownTexts == before.ownTexts)
  }

  /// 40 000 characters on both sides.
  @Test(arguments: [
    ("3 uker og 14 dager, ", "3 weeks and 14 days, "), ("en to tre fire ", "a one two three "),
    ("3 til 4 til 5 til ", "3 to 4 to 5 to "), ("ukers", "twenty-"), ("3 uker om ", "3 weeks a "),
  ])
  func linearOnALongLetter(letter: String, text: String) throws {
    func long(_ piece: String) -> String {
      String(repeating: piece, count: 40_000 / piece.count)
    }
    let answer = answer(long(text) + " 3 weeks", in: .en)
    let text = try redacted(long(letter) + " 3 uker")
    let time = processorSeconds { _ = LengthGuard.apply(to: answer, text: text) }
    #expect(time < 3)
  }
}
