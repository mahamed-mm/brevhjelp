import SwiftUI
import Testing

@testable import Brevhjelp

/// The four information pages that Settings opens (screens.md 2.13).
@MainActor
struct SettingsPagesSnapshots {
  private let test: TestDependencies

  init() throws { test = try TestDependencies() }

  private func model() -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    let model = AppModel(dependencies: test.dependencies())
    model.launch()
    return model
  }

  /// A page in the stack it has in the app, in the picture's language.
  private func screen(
    _ model: AppModel, _ l10n: LocalizationController, @ViewBuilder content: () -> some View
  ) -> some View {
    model.l10n.setLanguage(l10n.language)
    return NavigationStack { content() }
  }

  @Test func support() throws {
    let model = model()
    try snapshot("settings.support", .somali) { l10n in
      screen(model, l10n) { SupportView(model: model) }
    }
  }

  @Test func policy() throws {
    let model = model()
    try snapshot("settings.policy", .somali) { l10n in
      screen(model, l10n) { PrivacyPolicyView(model: model) }
    }
  }

  @Test func aiInfo() throws {
    let model = model()
    try snapshot("settings.ai_info", .somali) { l10n in
      screen(model, l10n) { AIInfoView(model: model) }
    }
  }

  @Test func about() throws {
    // A version of its own, so that a new one of the app changes no picture.
    let model = model()
    try snapshot("settings.about", .somali) { l10n in
      screen(model, l10n) { AboutView(model: model, version: "1.0") }
    }
  }
}
