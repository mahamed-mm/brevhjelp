import PrivacyUI
import SwiftUI

/// The way to call the sender, with the sentence the number comes from (design-system 6.16).
///
/// No number means no button. The same holds for a number whose quote has no words, and for a
/// `tel` that is not the printed number: a number comes from its own sentence, and what is called
/// is what is seen.
struct ContactBlock: View {
  /// `sender` is nil when the sender is unknown or its quote could not be verified (R10, P18),
  /// and then the block has no heading.
  enum State: Equatable {
    /// `phone` as printed, and `tel` from `PhoneLink.url(for: phone)`.
    case found(sender: String?, phone: String, tel: URL, quote: String, isUncertain: Bool)
    case notFound(sender: String?)
  }

  private let state: State
  private let isPrimary: Bool

  /// `isPrimary`: the call is the screen's one filled button (Result Low Confidence).
  init(_ state: State, isPrimary: Bool) {
    if case .found(let sender, let phone, let tel, let quote, _) = state,
      !quote.hasWords || PhoneLink.url(for: phone) != tel
    {
      self.state = .notFound(sender: sender)
    } else {
      self.state = state
    }
    self.isPrimary = isPrimary
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.openURL) private var openURL

  var body: some View {
    switch state {
    case .found(let sender, let phone, let tel, let quote, let isUncertain):
      card(sender) {
        if isUncertain { ConfidenceBadge(.checkThis) }
        callButton(phone) { openURL(tel) }
          .accessibilityLabel(Text(verbatim: localization.text(.contactCall, phone)))
          .accessibilityValue(
            Text(
              verbatim: isUncertain
                ? localization.text(ConfidenceBadge.Kind.checkThis.key) : ""))
        SourceQuote(quote, label: localization.text(.quoteFromLetter), form: .standalone)
      }
    case .notFound(let sender):
      card(sender) {
        Text(verbatim: localization.text(.contactNone))
          .typeStyle(.paragraph)
          .foregroundStyle(Color(.textPrimary))
      }
    }
  }

  private func card(
    _ sender: String?, @ViewBuilder content: () -> some View
  ) -> some View {
    Card(
      header: sender.map { localization.text(.contactLabel, $0) }, symbol: nil, content: content
    )
    .neverCut()
  }

  @ViewBuilder private func callButton(
    _ phone: String, call: @escaping () -> Void
  ) -> some View {
    // The number runs from left to right in every language: U+2066 and U+2069 keep it apart.
    let title = localization.text(
      .contactCall, "\u{2066}" + LineBreaks.betweenDigitGroups(phone) + "\u{2069}")
    if isPrimary {
      PrimaryButton(title, symbol: .phoneFill, action: call)
    } else {
      SecondaryButton(title, symbol: .phoneFill, action: call)
    }
  }
}
