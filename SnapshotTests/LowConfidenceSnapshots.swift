import LetterPipeline
import LetterSchema
import SwiftUI
import Testing

@testable import Brevhjelp

/// The result the app is not sure of (screens.md 2.10) in its states. The letters are the running
/// example from a poor photo, damaged as in the mockups 07 and 07b.
@MainActor
struct LowConfidenceSnapshots {
  private func result(
    _ explanation: LetterExplanation?, letter: String, _ l10n: LocalizationController
  ) -> some View {
    NavigationStack {
      LowConfidencePage(
        content: .make(
          LetterResult(alreadyGuarded: explanation), explanationLanguage: l10n.language,
          l10n: l10n),
        letterText: letter, isNothingSaved: true, language: .constant(l10n.language),
        isAISheetDue: false,
        onAISheetClosed: {}, onLetterText: {}, onContact: {}, onScanAgain: {}, onDone: {})
    }
  }

  // MARK: A

  /// Only the date and the line with the number can be read.
  private static let unreadable = {
    let damaged = [
      "Vedtak om dagpenger": "Ved1ak om d gpen er",
      """
      Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026. \
      Dagpengene utgjør 1 180 kroner per dag før skatt.
      """: """
      Vi har inn ilget s knad n din om dagp nger. Du f r dagpenger fra 0 .12.2 26. Dagpe gene \
      utg r 1 1 0 kr ner per dag f r skatt.
      """,
      """
      For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være \
      registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.
      """: """
      For  f  utbet lt dagpe ger m du se de meld kort hv r 1 . dag. Du m ogs v re regist ert som \
      arbeids ker og v re akt v jobbs ker i hel peri den.
      """,
      """
      Du har rett til å klage
      Klagefristen er 6 uker fra datoen på dette brevet. Klagen sender du til NAV.
      """: """
      Du har re t til  kl ge
      K agefr sten er  uker fra d toen p dette br vet. Kla en sen er du til N V.
      """,
    ]
    return damaged.reduce(RunningExample.letter) { $0.replacing($1.key, with: $1.value) }
  }()

  private static let phoneLine = "Har du spørsmål, kan du ringe oss på 12 34 56 78.\n\n"
  private static let noContact = Contact(phone: nil, email: nil, sourceQuote: nil)

  @Test func notSure() throws {
    try snapshot("low.a", .matrix) { l10n in
      result(RunningExample.with { $0.confidence = .low }, letter: Self.unreadable, l10n)
    }
  }

  /// The website takes the place of the number.
  @Test func notSureWithoutANumber() throws {
    try snapshot("low.a.no_contact", .somali) { l10n in
      result(
        RunningExample.with {
          $0.confidence = .low
          $0.contact = Self.noContact
        }, letter: Self.unreadable.replacing(Self.phoneLine, with: ""), l10n)
    }
  }

  /// The answer could not be used at all.
  @Test func notSureWhoSentIt() throws {
    try snapshot("low.a.unknown_sender", .somali) { l10n in
      result(nil, letter: Self.unreadable.replacing(Self.phoneLine, with: ""), l10n)
    }
  }

  // MARK: B

  /// All but the sentence with the deadline can be read.
  private static let withoutDeadline = RunningExample.letter.replacing(
    "Klagefristen er 6 uker fra datoen på dette brevet. Klagen sender du til NAV.",
    with: "Kl gefri ten er  uk r fra dat en p dett  br v t. Kla en se der du til NAV.")

  /// What was said about the deadline is not in it: its sentence was not read.
  private func partial(
    _ change: (inout RunningExample.Draft) -> Void = { _ in }
  ) -> LetterExplanation {
    RunningExample.with { draft in
      draft.deadline = nil
      draft.deadlineSourceQuote = nil
      draft.deadlineBasis = nil
      draft.whatToDo.removeFirst()
      for summary in [\RunningExample.Draft.summarySo, \.summaryNbEasy, \.summaryEn] {
        draft[keyPath: summary] = draft[keyPath: summary].components(separatedBy: "\n\n")
          .dropLast().joined(separator: "\n\n")
      }
      change(&draft)
    }
  }

  @Test func noDeadline() throws {
    try snapshot("low.b", .matrix) { l10n in
      result(partial(), letter: Self.withoutDeadline, l10n)
    }
  }

  /// Neither a number nor a website, so the app asks who sent the letter.
  @Test func noDeadlineAndNoWayToTheSender() throws {
    try snapshot("low.b.no_contact", .somali) { l10n in
      result(
        partial {
          $0.contact = Self.noContact
          $0.officialLink = OfficialLink(domain: nil, url: nil)
        }, letter: Self.withoutDeadline.replacing(Self.phoneLine, with: ""), l10n)
    }
  }

  @Test func noDeadlineFromRightToLeft() throws {
    try snapshot("rtl.low.b", .single(rtl: true, contrast: false)) { l10n in
      result(partial(), letter: Self.withoutDeadline, l10n)
    }
  }
}
