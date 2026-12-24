import SwiftUI
import UIKit

/// The camera is not allowed, and how to allow it (screens.md 2.4). There is always a way out.
struct CameraDeniedView: View {
  /// Which of the two screens of 2.4 the app shows (R8).
  enum Form {
    /// The user opens the Settings app themselves.
    case manual
    /// A button opens the app's own page in the Settings app.
    case link

    /// `link` once the check on a phone has passed (V-M).
    static let current: Form = .manual
  }

  let model: AppModel
  private let form: Form

  /// The Settings app did not open, so the button would be dead.
  @State private var linkFailed = false

  init(model: AppModel, form: Form = .current) {
    self.model = model
    self.form = form
  }

  private var shown: Form { linkFailed ? .manual : form }

  private func back() {
    model.back(from: .cameraDenied)
  }

  var body: some View {
    ScreenScaffold(title: nil, back: back) {
      CameraDeniedPage(form: shown)
    } buttons: {
      CameraDeniedButtons(model: model, form: shown) { linkFailed = true }
    }
  }
}

struct CameraDeniedPage: View {
  let form: CameraDeniedView.Form

  @Environment(LocalizationController.self) private var l10n

  static let steps: [(symbol: Symbol, key: L10nKey)] = [
    (.gearshape, .deniedStep1), (.camera, .deniedStep2), (.switch2, .deniedStep3),
  ]

  var body: some View {
    SentenceHeading(l10n.text(.deniedSentence))
      .identified(by: .deniedSentence)
    // What to do where there is no button for it (P194).
    if form == .manual { InfoLine(l10n.text(.deniedManualHeading), key: .deniedManualHeading) }
    VStack(spacing: 0) {
      ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
        row(number: index + 1, step.symbol, step.key)
      }
    }
  }

  private func row(number: Int, _ symbol: Symbol, _ key: L10nKey) -> some View {
    let text = l10n.text(key)
    let place = l10n.text(.deniedA11yStep, String(number), String(Self.steps.count))
    return IconRow(symbol: symbol, number: number, text: text)
      .accessibilityLabel(Text(verbatim: [place, text].joined(separator: ", ")))
      .identified(by: key)
  }
}

struct CameraDeniedButtons: View {
  let model: AppModel
  let form: CameraDeniedView.Form
  let onFailedLink: () -> Void

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.openURL) private var openURL

  var body: some View {
    if form == .link {
      PrimaryButton(l10n.text(.deniedCta), symbol: .gearshape, action: openSettings)
        .identified(by: .deniedCta)
    }
    SecondaryButton(l10n.text(.deniedNotNow), symbol: .chevronBackward) {
      model.back(from: .cameraDenied)
    }
    .identified(by: .deniedNotNow)
  }

  /// The system's own address of the app's page in the Settings app.
  private func openSettings() {
    guard let settings = URL(string: UIApplication.openSettingsURLString) else {
      return onFailedLink()
    }
    openURL(settings) { opened in
      if opened { model.settingsOpened() } else { onFailedLink() }
    }
  }
}
