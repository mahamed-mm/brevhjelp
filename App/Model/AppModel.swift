import Foundation
import Observation
import SecureStore

/// Where the user is in the app, and every call that leads somewhere else. A call that makes no
/// sense where the user is does nothing, so a second tap on the same control is harmless.
///
/// The screens of a letter are not chosen here: they follow the step of `session`.
@MainActor @Observable final class AppModel {
  enum Stage: Equatable { case language, promise, main }

  private(set) var stage: Stage
  /// The letter in work, or its result. nil on every other screen.
  private(set) var session: ScanSession?
  private(set) var cameraStatus: CameraStatus
  /// The user has just allowed the camera in the Settings app. False again after the next tap.
  private(set) var cameraWasTurnedOn = false
  let settings: AppSettings
  let counters: UsageCounters
  let l10n: LocalizationController

  /// The screens while there is no letter.
  private var screens: [Route] = []

  @ObservationIgnored private let dependencies: Dependencies
  /// While the system asks whether the app may use the camera.
  @ObservationIgnored private(set) var cameraRequest: Task<Void, Never>?
  /// The user went from Camera Denied to the Settings app and has not come back.
  @ObservationIgnored private var isInSettings = false
  @ObservationIgnored private var isResultCounted = false
  /// The stages of the first launch that were counted. nil in every later one.
  @ObservationIgnored private var countedStages: Set<Stage>?
  /// When the scanner opened first, in the run of the first launch.
  @ObservationIgnored private var firstScan: Date?

  init(dependencies: Dependencies) {
    self.dependencies = dependencies
    settings = AppSettings(defaults: dependencies.defaults)
    counters = UsageCounters(defaults: dependencies.defaults, now: dependencies.now)
    l10n = LocalizationController(language: settings.language ?? .so)
    cameraStatus = dependencies.camera.status
    stage =
      settings.language == nil ? .language : settings.promiseSeen ? .main : .promise
    countedStages = stage == .main ? nil : []
  }

  /// Once, when the app starts. The camera's and the system's leftovers go; one that cannot be
  /// deleted does not keep the user out.
  func launch() {
    try? ContainerPurge.purgeScratch(directories: dependencies.scratchDirectories)
    enter(stage)
  }

  private func enter(_ stage: Stage) {
    self.stage = stage
    guard countedStages?.insert(stage).inserted == true else { return }
    switch stage {
    case .language: counters.add(.languageSelect)
    case .promise: counters.add(.privacyPromise)
    case .main: counters.add(.cameraPrimer)
    }
  }

  // MARK: The first launch

  /// Applies at once, everywhere. Leads on to the promise, or from Settings back to Settings.
  func chooseLanguage(_ language: AppLanguage) {
    guard stage == .language || path.last == .language else { return }
    settings.language = language
    l10n.setLanguage(language)
    if stage == .language { enter(.promise) } else { back(from: .language) }
  }

  func acceptPromise() {
    guard stage == .promise, path.isEmpty else { return }
    settings.promiseSeen = true
    enter(.main)
  }

  func backToLanguage() {
    guard stage == .promise, path.isEmpty else { return }
    enter(.language)
  }

  // MARK: The path

  /// The screens over the start screen of the stage. `NavigationStack` sets it when it has taken
  /// screens away; nothing else can be done by setting it.
  var path: [Route] {
    get { session?.step.screens ?? screens }
    set {
      guard newValue.count < path.count, path.starts(with: newValue) else { return }
      if session == nil {
        screens = newValue
      } else {
        while path.count > newValue.count, goBackInLetter() {}
      }
    }
  }

  /// The scanner, the page prompt, the wait for the text and Error Unreadable, all in one cover
  /// over Camera Primer.
  var showsScanner: Bool { session?.step.screens.isEmpty == true }

  /// False where only an answer or the user's Stop leads on.
  private func goBackInLetter() -> Bool {
    guard let session else { return false }
    switch session.step {
    case .review: session.backToPages()
    case .redaction: session.backToReview()
    case .finished: endSession()
    case .scanning, .pages, .reading, .unreadable, .sending, .failed: return false
    }
    return true
  }

  /// Each screen opens only from the one it belongs to.
  func open(_ route: Route) {
    guard session == nil, cameraRequest == nil else { return }
    let opens =
      switch (route, screens.last) {
      case (.settings, nil): stage == .main
      case (.history, nil): stage == .main && settings.historyEnabled
      case (.saved, .history): true
      case (.privacyPolicy, nil): stage == .promise
      case (.language, .settings), (.support, .settings), (.privacyPolicy, .settings),
        (.aiInfo, .settings), (.about, .settings):
        true
      default: false
      }
    guard opens else { return }
    cameraWasTurnedOn = false
    screens.append(route)
  }

  /// For the Back button of the screen `route`, and VoiceOver's scrub.
  func back(from route: Route) {
    guard path.last == route else { return }
    path.removeLast()
  }

  // MARK: The camera

  /// "Scan a letter": the scanner, the system's question first, or Camera Denied.
  func startScan() {
    guard stage == .main, session == nil, path.isEmpty, cameraRequest == nil else { return }
    cameraWasTurnedOn = false
    cameraStatus = dependencies.camera.status
    guard cameraStatus == .notDetermined else { return openScanner() }
    cameraRequest = Task {
      let isAllowed = await dependencies.camera.request()
      cameraRequest = nil
      counters.add(isAllowed ? .cameraAllowed : .cameraRefused)
      cameraStatus = isAllowed ? .granted : .denied
      openScanner()
    }
  }

  private func openScanner() {
    guard cameraStatus == .granted else {
      screens = [.cameraDenied]
      return
    }
    session = ScanSession(
      recognizer: dependencies.recognizer, explainer: dependencies.explainer,
      quality: dependencies.quality)
    isResultCounted = false
    counters.add(.scans)
    if countedStages != nil && firstScan == nil { firstScan = dependencies.now() }
  }

  /// Camera Denied has opened the Settings app.
  func settingsOpened() {
    guard path == [.cameraDenied] else { return }
    counters.add(.settingsOpened)
    isInSettings = true
  }

  /// Call it each time the app comes to the front. Camera Denied goes when the camera is on, and
  /// when the user comes back from the Settings app it had opened.
  func becameActive() {
    let before = cameraStatus
    cameraStatus = dependencies.camera.status
    if before == .denied && cameraStatus == .granted { cameraWasTurnedOn = true }
    if cameraStatus == .granted || isInSettings { back(from: .cameraDenied) }
    isInSettings = false
  }

  // MARK: The letter
  // Everything else on these screens is a call on `session` itself.

  /// Cancel in the scanner: to the pages there are, or to the start screen when there is none.
  func scannerCancelled() {
    guard let session else { return }
    if session.step == .scanning && session.pages.isEmpty {
      endSession()
    } else {
      session.scanned([])
    }
  }

  func retake(page: Int) {
    countingRetake { $0.retake(page: page) }
  }

  func retryUnreadable() {
    countingRetake { $0.retryUnreadable() }
  }

  /// "No, scan again" and "Scan again": nothing of the old letter is left when the scanner opens.
  func scanAgain() {
    if session?.step == .review {
      countingRetake { $0.startOver() }
    } else if session?.step == .finished || isSavedLetterOpen {
      endSession()
      startScan()
    }
  }

  private var isSavedLetterOpen: Bool {
    if case .saved = path.last { true } else { false }
  }

  /// Counts when `action` leads somewhere.
  private func countingRetake(_ action: (ScanSession) -> Void) {
    guard let session else { return }
    let step = session.step
    action(session)
    if session.step != step { counters.add(.retakes) }
  }

  /// "Send for explanation" and "Try again". Returns when the send is over.
  func send() async {
    guard let session else { return }
    await session.send()
    // Another call may have counted it already, or the letter is gone.
    guard session === self.session, let result = session.result, !isResultCounted else { return }
    isResultCounted = true
    counters.recordResult(result)
    if let firstScan {
      counters.recordFirstResult(seconds: dependencies.now().timeIntervalSince(firstScan))
    }
  }

  /// To the start screen, and nothing of the letter is left. For Done, Close, and Cancel while
  /// the pages are read; also on a saved letter.
  func endSession() {
    if let session {
      if session.step == .unreadable { counters.add(.unreadable) }
      // A read or a send that is still running holds the session, so it must be empty first.
      session.startOver()
    }
    session = nil
    screens = []
  }
}

extension ScanSession.Step {
  /// The screens of the letter over Camera Primer. None while the scan cover is there.
  fileprivate var screens: [Route] {
    switch self {
    case .scanning, .pages, .reading, .unreadable: []
    case .review: [.review]
    case .redaction: [.review, .redaction]
    case .sending, .failed: [.review, .redaction, .processing]
    case .finished: [.result]
    }
  }
}
