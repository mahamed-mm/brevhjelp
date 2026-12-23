import Foundation
import LetterPipeline
import LetterSchema

/// What Result Low Confidence shows, as plain values (screens.md 2.10).
enum LowConfidenceContent: Equatable {
  /// Variant A: the letter was not understood. There is no place in it for words of the AI.
  case unsure(UnsureContent)
  /// Variant B: all but the deadline was understood. The type is for its Norwegian word.
  case partial(ResultContent, LetterType)

  /// `result` is one that is not shown as a sure one: its variant is A or B.
  @MainActor static func make(
    _ result: LetterResult, explanationLanguage: AppLanguage, l10n: LocalizationController
  ) -> LowConfidenceContent {
    if result.variant == .lowConfidenceB, let explanation = result.explanation {
      let content = ResultContent.make(
        explanation, variant: .lowConfidenceB, explanationLanguage: explanationLanguage,
        l10n: l10n)
      // The heading says that we know the sender. A name without a word in it is none.
      if case .uncertain = content.banner { return .partial(content, explanation.letterType) }
    }
    return .unsure(.make(result.explanation, l10n: l10n))
  }

  var ways: WaysToSender {
    switch self {
    case .unsure(let content): content.ways
    case .partial(let content, _): WaysToSender(contact: content.contact, link: content.link)
    }
  }
}

/// Only what the letter itself proves: who sent it, when, and how to reach them.
struct UnsureContent: Equatable {
  struct Fact: Equatable {
    let sentence: String
    let isUncertain: Bool
  }

  let subline: String
  let sender: Fact?
  let letterDate: Fact?
  let ways: WaysToSender

  /// `explanation` is guarded, and nil when the answer failed the schema.
  @MainActor static func make(
    _ explanation: LetterExplanation?, l10n: LocalizationController
  ) -> UnsureContent {
    guard let explanation else {
      return UnsureContent(
        subline: l10n.text(.lowSublineAUnknown), sender: nil, letterDate: nil,
        ways: WaysToSender(contact: .notFound(sender: nil), link: nil))
    }
    let content = ResultContent.make(
      explanation, variant: .lowConfidenceA, explanationLanguage: l10n.language, l10n: l10n)
    var sender: ResultContent.Row?
    if case .rows(let rows) = content.senderLine { sender = rows.first }
    return UnsureContent(
      subline: sender.map { l10n.text(.lowSublineA, $0.value) } ?? l10n.text(.lowSublineAUnknown),
      sender: sender.map {
        Fact(sentence: l10n.text(.lowFrom, $0.value), isUncertain: $0.isUncertain)
      },
      letterDate: letterDate(of: explanation, l10n),
      ways: WaysToSender(contact: content.contact, link: content.link))
  }

  /// With the line of the letter it stands in. That line was compared with the date.
  @MainActor private static func letterDate(
    of explanation: LetterExplanation, _ l10n: LocalizationController
  ) -> Fact? {
    guard explanation.letterDateSourceQuote?.hasWords == true,
      let date = explanation.letterDate.flatMap(l10n.date(iso:))
    else { return nil }
    return Fact(
      sentence: l10n.text(.lowDate, date),
      isUncertain: explanation.uncertainFields.contains(.letterDate))
  }
}

/// How to reach the sender. The best way there is is the screen's one filled button.
struct WaysToSender: Equatable {
  enum Primary { case call, link, done }

  let contact: ContactBlock.State
  /// A key of our own list.
  let link: DomainKey?

  /// `.done`: there is no way, and the user can only tell us who sent the letter.
  var primary: Primary {
    if case .found = contact { return .call }
    return link == nil ? .done : .link
  }
}

extension LowConfidenceContent: NamesOnlyItself {}
extension UnsureContent: NamesOnlyItself {}
extension UnsureContent.Fact: NamesOnlyItself {}
extension WaysToSender: NamesOnlyItself {}
