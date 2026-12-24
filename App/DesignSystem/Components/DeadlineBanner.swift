import PrivacyUI
import SwiftUI

/// The deadline and the sentence it comes from, as one thing (design-system 6.8).
///
/// A date cannot be given without its quote. A quote with no words in it is no quote, and then
/// the banner says that no deadline was found.
struct DeadlineBanner: View {
  enum State: Equatable {
    /// `date` is written out in the app's language. `anchorQuote` is the line with the letter's
    /// date, when the deadline was counted from it.
    case found(date: String, quote: String, anchorQuote: String?)
    case notFound
    /// Letters of this kind often have a deadline, and we found none (Result Low Confidence B).
    case uncertain(sender: String)
  }

  private let state: State

  init(_ state: State) {
    if case .found(let date, let quote, let anchorQuote) = state,
      ![date, quote, anchorQuote ?? quote].allSatisfy(\.hasWords)
    {
      self.state = .notFound
    } else {
      self.state = state
    }
  }

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    let card = RoundedRectangle(cornerRadius: Radius.card)
    VStack(alignment: .leading, spacing: Space.s3) {
      switch state {
      case .found(let date, let quote, let anchorQuote):
        label(.calendar)
        SensitiveText(date).typeStyle(.deadlineDate)
        VStack(spacing: Space.s2) {
          SourceQuote(quote, label: localization.text(.quoteFromLetter), form: .nested)
          if let anchorQuote {
            SourceQuote(
              anchorQuote, label: localization.text(.deadlineAnchorLabel), form: .nested)
          }
        }
      case .notFound:
        label(.calendarBadgeMinus)
        Text(verbatim: localization.text(.deadlineNone)).typeStyle(.paragraph)
      case .uncertain(let sender):
        label(.exclamationmarkCircle, symbolColor: .uncertainAccent)
        Text(verbatim: localization.text(.deadlineUncertain, sender)).typeStyle(.paragraph)
      }
    }
    .foregroundStyle(Color(textColor))
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
    .padding(Space.cardPadding)
    .background {
      switch state {
      case .found:
        card.fill(Color(.deadlineBg))
      case .notFound:
        card.fill(Color(.surface))
          .overlay { card.strokeBorder(Color(.borderStrong), lineWidth: Size.outline) }
      case .uncertain:
        Color.clear.ruledPaper(
          radius: Radius.card, fill: .uncertainBg, rule: .uncertainAccent,
          ruleWidth: Size.uncertainRule)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(spoken.text))
    // Found by those who move from heading to heading.
    .accessibilityAddTraits(.isHeader)
    .identified(by: .deadlineLabel)
  }

  private func label(_ symbol: Symbol, symbolColor: ColorToken? = nil) -> some View {
    SymbolLabel(
      text: localization.text(.deadlineLabel), symbol: symbol, style: .title3,
      symbolColor: symbolColor)
  }

  private var textColor: ColorToken {
    switch state {
    case .found: .deadlineText
    case .notFound: .textPrimary
    case .uncertain: .uncertainText
    }
  }

  private var spoken: SpokenLabel {
    let label = localization.text(.deadlineLabel)
    var spoken = SpokenLabel()
    switch state {
    case .found(let date, let quote, let anchorQuote):
      spoken.app(label + ", " + date)
      spoken.app(localization.text(.quoteFromLetter))
      spoken.letter(quote)
      if let anchorQuote {
        spoken.app(localization.text(.deadlineAnchorLabel))
        spoken.letter(anchorQuote)
      }
    case .notFound:
      spoken.app(label)
      spoken.app(localization.text(.deadlineNone))
    case .uncertain(let sender):
      spoken.app(label)
      spoken.app(localization.text(.deadlineUncertain, sender))
    }
    return spoken
  }
}
