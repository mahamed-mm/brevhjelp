import SwiftUI
import Testing

@testable import Brevhjelp

/// The settings list (screens.md 2.13), with saved letters off and on.
@MainActor
struct SettingsSnapshots {
  private let test: TestDependencies

  init() throws { test = try TestDependencies() }

  private func model(history isOn: Bool) -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    settings.historyEnabled = isOn
    return AppModel(dependencies: test.dependencies())
  }

  private func screen(_ model: AppModel, _ l10n: LocalizationController) -> some View {
    model.l10n.setLanguage(l10n.language)
    return NavigationStack { SettingsView(model: model, onDeleteAll: {}) }
  }

  @Test func off() throws {
    let model = model(history: false)
    try snapshot("settings.off", .matrix) { screen(model, $0) }
  }

  @Test func on() throws {
    let model = model(history: true)
    try snapshot("settings.on", .somali) { screen(model, $0) }
  }

  @Test func offRightToLeft() throws {
    let model = model(history: false)
    try snapshot("rtl.settings.off", .single(rtl: true, contrast: false)) { screen(model, $0) }
  }
}
