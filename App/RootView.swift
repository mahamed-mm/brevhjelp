import PrivacyUI
import SwiftUI

/// The one navigation stack of the app, the scan cover and the privacy cover.
struct RootView: View {
  let model: AppModel

  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    @Bindable var model = model
    NavigationStack(path: $model.path) {
      start.navigationDestination(for: Route.self, destination: screen)
    }
    // Only the letter's step opens and closes it, so that the two cannot disagree.
    .fullScreenCover(isPresented: .constant(model.showsScanner)) { scan }
    // A sheet or a cover stands above this one. The window that `SceneCover` brings is above them.
    .privacyCover(style: .brevhjelp(model.l10n))
    .background(SceneCover(style: .brevhjelp(model.l10n)).accessibilityHidden(true))
    .localized(by: model.l10n)
    .onChange(of: scenePhase) {
      if scenePhase == .active { model.becameActive() }
    }
  }

  @ViewBuilder private var start: some View {
    switch model.stage {
    case .language: Color(.bg)
    case .promise: Color(.bg)
    case .main: Color(.bg)
    }
  }

  private var scan: some View { Color(.bg) }

  @ViewBuilder private func screen(_ route: Route) -> some View {
    switch route {
    case .cameraDenied: Color(.bg)
    case .review: Color(.bg)
    case .redaction: Color(.bg)
    case .processing: Color(.bg)
    case .result: Color(.bg)
    case .history: Color(.bg)
    case .saved: Color(.bg)
    case .settings: Color(.bg)
    case .language: Color(.bg)
    case .support: Color(.bg)
    case .privacyPolicy: Color(.bg)
    case .aiInfo: Color(.bg)
    case .about: Color(.bg)
    }
  }
}

extension PrivacyCoverStyle {
  @MainActor static func brevhjelp(_ l10n: LocalizationController) -> Self {
    PrivacyCoverStyle(
      background: UIColor(Color(.privacyCoverBg)), foreground: UIColor(Color(.privacyCoverText)),
      title: l10n.text(.primerAppName))
  }
}

/// Puts the app's cover on the scene of the window it is in, as soon as there is one.
private struct SceneCover: UIViewRepresentable {
  let style: PrivacyCoverStyle

  func makeUIView(context: Context) -> SceneView {
    let view = SceneView()
    view.style = style
    return view
  }

  func updateUIView(_ view: SceneView, context: Context) {}

  final class SceneView: UIView {
    var style: PrivacyCoverStyle?

    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let scene = window?.windowScene else { return }
      PrivacyCoverController.shared.install(in: scene, style: style)
    }
  }
}
