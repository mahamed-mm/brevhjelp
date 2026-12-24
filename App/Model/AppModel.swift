import Foundation
import Observation
import SafariServices
import SecureStore

/// Where the user is in the app, and every call that leads somewhere else. A call that makes no
/// sense where the user is does nothing, so a second tap on the same control is harmless.
///
/// The screens of a letter are not chosen here: they follow the step of `session`.
@MainActor @Observable final class AppModel {
  enum Stage: Equatable { case language, promise, main }

  private(set) var stage: Stage
  /// How often another first screen has come.
  private(set) var stageChanges = 0
  /// The letter in work, or its result. nil on every other screen.
  private(set) var session: ScanSession?
  private(set) var cameraStatus: CameraStatus
  /// The user has just allowed the camera in the Settings app. False again after the next tap.
  private(set) var cameraWasTurnedOn = false
  let settings: AppSettings
  let counters: UsageCounters
  /// The saved letters. It counts `saved`, `deletedOne` and `deletedAll` itself.
  let history: HistoryStore
  let l10n: LocalizationController

  /// The screens while there is no letter.
  private var screens: [Route] = []

  /// While the system asks whether the app may use the camera.
  private(set) var cameraRequest: Task<Void, Never>?

  /// While the letter in work is being saved.
  private(set) var saving: Task<Void, Never>?
  /// What the store called the letter in work.
  private var keptID: UUID?

  @ObservationIgnored private let dependencies: Dependencies
  @ObservationIgnored private let clearWebsiteData: @MainActor () -> Void
  /// The user went from Camera Denied to the Settings app and has not come back.
  @ObservationIgnored private var isInSettings = false
  @ObservationIgnored private var isResultCounted = false
  /// What was counted for the letter in work.
  @ObservationIgnored private var countedUses: Set<Use> = []
  /// This run began before the end of the first launch, or everything was deleted in it.
  @ObservationIgnored private var isFirstRun: Bool
  /// When the scanner opened first, in such a run.
  @ObservationIgnored private var firstScan: Date?

  /// `clearWebsiteData` is for tests. Cookies, local storage and cached files of the official pages
  /// that were open in the app: Safari keeps them for the app, outside its own folders.
  init(
    dependencies: Dependencies,
    clearWebsiteData: @escaping @MainActor () -> Void = {
      SFSafariViewController.DataStore.default.clearWebsiteData(completionHandler: nil)
    }
  ) {
    self.dependencies = dependencies
    self.clearWebsiteData = clearWebsiteData
    settings = AppSettings(defaults: dependencies.defaults)
    counters = UsageCounters(defaults: dependencies.defaults, now: dependencies.now)
    history = HistoryStore(
      directory: dependencies.historyDirectory, settings: settings, counters: counters,
      now: dependencies.now)
    l10n = LocalizationController(language: settings.language ?? .so)
    cameraStatus = dependencies.camera.status
    let first: Stage =
      settings.language == nil ? .language : settings.promiseSeen ? .main : .promise
    stage = first
    isFirstRun = first != .main
  }

  /// Once, when the app starts. The camera's and the system's leftovers go; one that cannot be
  /// deleted does not keep the user out.
  func launch() {
    try? ContainerPurge.purgeScratch(directories: dependencies.scratchDirectories)
    // The key together with history on: the user has gone on after a start that could not read the
    // key, and has agreed to keep what a deletion would take now (P183).
    if settings.historyEnabled {
      dependencies.defaults.removeObject(forKey: Self.deletionKey)
    } else if dependencies.defaults.bool(forKey: Self.deletionKey) {
      // Now, before a screen is drawn: nobody sees their old start screen, or taps on it.
      isDeletingEverything = true
      beginAgain()
      Task { await finishDeletion() }
      return
    }
    countStage()
    Task { await history.retryPending() }
  }

  /// Apple's scanner may leave photos of the letter there. Only where no photo is needed any more,
  /// so never for one page, and never in the background: the next scanner can open right after the
  /// call, and what it writes must stay.
  private func emptyWorkingFolders() {
    try? ContainerPurge.purgeScratch(directories: dependencies.letterDirectories)
  }

  private func enter(_ stage: Stage) {
    self.stage = stage
    stageChanges += 1
    countStage()
  }

  private func countStage() {
    switch stage {
    case .language: counters.addOnce(.languageSelect)
    case .promise: counters.addOnce(.privacyPromise)
    case .main: counters.addOnce(.cameraPrimer)
    }
  }

  // MARK: The first launch

  /// Applies at once, everywhere. Leads on to the promise, or from Settings back to Settings.
  func chooseLanguage(_ language: AppLanguage) {
    guard stage == .language || path.last == .language, !isDeletingEverything else { return }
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

  /// One screen back. False where the letter has no screen in the path.
  private func goBackInLetter() -> Bool {
    guard let session else { return false }
    switch session.step {
    case .review: session.backToPages()
    case .redaction: session.backToReview()
    // Processing has no Back of its own, but the system can take it away while it slides in.
    case .sending: session.stop()
    case .failed: session.backToLetter()
    case .finished: endSession()
    case .scanning, .pages, .reading, .unreadable: return false
    }
    return true
  }

  /// Each screen opens only from the one it belongs to.
  func open(_ route: Route) {
    guard session == nil, cameraRequest == nil, !isDeletingEverything else { return }
    let opens =
      switch (route, screens.last) {
      case (.settings, nil): stage == .main
      case (.history, nil): stage == .main && history.isOn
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

  /// From "Scan a letter" to the answer to the system's question, which stands over Camera Primer.
  var isAskingForCamera: Bool { cameraRequest != nil && session == nil && path.isEmpty }

  /// "Scan a letter": the scanner, the system's question first, or Camera Denied.
  func startScan() {
    guard stage == .main, session == nil, path.isEmpty, cameraRequest == nil,
      !isDeletingEverything
    else { return }
    cameraWasTurnedOn = false
    cameraStatus = dependencies.camera.status
    guard cameraStatus == .notDetermined else { return openScanner() }
    cameraRequest = Task {
      let isAllowed = await dependencies.camera.request()
      // Everything was deleted while the question was there.
      guard !Task.isCancelled else { return }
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
    countedUses = []
    counters.add(.scans)
    if isFirstRun && firstScan == nil { firstScan = dependencies.now() }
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
    if cameraStatus != .granted { cameraWasTurnedOn = false }
    if cameraStatus == .granted || isInSettings { back(from: .cameraDenied) }
    isInSettings = false
    Task { await history.retryPending() }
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

  /// "Start over" in the page prompt: all pages go, and the scanner opens.
  func startOver() {
    guard let session, session.step == .pages else { return }
    session.startOver()
    emptyWorkingFolders()
  }

  /// "No, scan again" and "Scan again": nothing of the old letter is left when the scanner opens.
  func scanAgain() {
    if session?.step == .review {
      countingRetake { $0.startOver() }
      emptyWorkingFolders()
    } else if session?.step == .finished {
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
    if settings.historyEnabled { saveLetter() }
  }

  /// To the start screen, and nothing of the letter is left. For Done, Close, and Cancel while
  /// the pages are read. A saved letter is not in work: Done leads back to the list there, with
  /// `back(from:)`.
  func endSession() {
    guard let session else { return }
    if session.step == .unreadable { counters.add(.unreadable) }
    // A read or a send that is still running holds the session, so it must be empty first.
    session.startOver()
    self.session = nil
    emptyWorkingFolders()
    // A save that is still running goes on, and is the store's.
    saving = nil
    keptID = nil
  }

  /// "Delete this" on the screen `route`, a result or a saved letter. Call it when the store has
  /// deleted the letter. Leads to the list, where it is gone.
  func letterDeleted(from route: Route) {
    guard path.last == route, route == .result || isSavedLetterOpen else { return }
    endSession()
    screens = [.history]
  }

  /// "Turn on history" in Settings. Nothing while everything is being deleted: `history.turnOn()`
  /// waits in the store's queue, so it would come behind the deletion (P181).
  func turnOnHistory() async {
    guard !isDeletingEverything else { return }
    await history.turnOn()
  }

  // MARK: Delete all data

  /// From the call, or from the start that goes on with it, until the deletion has ended. No letter
  /// begins and no screen opens then. While it is true a screen turns history on only through
  /// `turnOnHistory()`.
  private(set) var isDeletingEverything = false

  /// Stored from the call until `wipe()`, so that `launch()` goes on with a deletion that the end of
  /// the app cut short (P180).
  private static let deletionKey = "deletionAsked"

  /// Deletes all that the app has kept (architecture 4.5), and leads to Language Select as in a new
  /// app. When a letter cannot be deleted, `history.isOn` stays true and the app goes on trying.
  /// A second call while it runs does nothing.
  func deleteEverything() async {
    guard !isDeletingEverything else { return }
    isDeletingEverything = true
    // Before the key: with history on, `launch()` would not go on.
    settings.historyEnabled = false
    dependencies.defaults.set(true, forKey: Self.deletionKey)
    cameraRequest?.cancel()
    cameraRequest = nil
    endSession()
    await finishDeletion()
  }

  private func finishDeletion() async {
    let isHistoryGone = await history.turnOffAndDelete()
    wipe()
    // It stores "off" again before it tries again. Without that nobody would delete what is left
    // (P120), and the store would not know what `wipe()` has deleted.
    if !isHistoryGone, await history.turnOffAndDelete() { wipe() }
    beginAgain()
    isDeletingEverything = false
  }

  /// All that is stored, `deletionKey` too, and the settings in memory. These store each change, so
  /// what they are stored in goes once more at the end.
  private func wipe() {
    // The app does not wait, so nobody knows if it was cut short.
    clearWebsiteData()
    ContainerPurge.purgeEverything(
      historyDirectory: dependencies.historyDirectory,
      scratchDirectories: dependencies.scratchDirectories,
      defaultsDomain: dependencies.defaultsDomain)
    settings.language = nil
    settings.historyEnabled = false
    settings.promiseSeen = false
    settings.aiSheetSeen = false
    dependencies.defaults.removePersistentDomain(forName: dependencies.defaultsDomain)
  }

  /// The rest of the memory, as `init` makes it. Not with `enter(_:)`, which would store a count.
  private func beginAgain() {
    screens = []
    l10n.setLanguage(.so)
    cameraStatus = dependencies.camera.status
    cameraWasTurnedOn = false
    isInSettings = false
    isResultCounted = false
    countedUses = []
    firstScan = nil
    isFirstRun = true
    stage = .language
    stageChanges += 1
  }

  // MARK: The saved copy of the letter in work

  /// For "Delete this". Also while the letter waits for the phone to be unlocked, so it does not
  /// mean "saved": that is `savedRow`. nil again when the copy is gone, and when the letter ends.
  var savedID: UUID? { keptID.flatMap { history.isWaiting($0) ? $0 : savedRow?.id } }

  /// For the "Saved" line: the letter is on the disk.
  var savedRow: HistoryRow? { history.rows.first { $0.id == keptID } }

  /// For "Keep this letter": there is a result, and it is neither saved nor being saved. With
  /// history on that means that saving it has failed.
  var canKeepLetter: Bool { session?.result != nil && saving == nil && savedID == nil }

  /// "Keep this letter", when the user has agreed to turn history on. Returns when it is over;
  /// `savedID` says how it ended.
  func keepLetter() async {
    saveLetter(turningHistoryOn: true)
    await saving?.value
  }

  /// Does not wait for the disk.
  private func saveLetter(turningHistoryOn: Bool = false) {
    guard canKeepLetter, let session, let letter = session.letter, let result = session.result
    else { return }
    saving = Task { [weak session] in
      if turningHistoryOn {
        guard !isDeletingEverything else { return }
        await history.turnOn()
      }
      let id = await history.save(letter, result)
      // The letter may have ended, and another one begun.
      guard let session, session === self.session else { return }
      keptID = id
      saving = nil
    }
  }

  // MARK: What the user does with a result
  // prd.md section 6 measures these as shares of the results or of the screens. So each counts
  // once for a letter and screen, however often it is done, and never on a saved letter.

  private struct Use: Hashable {
    let counter: UsageCounters.Counter
    let step: ScanSession.Step
  }

  private func count(_ counter: UsageCounters.Counter, on step: ScanSession.Step) {
    guard session?.step == step else { return }
    if countedUses.insert(Use(counter: counter, step: step)).inserted { counters.add(counter) }
  }

  /// "Letter text" on a result. On Text Review it does not count.
  func letterTextOpened() { count(.letterTextViewed, on: .finished) }

  func explanationSwitched(to language: AppLanguage) {
    count(.switched(to: language), on: .finished)
  }

  /// A phone number or a link of the sender. Counts where the app is not sure or could not read.
  func contactTapped() {
    count(.contactTaps, on: .unreadable)
    if session?.result?.variant != .result { count(.contactTaps, on: .finished) }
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
