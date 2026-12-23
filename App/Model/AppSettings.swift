import Foundation
import Observation

/// The user's choices, on this phone only (architecture 4.3). No letter text, ever.
@MainActor @Observable final class AppSettings {
  /// nil until the user has chosen.
  var language: AppLanguage? { didSet { store(language?.rawValue, .language) } }
  var historyEnabled: Bool { didSet { store(historyEnabled, .historyEnabled) } }
  var promiseSeen: Bool { didSet { store(promiseSeen, .promiseSeen) } }
  /// The explanation of the AI comes by itself once, with the first result.
  var aiSheetSeen: Bool { didSet { store(aiSheetSeen, .aiSheetSeen) } }

  /// The user has turned history off, and that is stored. Without a stored answer it is false: the
  /// settings can be lost, or look empty before the phone was first unlocked.
  var isHistoryTurnedOff: Bool {
    !historyEnabled && defaults.object(forKey: Key.historyEnabled.rawValue) != nil
  }

  private enum Key: String {
    case language, historyEnabled, promiseSeen, aiSheetSeen, settingsVersion
  }

  @ObservationIgnored private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
    language = defaults.string(forKey: Key.language.rawValue).flatMap(AppLanguage.init)
    historyEnabled = defaults.bool(forKey: Key.historyEnabled.rawValue)
    promiseSeen = defaults.bool(forKey: Key.promiseSeen.rawValue)
    aiSheetSeen = defaults.bool(forKey: Key.aiSheetSeen.rawValue)
  }

  private func store(_ value: Any?, _ key: Key) {
    defaults.set(value, forKey: key.rawValue)
    defaults.set(1, forKey: Key.settingsVersion.rawValue)
  }
}
