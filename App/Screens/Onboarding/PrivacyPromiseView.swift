import SwiftUI

/// What happens to the letter, before the camera is ever opened (screens.md 2.2).
struct PrivacyPromiseView: View {
  let model: AppModel

  var body: some View {
    ScreenScaffold(title: nil, back: model.backToLanguage) {
      PrivacyPromisePage(model: model)
    } buttons: {
      PrivacyPromiseButtons(model: model)
    }
  }
}

struct PrivacyPromisePage: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    SentenceHeading(l10n.text(.privacyHeading))
      .neverCut()
      .identified(by: .privacyHeading)
    VStack(spacing: 0) {
      row(.lockShield, .privacyRow1)
      row(.lockFill, .privacyRow2)
      row(.lockShield, .privacyRow3)
      row(.sparkles, .privacyRow4)
    }
    VStack(spacing: Space.s3) {
      line(.privacyNotOffice)
      line(.privacyFooter)
    }
    QuietLink(l10n.text(.privacyPolicyLink)) { model.open(.privacyPolicy) }
      .identified(by: .privacyPolicyLink)
  }

  private func row(_ symbol: Symbol, _ key: L10nKey) -> some View {
    IconRow(symbol: symbol, text: l10n.text(key)).neverCut().identified(by: key)
  }

  private func line(_ key: L10nKey) -> some View {
    Text(verbatim: l10n.text(key))
      .typeStyle(.paragraph)
      .foregroundStyle(Color(.textSecondary))
      .frame(maxWidth: .infinity, alignment: .leading)
      .neverCut()
      .identified(by: key)
  }
}

struct PrivacyPromiseButtons: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    PrimaryButton(l10n.text(.privacyCta), symbol: .checkmarkCircle, action: model.acceptPromise)
      .identified(by: .privacyCta)
  }
}
