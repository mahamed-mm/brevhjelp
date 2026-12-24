import SwiftUI

/// What the AI sheet says, as a page of its own (screens.md 2.13).
struct AIInfoView: View {
  let model: AppModel

  private func back() {
    model.back(from: .aiInfo)
  }

  var body: some View {
    ScreenScaffold(title: nil, back: back) {
      AIInfoPage()
    } buttons: {
    }
  }
}

struct AIInfoPage: View {
  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    SentenceHeading(l10n.text(.aisheetHeading))
      .identified(by: .aisheetHeading)
    AIExplanationRows()
  }
}
