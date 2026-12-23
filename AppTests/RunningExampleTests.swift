import DocumentText
import Foundation
import LetterSchema
import Redaction
import Testing

struct RunningExampleTests {
  /// Text as the app holds it after redaction. The removal marks are already in it.
  private func redacted(_ letter: String) throws -> RedactedText {
    let page = RecognizedPage(
      number: 1, lines: [TextLine(string: letter, boundingBox: .zero, confidence: 1)])
    return RedactionEngine(rules: [NorwegianIDRule()])
      .redact(try RecognizedDocument(pages: [page])).text
  }

  private static let letters = [
    RunningExample.letter, RunningExample.letterWithoutID, RunningExample.letterWithTwoIDs,
    RunningExample.informationLetter,
  ]

  @Test func everyTextStandsInStringsMd() throws {
    let file = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../design/mockups/strings.md")
    let strings = try String(contentsOf: file, encoding: .utf8)
    func shown(_ letter: String) -> String {
      letter.replacing(RedactedText.token, with: "[Redaction Chip]")
    }
    #expect(strings.contains(shown(RunningExample.letter)))
    #expect(strings.contains(shown(RunningExample.informationLetter)))
    #expect(
      strings.replacing("\n  ", with: " ").contains(
        """
        `Vedtaket gjelder deg, fødselsnummer [Redaction Chip], og barnet ditt, \
        fødselsnummer [Redaction Chip].`
        """))
    #expect(
      shown(RunningExample.letterWithTwoIDs).contains(
        """
        Saksnummer: SAK-2026-TEST-01

        Vedtak om dagpenger

        Vedtaket gjelder deg, fødselsnummer [Redaction Chip], og barnet ditt, \
        fødselsnummer [Redaction Chip].

        Vi har innvilget
        """))
    for explanation in [RunningExample.explanation, RunningExample.informationExplanation] {
      let summaries = [explanation.summarySo, explanation.summaryNbEasy, explanation.summaryEn]
      let items = explanation.whatToDo.flatMap { [$0.textSo, $0.textNbEasy, $0.textEn] }
      for text in summaries.flatMap({ $0.components(separatedBy: "\n\n") }) + items {
        #expect(strings.contains("| \(text) |"), "\(text)")
      }
    }
  }

  @Test(arguments: letters)
  func lettersHoldNoNumberToRemove(_ letter: String) throws {
    #expect(try redacted(letter).value == letter)
    #expect(letter.firstMatch(of: /[0-9]{6} ?[0-9]{5}/) == nil)
  }

  @Test func removalMarks() {
    #expect(Self.letters.map { $0.ranges(of: RedactedText.token).count } == [1, 0, 2, 1])
  }

  /// What the pictures show is what the app would show: no guard changes it.
  @Test func explanationsPassTheGuards() throws {
    for (explanation, letter) in [
      (RunningExample.explanation, RunningExample.letter),
      (RunningExample.explanation, RunningExample.letterWithoutID),
      (RunningExample.explanation, RunningExample.letterWithTwoIDs),
      (RunningExample.mediumExplanation, RunningExample.letter),
      (RunningExample.informationExplanation, RunningExample.informationLetter),
    ] {
      #expect(try QuoteGuard.apply(to: explanation, text: redacted(letter)) == explanation)
      #expect(try DateGuard.apply(to: explanation, text: redacted(letter)) == explanation)
      #expect(AllowlistGuard.apply(to: explanation) == explanation)
      #expect(explanation.isSemanticallyValid())
      #expect(ResultRouting.route(.explained(explanation)) == .result)
    }
  }

  @Test func withChangesOnlyWhatItIsTold() {
    #expect(RunningExample.with { _ in } == RunningExample.explanation)
    let changed = RunningExample.with { $0.sender = nil }
    #expect(changed.sender == nil)
    #expect(changed.whatToDo == RunningExample.explanation.whatToDo)
    #expect(RunningExample.explanation.sender == "NAV")
  }

  @Test func mediumExplanation() {
    let medium = RunningExample.mediumExplanation
    #expect(medium.confidence == .medium)
    #expect(medium.uncertainFields == [.sender, .letterType, .contact])
    #expect(medium.whatToDo.map(\.uncertain) == [false, true, false])
    #expect(medium.whatToDo.map(\.textSo) == RunningExample.explanation.whatToDo.map(\.textSo))
    #expect(medium.deadline == RunningExample.explanation.deadline)
  }
}
