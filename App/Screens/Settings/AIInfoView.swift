import SwiftUI

/// What the AI sheet says, as a page of its own (screens.md 2.13).
struct AIInfoView: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  private func back() {
    model.back(from: .aiInfo)
  }

  var body: some View {
    ScreenScaffold(title: l10n.text(.aisheetHeading), back: back) {
      AIInfoPage()
    } buttons: {
    }
  }
}

struct AIInfoPage: View {
  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    // The bar's title stays small, so at these sizes the heading stands in the page too.
    if dynamicTypeSize.isAccessibilitySize {
      SentenceHeading(l10n.text(.aisheetHeading))
        .identified(by: .aisheetHeading)
    }
    AIExplanationRows()
  }
}
