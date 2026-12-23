import SwiftUI

/// The choice of the app's language (screens.md 2.1): at the first launch, where Somali stands
/// chosen until the user chooses, and from Settings, where a tap on a row applies at once.
struct LanguageSelectView: View {
  let model: AppModel
  let inSettings: Bool

  /// What is chosen on the first launch and not yet stored.
  @State private var selected: AppLanguage

  init(model: AppModel, inSettings: Bool) {
    self.model = model
    self.inSettings = inSettings
    _selected = State(initialValue: model.l10n.language)
  }

  var body: some View {
    ScreenScaffold(title: nil, back: back) {
      LanguageSelectPage(model: model, inSettings: inSettings, selected: $selected)
    } buttons: {
      if !inSettings { LanguageSelectButtons(model: model, selected: selected) }
    }
  }

  private var back: (() -> Void)? {
    inSettings ? { model.back(from: .language) } : nil
  }
}

/// The heading in every language, each line in its own, and a row for each language.
struct LanguageSelectPage: View {
  let model: AppModel
  let inSettings: Bool
  @Binding var selected: AppLanguage

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    VStack(spacing: Space.s3) {
      ForEach(AppLanguage.allCases, id: \.self) { language in
        SentenceHeading(
          l10n.text(.langHeading, in: language),
          symbol: language == AppLanguage.allCases.first ? .characterBubble : nil
        )
        .identified(by: .langHeading)
        .environment(\.locale, language.locale)
        .environment(\.layoutDirection, language.layoutDirection)
      }
    }
    VStack(spacing: Space.s3) {
      ForEach(AppLanguage.allCases, id: \.self) { language in
        OptionRow(
          l10n.text(language.endonym), languageTag: language.rawValue, state: state(of: language)
        ) {
          if inSettings { model.chooseLanguage(language) } else { selected = language }
        }
        .identified(by: language.endonym)
      }
    }
  }

  private func state(of language: AppLanguage) -> OptionRow.State {
    if inSettings {
      language == model.l10n.language ? .current : .unselected
    } else {
      language == selected ? .selected : .unselected
    }
  }
}

struct LanguageSelectButtons: View {
  let model: AppModel
  let selected: AppLanguage

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    // In the language of the row that is marked, so that it can be read before it is pressed
    // (P135).
    PrimaryButton(l10n.text(.langContinue, in: selected), symbol: .checkmarkCircle) {
      model.chooseLanguage(selected)
    }
    .identified(by: .langContinue)
    .environment(\.locale, selected.locale)
  }
}
