import SwiftUI

/// The privacy policy, opened from Settings and from the Privacy Promise. It shows the Promise's
/// lines until the legal text exists (R13).
struct PrivacyPolicyView: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  private func back() {
    model.back(from: .privacyPolicy)
  }

  var body: some View {
    ScreenScaffold(title: l10n.text(.settingsPrivacy), back: back) {
      PrivacyPolicyPage()
    } buttons: {
    }
  }
}

struct PrivacyPolicyPage: View {
  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    // The bar's title stays small, so at these sizes the heading stands in the page too.
    if dynamicTypeSize.isAccessibilitySize {
      SentenceHeading(l10n.text(.settingsPrivacy))
        .identified(by: .settingsPrivacy)
    }
    PrivacyPromiseLines()
  }
}
