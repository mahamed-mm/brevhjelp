import SwiftUI

/// What Brevhjelp is not, and which version this is (screens.md 2.13). Nothing about who makes it
/// until the maker is named (R13).
struct AboutView: View {
  let model: AppModel
  var version = Bundle.main.shortVersion

  @Environment(LocalizationController.self) private var l10n

  private func back() {
    model.back(from: .about)
  }

  var body: some View {
    ScreenScaffold(title: l10n.text(.settingsAbout), back: back) {
      AboutPage(version: version)
    } buttons: {
    }
  }
}

struct AboutPage: View {
  let version: String

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    // The bar's title stays small, so at these sizes the heading stands in the page too.
    if dynamicTypeSize.isAccessibilitySize {
      SentenceHeading(l10n.text(.settingsAbout))
        .identified(by: .settingsAbout)
    }
    VStack(spacing: dynamicTypeSize.paragraphGap) {
      InfoLine(l10n.text(.privacyNotOffice), key: .privacyNotOffice)
      InfoLine(l10n.text(.aboutVersion, version), key: .aboutVersion)
    }
  }
}
