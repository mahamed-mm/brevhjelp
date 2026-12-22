import PrivacyUI
import SwiftUI

/// One thing we read in the letter, for the person to compare with the paper (design-system 6.7).
/// One element for VoiceOver.
struct ReadBackRow: View {
  private let label: String
  private let value: String?
  private let isUncertain: Bool
  private let isLetterText: Bool
  private let norwegianWord: String?

  /// Without a `value` the row says that it was not found, and carries no badge: that is not a
  /// mistake to check. `isLetterText`: the value is a sentence of the letter, and is shown and
  /// spoken as a quote. `norwegianWord`: the part of any other value that is Norwegian, as
  /// "vedtak" in "a decision (vedtak)", for VoiceOver (P65).
  init(
    label: String, value: String?, isUncertain: Bool, isLetterText: Bool,
    norwegianWord: String? = nil
  ) {
    let isFound = value?.hasWords == true
    self.label = label
    self.value = isFound ? value : nil
    self.isUncertain = isUncertain && isFound
    self.isLetterText = isLetterText
    self.norwegianWord = norwegianWord
  }

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s1) {
      Text(verbatim: label)
        .typeStyle(.body)
        .foregroundStyle(Color(.textSecondary))
      if let value, isLetterText {
        SourceQuote(value, label: localization.text(.quoteFromLetter), form: .standalone)
      } else {
        SensitiveText(value ?? localization.text(.reviewNotFound))
          .typeStyle(.body)
          .foregroundStyle(Color(.textPrimary))
      }
      if isUncertain { ConfidenceBadge(.checkThis) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(spoken.text))
  }

  private var spoken: SpokenLabel {
    var spoken = SpokenLabel()
    if let value, isLetterText {
      spoken.app(label)
      spoken.app(localization.text(.quoteFromLetter))
      spoken.letter(value)
    } else {
      spoken.app(
        label + ": " + (value ?? localization.text(.reviewNotFound)),
        norwegian: value == nil ? nil : norwegianWord)
    }
    if isUncertain { spoken.app(localization.text(ConfidenceBadge.Kind.checkThis.key)) }
    return spoken
  }
}
