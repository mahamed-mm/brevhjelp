import LetterSchema
import SwiftUI
import Testing

@testable import Brevhjelp

/// The result screen (screens.md 2.9) in its states, and the sheet about the AI.
@MainActor
struct ResultSnapshots {
  private func result(
    _ explanation: LetterExplanation = RunningExample.explanation,
    letter: String = RunningExample.letter, in language: AppLanguage,
    question: ResultPage.Question = .asked, savedOn: Date? = nil,
    lastButton: ResultPage.LastButton = .keep {}
  ) -> some View {
    NavigationStack {
      ResultPage(
        explanation: explanation, letterText: letter, savedOn: savedOn,
        language: .constant(language), question: question, lastButton: lastButton,
        isNothingSaved: savedOn == nil, isAISheetDue: false, onAISheetClosed: {},
        onLetterText: {}, onAnswer: { _ in }, onDone: {})
    }
  }

  /// The example with only some paragraphs of its summary, where the others say what the changed
  /// letter does not.
  private func example(
    paragraphs: Range<Int>, _ change: (inout RunningExample.Draft) -> Void
  ) -> LetterExplanation {
    RunningExample.with { draft in
      change(&draft)
      for summary in [\RunningExample.Draft.summarySo, \.summaryNbEasy, \.summaryEn] {
        let all = draft[keyPath: summary].components(separatedBy: "\n\n")
        draft[keyPath: summary] = all[paragraphs].joined(separator: "\n\n")
      }
    }
  }

  @Test func found() throws {
    try snapshot("result.found", .matrix) { l10n in result(in: l10n.language) }
  }

  /// The day itself is in the letter, so its date line is no part of the proof.
  @Test func absolute() throws {
    try snapshot("result.absolute", .somali) { l10n in
      result(
        example(paragraphs: 0..<2) {
          $0.deadlineBasis = .absolute
          $0.deadlineSourceQuote = "Klagefristen er 23.01.2027."
          $0.whatToDo.removeFirst()
        },
        letter: RunningExample.letter.replacing(
          "Klagefristen er 6 uker fra datoen på dette brevet.", with: "Klagefristen er 23.01.2027."),
        in: l10n.language)
    }
  }

  @Test func medium() throws {
    try snapshot("result.medium", .somali) { l10n in
      result(RunningExample.mediumExplanation, in: l10n.language)
    }
  }

  @Test func notFound() throws {
    try snapshot("result.not_found", .matrix) { l10n in
      result(
        RunningExample.informationExplanation, letter: RunningExample.informationLetter,
        in: l10n.language)
    }
  }

  @Test func noContact() throws {
    try snapshot("result.no_contact", .somali) { l10n in
      result(
        RunningExample.with { $0.contact = Contact(phone: nil, email: nil, sourceQuote: nil) },
        letter: RunningExample.letter.replacing(
          "Har du spørsmål, kan du ringe oss på 12 34 56 78.\n\n", with: ""),
        in: l10n.language)
    }
  }

  @Test func noLink() throws {
    try snapshot("result.no_link", .somali) { l10n in
      result(
        RunningExample.with { $0.officialLink = OfficialLink(domain: nil, url: nil) },
        in: l10n.language)
    }
  }

  /// R10: the type alone, and "Contact" without a name is no heading.
  @Test func noSender() throws {
    try snapshot("result.no_sender", .somali) { l10n in
      result(
        example(paragraphs: 1..<3) {
          $0.sender = nil
          $0.senderSourceQuote = nil
          $0.senderKey = .annet
          $0.officialLink = OfficialLink(domain: nil, url: nil)
          $0.confidence = .medium
          $0.uncertainFields = [.sender]
        }, in: l10n.language)
    }
  }

  @Test func explanationInNorwegian() throws {
    try snapshot("result.expl_nb", .somali) { _ in result(in: .nb) }
  }

  @Test func explanationInEnglish() throws {
    try snapshot("result.expl_en", .somali) { _ in result(in: .en) }
  }

  @Test func promptThanks() throws {
    try snapshot("result.prompt_thanks", .somali) { l10n in
      result(in: l10n.language, question: .thanked)
    }
  }

  /// History is on: the letter was saved when its result came, on the day after its date.
  @Test func savedOnArrival() throws {
    try snapshot("result.saved_on_arrival", .somali) { l10n in
      result(
        in: l10n.language, question: .hidden, savedOn: Date(timeIntervalSince1970: 1_797_163_200),
        lastButton: .delete {})
    }
  }

  @Test func aiSheet() throws {
    try snapshot("result.ai_sheet", .matrix) { _ in
      AISheetView {}.background(Color(.surfaceElevated))
    }
  }

  @Test func foundFromRightToLeft() throws {
    try snapshot("rtl.result.found", .single(rtl: true, contrast: false)) { l10n in
      result(in: l10n.language)
    }
  }

  @Test func mediumWithMoreContrast() throws {
    try snapshot("contrast.result.medium", .single(rtl: false, contrast: true)) { l10n in
      result(RunningExample.mediumExplanation, in: l10n.language)
    }
  }
}
