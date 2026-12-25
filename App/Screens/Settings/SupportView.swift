import SwiftUI

/// What support pays for (screens.md 2.13). Until there is a way to pay, there is no payment
/// control and no amount (R13).
struct SupportView: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  private func back() {
    model.back(from: .support)
  }

  var body: some View {
    ScreenScaffold(title: l10n.text(.settingsSupport), back: back) {
      SupportPage()
    } buttons: {
      SupportButtons(model: model)
    }
  }
}

struct SupportPage: View {
  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    // The bar's title stays small, so at these sizes the heading stands in the page too.
    if dynamicTypeSize.isAccessibilitySize {
      SentenceHeading(l10n.text(.settingsSupport))
        .identified(by: .settingsSupport)
    }
    InfoLine(l10n.text(.settingsSupportLine), key: .settingsSupportLine)
  }
}

struct SupportButtons: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    SecondaryButton(l10n.text(.supportNoThanks), symbol: .xmark) {
      model.back(from: .support)
    }
    .identified(by: .supportNoThanks)
  }
}
