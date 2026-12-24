import SwiftUI

/// What support pays for (screens.md 2.13). Until there is a way to pay, there is no payment
/// control and no amount (R13).
struct SupportView: View {
  let model: AppModel

  private func back() {
    model.back(from: .support)
  }

  var body: some View {
    ScreenScaffold(title: nil, back: back) {
      SupportPage()
    } buttons: {
      SupportButtons(model: model)
    }
  }
}

struct SupportPage: View {
  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    SentenceHeading(l10n.text(.settingsSupport))
      .identified(by: .settingsSupport)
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
