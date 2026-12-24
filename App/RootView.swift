import LetterSchema
import PrivacyUI
import SwiftUI

/// The one navigation stack of the app, the scan cover and the privacy cover.
struct RootView: View {
  let model: AppModel

  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.tellVoiceOver) private var tellVoiceOver
  /// The path when it has not changed for a second, so that no other screen still slides out.
  @State private var restingPath: [Route]?

  /// What stands on the screen, without the sheets over it.
  private struct Place: Equatable {
    let stageChanges: Int
    let path: [Route]
  }

  /// The system's camera question stands over Camera Primer and nothing else. The word to tap is on
  /// that screen, so the user has to see it.
  private var showsCameraQuestion: Bool { model.isAskingForCamera && restingPath == [] }

  var body: some View {
    @Bindable var model = model
    NavigationStack(path: $model.path) {
      start.navigationDestination(for: Route.self, destination: screen)
    }
    // Every screen that slides in, comes back or takes the place of another (P91, P127). On the
    // stack itself, so that no screen can forget it.
    .tapLock(on: Place(stageChanges: model.stageChanges, path: model.path))
    // Only the letter's step opens and closes it, so that the two cannot disagree.
    .fullScreenCover(isPresented: .constant(model.showsScanner)) { scan }
    // A sheet or a cover stands above this one. The window that `SceneCover` brings is above them.
    .privacyCover(style: .brevhjelp(model.l10n), whileInactive: !showsCameraQuestion)
    .background(
      SceneCover(style: .brevhjelp(model.l10n)) { !showsCameraQuestion }.accessibilityHidden(true)
    )
    .localized(by: model.l10n)
    // The question comes and goes while the scene is inactive, and no notification tells of it.
    .onChange(of: showsCameraQuestion) { PrivacyCoverController.shared.askAgain() }
    // One first screen in the place of another: VoiceOver would stay where the button was (P137).
    .onChange(of: model.stageChanges) { tellVoiceOver(.screenChanged) }
    .onChange(of: scenePhase) {
      if scenePhase == .active { model.becameActive() }
    }
    .task(id: model.path) { [path = model.path] in
      restingPath = nil
      try? await Task.sleep(for: .seconds(1))
      if !Task.isCancelled { restingPath = path }
    }
  }

  @ViewBuilder private var start: some View {
    switch model.stage {
    case .language: LanguageSelectView(model: model, inSettings: false)
    case .promise: PrivacyPromiseView(model: model)
    case .main: CameraPrimerView(model: model)
    }
  }

  private var scan: some View { ScanFlowView(model: model) }

  @ViewBuilder private func screen(_ route: Route) -> some View {
    switch route {
    case .cameraDenied: CameraDeniedView(model: model)
    case .review: TextReviewView(model: model)
    case .redaction: RedactionPreviewView(model: model)
    case .processing: ProcessingView(model: model)
    case .result:
      switch model.session?.result?.variant {
      case .lowConfidenceA, .lowConfidenceB: LowConfidenceView(model: model)
      // Without a letter it is the plain background, while the screen still slides out.
      case .result, nil: ResultView(model: model)
      }
    case .history: HistoryView(model: model)
    case .saved(let id): SavedLetterView(model: model, id: id)
    // "Delete all data" does nothing until the model can delete everything.
    case .settings: SettingsView(model: model, onDeleteAll: {})
    case .language: LanguageSelectView(model: model, inSettings: true)
    case .support: SupportView(model: model)
    case .privacyPolicy: PrivacyPolicyView(model: model)
    case .aiInfo: AIInfoView(model: model)
    case .about: AboutView(model: model)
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
  let whileInactive: @MainActor () -> Bool

  func makeUIView(context: Context) -> SceneView {
    let view = SceneView()
    view.style = style
    return view
  }

  func updateUIView(_ view: SceneView, context: Context) { view.whileInactive = whileInactive }

  final class SceneView: UIView {
    var style: PrivacyCoverStyle?
    var whileInactive: @MainActor () -> Bool = { true }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let scene = window?.windowScene else { return }
      PrivacyCoverController.shared.install(in: scene, style: style) { [weak self] in
        self?.whileInactive() ?? true
      }
    }
  }
}
