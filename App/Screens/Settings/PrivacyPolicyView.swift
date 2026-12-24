import SwiftUI

/// The privacy policy, opened from Settings and from the Privacy Promise. It shows the Promise's
/// lines until the legal text exists (R13).
struct PrivacyPolicyView: View {
  let model: AppModel

  private func back() {
    model.back(from: .privacyPolicy)
  }

  var body: some View {
    ScreenScaffold(title: nil, back: back) {
      PrivacyPolicyPage()
    } buttons: {
    }
  }
}

struct PrivacyPolicyPage: View {
  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    SentenceHeading(l10n.text(.settingsPrivacy))
      .identified(by: .settingsPrivacy)
    PrivacyPromiseLines()
  }
}
