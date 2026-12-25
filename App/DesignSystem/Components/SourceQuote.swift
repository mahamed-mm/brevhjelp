import PrivacyUI
import SwiftUI

/// The exact sentence of the letter that something comes from (design-system 6.9). It is always
/// whole and always visible, and it cannot be selected or copied (P57).
///
/// A quote with no words in it is not drawn at all, nor its label. What needs the quote must say
/// so itself, as `DeadlineBanner` and `ContactBlock` do.
struct SourceQuote: View {
  enum Form {
    /// On Text Review and under a phone number.
    case standalone
    /// Under each item of what the letter says.
    case compact
    /// Inside the Deadline Banner.
    case nested
  }

  private let quote: String
  private let label: String
  private let form: Form

  /// `label` is in the app's language, as "From the letter:". The marks around the quote are the
  /// component's.
  init(_ quote: String, label: String, form: Form) {
    self.quote = quote
    self.label = label
    self.form = form
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    if quote.hasWords { block }
  }

  private var block: some View {
    VStack(alignment: .leading, spacing: Space.s1) {
      SymbolLabel(
        // It only decorates the label, so it goes first (5.4).
        text: label, symbol: dynamicTypeSize.stacksSymbols ? nil : .textQuote, style: .paragraph
      )
      .foregroundStyle(Color(isNested ? .deadlineQuoteLabel : .quoteLabel))
      SensitiveText("«" + quote + "»")
        .typeStyle(.paragraph)
        .foregroundStyle(Color(isNested ? .deadlineQuoteText : .quoteText))
        .frame(maxWidth: .infinity, alignment: .leading)
        // Norwegian, also in an app that runs from right to left.
        .environment(\.layoutDirection, .leftToRight)
    }
    .neverCut()
    .padding(.vertical, form == .compact ? Space.s2 : Space.s3)
    .padding(.leading, Space.s4)
    .padding(.trailing, Space.s3)
    .ruledPaper(
      radius: isNested ? Radius.control : Radius.card,
      fill: isNested ? .deadlineQuoteBg : .quoteBg,
      rule: isNested ? .deadlineQuoteRule : .quoteRule, ruleWidth: Size.quoteRule
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(spoken.text))
  }

  private var isNested: Bool { form == .nested }

  private var spoken: SpokenLabel {
    var spoken = SpokenLabel()
    spoken.app(label)
    spoken.letter(quote)
    return spoken
  }
}
