import Foundation
import LetterPipeline

/// How the app is used, as totals on this phone (prd.md section 6, architecture 4.3). They only
/// go up, and nothing sends them. No text, sender, letter date or amount, no list of events, and
/// no time but the one of the last question.
@MainActor final class UsageCounters {
  enum Counter: String, CaseIterable {
    // The first launch. Its three screens count once for this phone.
    case languageSelect, privacyPromise, cameraPrimer, cameraAllowed, cameraRefused
    /// "Open Settings" on Camera Denied.
    case settingsOpened
    /// The letters begun. "No, scan again" goes on with the same one.
    case scans
    case results, lowConfidenceResults
    /// "No, scan again", "Take again", and "Try again" after an unreadable page.
    case retakes
    /// The letters given up as unreadable.
    case unreadable
    case confidenceHigh, confidenceMedium, confidenceLow
    /// Low confidence, or a letter that needs a person's help.
    case unsure
    /// A type of letter that has a deadline, without one.
    case deadlineMissing
    case typeVedtak, typeVarsel, typeKrav, typeInformasjon, typeInnkalling, typeAnnet
    // The next five count at most once for each letter and screen. `AppModel` sees to that.
    // The language of the explanation, not of the app.
    case switchedToSo, switchedToNb, switchedToEn
    case letterTextViewed
    /// The phone number or the link, where the app is not sure or could not read.
    case contactTaps
    /// Counted by the store of saved letters, when it has done it.
    case saved, deletedOne, deletedAll
    case understoodYes, understoodPartly, understoodNo

    /// The language of the explanation was switched to this one.
    static func switched(to language: AppLanguage) -> Self {
      switch language {
      case .so: .switchedToSo
      case .nb: .switchedToNb
      case .en: .switchedToEn
      }
    }
  }

  private static let firstResultSeconds = "firstResultSeconds"
  private static let understandingAskedAt = "understandingAskedAt"

  private let defaults: UserDefaults
  private let now: () -> Date

  init(defaults: UserDefaults, now: @escaping () -> Date) {
    self.defaults = defaults
    self.now = now
  }

  func total(_ counter: Counter) -> Int { defaults.integer(forKey: Self.key(counter)) }

  func add(_ counter: Counter) {
    defaults.set(total(counter) + 1, forKey: Self.key(counter))
  }

  /// For what counts once on this phone.
  func addOnce(_ counter: Counter) {
    if total(counter) == 0 { add(counter) }
  }

  private static func key(_ counter: Counter) -> String { "count.\(counter.rawValue)" }

  // MARK: Results

  func recordResult(_ result: LetterResult) {
    add(result.variant == .result ? .results : .lowConfidenceResults)
    guard let explanation = result.explanation else { return }
    switch explanation.confidence {
    case .high: add(.confidenceHigh)
    case .medium: add(.confidenceMedium)
    case .low: add(.confidenceLow)
    }
    if explanation.confidence == .low || explanation.needsHumanHelp { add(.unsure) }
    switch explanation.letterType {
    case .vedtak: add(.typeVedtak)
    case .varsel: add(.typeVarsel)
    case .krav: add(.typeKrav)
    case .innkalling: add(.typeInnkalling)
    case .informasjon: add(.typeInformasjon)
    case .annet: add(.typeAnnet)
    }
    let hasDeadline = [.vedtak, .varsel, .krav, .innkalling].contains(explanation.letterType)
    if hasDeadline && explanation.deadline == nil { add(.deadlineMissing) }
  }

  /// Stored once.
  func recordFirstResult(seconds: Double) {
    guard defaults.object(forKey: Self.firstResultSeconds) == nil else { return }
    defaults.set(seconds, forKey: Self.firstResultSeconds)
  }

  // MARK: "Did this help you understand the letter?"

  /// Never asked, or a week ago or more.
  var shouldAskUnderstanding: Bool {
    guard let asked = defaults.object(forKey: Self.understandingAskedAt) as? Date else {
      return true
    }
    let week: TimeInterval = 7 * 24 * 60 * 60
    return now().timeIntervalSince(asked) >= week
  }

  /// Call it when the question is shown: one that gets no answer also waits a week.
  func recordAsked() { defaults.set(now(), forKey: Self.understandingAskedAt) }

  func recordAnswer(_ answer: UnderstandingPrompt.Answer) {
    recordAsked()
    switch answer {
    case .yes: add(.understoodYes)
    case .partly: add(.understoodPartly)
    case .no: add(.understoodNo)
    case .skip: break
    }
  }
}
