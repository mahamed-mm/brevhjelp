import LetterSchema

extension LocalizationController {
  /// `text` from the AI as it is shown: where the proxy took a long number out, it says so in
  /// `language`, the language of the explanation. That is not always the app's: the switcher
  /// above the explanation changes only the explanation.
  func aiText(_ text: String, in language: AppLanguage) -> String {
    let removed = self.text(.resultNumberRemoved, in: language)
    // Without a translation the English mark stays. A gap would hide that a number is missing.
    return removed.isEmpty ? text : text.replacing(NumberRemoved.token, with: removed)
  }
}
