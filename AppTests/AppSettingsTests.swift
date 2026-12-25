import Foundation
import LetterPipeline
import Testing

@testable import Brevhjelp

@MainActor struct AppSettingsTests {
  private let test: TestDependencies

  init() throws { test = try TestDependencies() }

  @Test func defaultsAreSafe() {
    let settings = AppSettings(defaults: test.defaults)
    #expect(settings.language == nil)
    #expect(!settings.historyEnabled)
    #expect(!settings.promiseSeen)
    #expect(!settings.aiSheetSeen)
    #expect(AppModel(dependencies: test.dependencies()).l10n.language == .so)
    // Reading them stores nothing.
    #expect(test.stored.isEmpty)
  }

  @Test func settingsAreThereTheNextTime() {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .nb
    settings.historyEnabled = true
    settings.promiseSeen = true
    settings.aiSheetSeen = true

    let later = AppSettings(defaults: test.defaults)
    #expect(later.language == .nb)
    #expect(later.historyEnabled)
    #expect(later.promiseSeen)
    #expect(later.aiSheetSeen)
    #expect(AppModel(dependencies: test.dependencies()).l10n.language == .nb)

    settings.historyEnabled = false
    #expect(!AppSettings(defaults: test.defaults).historyEnabled)
  }

  /// A setting that is missing is not "off" (P120).
  @Test func historyIsTurnedOffOnlyWhenThatIsStored() {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    #expect(!settings.isHistoryTurnedOff)
    #expect(!AppSettings(defaults: test.defaults).isHistoryTurnedOff)
    settings.historyEnabled = true
    #expect(!settings.isHistoryTurnedOff)
    settings.historyEnabled = false
    #expect(settings.isHistoryTurnedOff)
    #expect(AppSettings(defaults: test.defaults).isHistoryTurnedOff)
  }

  /// A language this version does not have is no language: the user is asked.
  @Test func anUnknownLanguageIsNone() {
    test.defaults.set("xx", forKey: "language")
    #expect(AppSettings(defaults: test.defaults).language == nil)
  }

  /// The list of architecture 4.3, written out by hand.
  @Test func onlyKnownKeysAreWritten() {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .en
    settings.historyEnabled = true
    settings.promiseSeen = true
    settings.aiSheetSeen = true
    let counters = UsageCounters(defaults: test.defaults) { .now }
    for counter in UsageCounters.Counter.allCases { counters.add(counter) }
    counters.recordResult(LetterResult(alreadyGuarded: RunningExample.explanation))
    counters.recordFirstResult(seconds: 41.5)
    counters.recordAsked()

    let integers = [
      // Screens reached, and what the user did between them.
      "count.languageSelect", "count.privacyPromise", "count.cameraPrimer", "count.cameraAllowed",
      "count.cameraRefused", "count.settingsOpened", "count.scans", "count.results",
      "count.lowConfidenceResults",
      // Retakes, unreadable.
      "count.retakes", "count.unreadable",
      // The confidence, and the two rates of prd.md section 6 that need more than one field.
      "count.confidenceHigh", "count.confidenceMedium", "count.confidenceLow",
      "count.unsure", "count.deadlineMissing",
      // The letter type.
      "count.typeVedtak", "count.typeVarsel", "count.typeKrav", "count.typeInformasjon",
      "count.typeInnkalling", "count.typeAnnet",
      // The language the explanation was switched to.
      "count.switchedToSo", "count.switchedToNb", "count.switchedToEn",
      // The letter text, saving and deleting, the phone.
      "count.letterTextViewed", "count.saved", "count.deletedOne", "count.deletedAll",
      "count.contactTaps",
      // The understanding question.
      "count.understoodYes", "count.understoodPartly", "count.understoodNo",
    ]
    let known =
      integers + [
        "language", "historyEnabled", "promiseSeen", "aiSheetSeen", "settingsVersion",
        "firstResultSeconds", "understandingAskedAt",
      ]
    let stored = test.stored
    #expect(Set(stored.keys) == Set(known))
    for key in integers { #expect((stored[key] as? Int ?? 0) > 0, "\(key)") }
    for key in ["historyEnabled", "promiseSeen", "aiSheetSeen"] {
      #expect(stored[key] as? Bool == true, "\(key)")
    }
    #expect(stored["language"] as? String == "en")
    #expect(stored["settingsVersion"] as? Int == 1)
    #expect(stored["firstResultSeconds"] as? Double == 41.5)
    #expect(stored["understandingAskedAt"] is Date)
  }
}
