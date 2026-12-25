import SwiftUI
import Testing

@testable import Brevhjelp

/// The first launch, Camera Primer and Camera Denied (screens.md 2.1 to 2.4).
@MainActor
struct OnboardingSnapshots {
  private let test: TestDependencies

  init() throws { test = try TestDependencies() }

  private func model(
    camera: CameraStatus = .granted, stage: AppModel.Stage = .main, history: Bool = false
  ) -> AppModel {
    test.camera.status = camera
    let settings = AppSettings(defaults: test.defaults)
    settings.language = stage == .language ? nil : .so
    settings.promiseSeen = stage == .main
    settings.historyEnabled = history
    let model = AppModel(dependencies: test.dependencies())
    model.launch()
    return model
  }

  /// A screen in the stack it has in the app, in the picture's language.
  private func screen(
    _ model: AppModel, _ l10n: LocalizationController, @ViewBuilder content: () -> some View
  ) -> some View {
    model.l10n.setLanguage(l10n.language)
    return NavigationStack { content() }
  }

  @Test func languageFirst() throws {
    // The row of the picture's language is marked, and the button is in that language (P135).
    let model = model(stage: .language)
    try snapshot("lang.first", .matrix) { l10n in
      screen(model, l10n) { LanguageSelectView(model: model, inSettings: false) }
    }
  }

  @Test func languageSettings() throws {
    let model = model()
    try snapshot("lang.settings", .somali) { l10n in
      screen(model, l10n) { LanguageSelectView(model: model, inSettings: true) }
    }
  }

  @Test func promise() throws {
    let model = model(stage: .promise)
    try snapshot("promise", .matrix) { l10n in
      screen(model, l10n) { PrivacyPromiseView(model: model) }
    }
  }

  @Test func promiseWithMoreContrast() throws {
    let model = model(stage: .promise)
    try snapshot("contrast.promise", .single(rtl: false, contrast: true)) { l10n in
      screen(model, l10n) { PrivacyPromiseView(model: model) }
    }
  }

  @Test func primerFirst() throws {
    let model = model(camera: .notDetermined)
    try snapshot("primer.first", .matrix) { l10n in
      screen(model, l10n) { CameraPrimerView(model: model, allowWord: "Tillat") }
    }
  }

  @Test func primerReturning() throws {
    let model = model(history: true)
    try snapshot("primer.returning", .somali) { l10n in
      screen(model, l10n) { CameraPrimerView(model: model, allowWord: "Tillat") }
    }
  }

  @Test func primerCameraOn() throws {
    let model = model(camera: .denied)
    test.camera.status = .granted
    model.becameActive()
    #expect(model.cameraWasTurnedOn)
    try snapshot("primer.camera_on", .somali) { l10n in
      screen(model, l10n) { CameraPrimerView(model: model, allowWord: "Tillat") }
    }
  }

  @Test func deniedManual() throws {
    let model = model(camera: .denied)
    try snapshot("denied.manual", .matrix) { l10n in
      screen(model, l10n) { CameraDeniedView(model: model, form: .manual) }
    }
  }

  @Test func deniedLink() throws {
    let model = model(camera: .denied)
    try snapshot("denied.link", .somali) { l10n in
      screen(model, l10n) { CameraDeniedView(model: model, form: .link) }
    }
  }
}
