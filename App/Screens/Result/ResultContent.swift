import Foundation
import LetterPipeline
import LetterSchema

/// What a result shows, as plain values (screens.md 2.9). The answer says what the AI found; this
/// says how much of it may be shown, so a view decides nothing about a letter.
///
/// A claim is shown with the sentence of the letter it comes from. A deadline without one is not
/// shown at all (guardrail 3).
struct ResultContent: Equatable {
  enum SenderLine: Equatable {
    case sentence(String)
    /// Where the sender or the type is unsure: a mark never has to point at half a sentence.
    /// Also where no sender is proven (P186).
    case rows([Row])
  }

  struct Row: Equatable {
    let label: String
    /// nil: not found. The row is drawn and read as that (P186).
    let value: String?
    let isUncertain: Bool
  }

  /// One thing the letter says, and where it says so.
  struct Item: Equatable {
    let text: String
    let quote: String
    let isUncertain: Bool
  }

  let senderLine: SenderLine
  /// In the language of the explanation, like the text of each item. All else is in the app's.
  let summary: String
  let banner: DeadlineBanner.State
  let items: [Item]
  let contact: ContactBlock.State
  /// Only of a proven sender: a website names an office as well as a name does (P143, P149).
  let link: DomainKey?

  /// The summary as VoiceOver reads it, one after the other.
  var paragraphs: [String] {
    summary.split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter(\.hasWords)
  }

  /// `explanation` must be guarded, as it is in a `LetterResult`: the quotes were found in the
  /// letter. `variant` is the one of that result. For `.lowConfidenceA` nothing is explained:
  /// the sender alone in `senderLine`, no summary, no items and no deadline.
  @MainActor static func make(
    _ explanation: LetterExplanation, variant: ResultVariant, explanationLanguage: AppLanguage,
    l10n: LocalizationController
  ) -> ResultContent {
    let isExplained = variant != .lowConfidenceA
    let sender = provenSender(of: explanation)
    return ResultContent(
      senderLine: senderLine(of: explanation, sender: sender, withType: isExplained, l10n),
      summary: isExplained
        ? l10n.aiText(explanation.summary(in: explanationLanguage), in: explanationLanguage) : "",
      banner: banner(of: explanation, variant: variant, sender: sender, l10n),
      items: isExplained
        ? explanation.whatToDo.compactMap { item in
          shown(item.sourceQuote).map { quote in
            Item(
              text: l10n.aiText(item.text(in: explanationLanguage), in: explanationLanguage),
              quote: quote, isUncertain: item.uncertain)
          }
        } : [],
      contact: contact(of: explanation, sender: sender),
      link: sender == nil ? nil : explanation.officialLink.domain)
  }

  // MARK: The parts

  @MainActor private static func banner(
    of explanation: LetterExplanation, variant: ResultVariant, sender: String?,
    _ l10n: LocalizationController
  ) -> DeadlineBanner.State {
    switch variant {
    case .lowConfidenceA: return .notFound
    // The sentence names the sender. Without one there is no variant B.
    case .lowConfidenceB: return sender.map { .uncertain(sender: $0) } ?? .notFound
    case .result: break
    }
    guard let date = explanation.deadline.flatMap(l10n.date(iso:)),
      let quote = shown(explanation.deadlineSourceQuote)
    else { return .notFound }
    switch explanation.deadlineBasis {
    case .absolute:
      return .found(date: date, quote: quote, anchorQuote: nil)
    case .relativeAnchored:
      guard let anchorQuote = shown(explanation.letterDateSourceQuote) else { return .notFound }
      return .found(date: date, quote: quote, anchorQuote: anchorQuote)
    case .relativeUnanchored, nil:
      return .notFound
    }
  }

  @MainActor private static func senderLine(
    of explanation: LetterExplanation, sender: String?, withType: Bool,
    _ l10n: LocalizationController
  ) -> SenderLine {
    let from = Row(
      label: l10n.text(.reviewLabelSender), value: sender,
      isUncertain: sender != nil && explanation.uncertainFields.contains(.sender))
    // Variant A builds its own row where there is none: its sentences would take the words
    // "Not found" for a name (P186).
    guard withType else { return .rows(sender == nil ? [] : [from]) }
    let type = Row(
      label: l10n.text(.resultLabelType), value: l10n.text(explanation.letterType.label),
      // "We are not sure of the type" claims nothing that a sentence could prove.
      isUncertain: explanation.uncertainFields.contains(.letterType)
        || explanation.letterType != .annet && shown(explanation.letterTypeSourceQuote) == nil)
    guard let name = from.value, let typeWords = type.value, !from.isUncertain, !type.isUncertain
    else { return .rows([from, type]) }
    return .sentence(l10n.text(.resultSenderType, name, typeWords))
  }

  /// A number that cannot be called counts as none, and an e-mail address is not shown (R11).
  private static func contact(
    of explanation: LetterExplanation, sender: String?
  ) -> ContactBlock.State {
    guard let phone = explanation.contact.phone, let tel = PhoneLink.url(for: phone),
      let quote = shown(explanation.contact.sourceQuote)
    else { return .notFound(sender: sender) }
    return .found(
      sender: sender, phone: phone, tel: tel, quote: quote,
      isUncertain: explanation.uncertainFields.contains(.contact))
  }

  /// The sender when a sentence of the letter names it (R10, P18). All that a result makes of the
  /// `sender` field takes it from here: an unproven name is free text of the AI, also with a mark
  /// (P158). The summary and the items are the AI's own words and can still mention a name.
  private static func provenSender(of explanation: LetterExplanation) -> String? {
    shown(explanation.senderSourceQuote) == nil ? nil : shown(explanation.sender)
  }

  /// Words of the letter in lines of their own, and nil when there are none. Only for the screen:
  /// what is compared with the letter keeps the letter's lines.
  private static func shown(_ words: String?) -> String? {
    guard let words, words.hasWords else { return nil }
    return words.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }
}

extension LetterType {
  /// "a decision (vedtak)". The word in parentheses is the letter's own, `rawValue`.
  var label: L10nKey {
    switch self {
    case .vedtak: .typeVedtak
    case .varsel: .typeVarsel
    case .krav: .typeKrav
    case .informasjon: .typeInformasjon
    case .innkalling: .typeInnkalling
    case .annet: .typeAnnet
    }
  }
}

extension LetterExplanation {
  fileprivate func summary(in language: AppLanguage) -> String {
    switch language {
    case .so: summarySo
    case .nb: summaryNbEasy
    case .en: summaryEn
    }
  }
}

extension WhatToDo {
  fileprivate func text(in language: AppLanguage) -> String {
    switch language {
    case .so: textSo
    case .nb: textNbEasy
    case .en: textEn
    }
  }
}

/// Holds words of a letter, and shows none of them in a log or a dump: only what type it is.
protocol NamesOnlyItself: CustomStringConvertible, CustomDebugStringConvertible,
  CustomReflectable
{}

extension NamesOnlyItself {
  var description: String { String(describing: Self.self) }
  var debugDescription: String { description }
  var customMirror: Mirror { Mirror(self, children: []) }
}

extension ResultContent: NamesOnlyItself {}
extension ResultContent.SenderLine: NamesOnlyItself {}
extension ResultContent.Row: NamesOnlyItself {}
extension ResultContent.Item: NamesOnlyItself {}
