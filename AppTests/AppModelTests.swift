import Foundation
import LetterPipeline
import Testing

@testable import Brevhjelp

/// The time limit only ends a test that would wait for ever; nothing is concluded from time.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct AppModelTests {
  typealias Step = ScanSession.Step

  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }

  init() throws { driver = try ModelDriver() }

  // MARK: Launch and onboarding

  @Test func launchPurgesScratch() throws {
    let file = test.scratch.appending(path: "page.jpg")
    try Data("x".utf8).write(to: file)
    driver.model().launch()
    #expect(!FileManager.default.fileExists(atPath: file.path))
    #expect(FileManager.default.fileExists(atPath: test.scratch.path))
  }

  @Test func aFailedPurgeDoesNotStopTheLaunch() throws {
    try Data("x".utf8).write(to: test.scratch.appending(path: "page.jpg"))
    let writable = [FileAttributeKey.posixPermissions: 0o700]
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o500], ofItemAtPath: test.scratch.path)
    defer { try? FileManager.default.setAttributes(writable, ofItemAtPath: test.scratch.path) }
    let model = driver.readyModel()
    #expect(try FileManager.default.contentsOfDirectory(atPath: test.scratch.path).count == 1)
    model.startScan()
    #expect(model.session?.step == .scanning)
  }

  @Test func firstLaunchStages() {
    let first = driver.model()
    first.launch()
    #expect(first.stage == .language)
    first.chooseLanguage(.nb)
    #expect(first.stage == .promise)
    #expect(first.l10n.language == .nb)
    #expect(first.settings.language == .nb)
    #expect(!first.settings.promiseSeen)
    first.acceptPromise()
    #expect(first.stage == .main)
    #expect(first.path == [])

    let second = driver.model()
    second.launch()
    #expect(second.stage == .main)
    #expect(second.l10n.language == .nb)
  }

  /// Someone who stops at the promise is asked for it again, not for the language.
  @Test func aLaunchAfterTheLanguageAsksForThePromise() {
    driver.model().chooseLanguage(.en)
    let model = driver.model()
    #expect(model.stage == .promise)
    #expect(model.l10n.language == .en)
  }

  @Test func thePromiseHasAWayBackAndThePolicy() {
    let model = driver.model()
    model.open(.privacyPolicy)
    #expect(model.path == [])
    model.chooseLanguage(.so)

    model.open(.privacyPolicy)
    model.open(.privacyPolicy)
    #expect(model.path == [.privacyPolicy])
    model.backToLanguage()
    #expect(model.stage == .promise)
    model.back(from: .privacyPolicy)
    #expect(model.path == [])
    #expect(model.stage == .promise)

    model.backToLanguage()
    #expect(model.stage == .language)
    model.chooseLanguage(.en)
    #expect(model.stage == .promise)
    #expect(model.l10n.language == .en)
  }

  @Test func nothingOpensBeforeThePromise() {
    let model = driver.model()
    model.acceptPromise()
    #expect(model.stage == .language)
    #expect(!model.settings.promiseSeen)
    for stage in [AppModel.Stage.language, .promise] {
      #expect(model.stage == stage)
      model.startScan()
      model.open(.settings)
      #expect(model.session == nil)
      #expect(model.path == [])
      model.chooseLanguage(.so)
    }
  }

  // MARK: The screens without a letter

  @Test(arguments: [Route.language, .support, .privacyPolicy, .aiInfo, .about])
  func everyPageOfSettingsOpensOnceAndGoesBack(page: Route) {
    let model = driver.readyModel()
    model.open(page)
    #expect(model.path == [])
    model.open(.settings)
    model.open(.settings)
    #expect(model.path == [.settings])
    model.open(page)
    model.open(page)
    #expect(model.path == [.settings, page])
    model.back(from: page)
    model.back(from: page)
    #expect(model.path == [.settings])
    model.back(from: .settings)
    #expect(model.path == [])
  }

  @Test func savedLettersOpenOnlyWithHistoryOn() {
    let model = driver.readyModel()
    let (first, second) = (UUID(), UUID())
    model.open(.history)
    #expect(model.path == [])
    model.settings.historyEnabled = true
    model.open(.saved(first))
    #expect(model.path == [])
    model.open(.history)
    model.open(.saved(first))
    model.open(.saved(second))
    #expect(model.path == [.history, .saved(first)])
    model.back(from: .saved(first))
    #expect(model.path == [.history])
    model.open(.saved(second))
    model.endSession()
    #expect(model.path == [])
  }

  @Test func theLanguageFromSettingsAppliesAtOnceAndGoesBack() {
    let model = driver.readyModel()
    model.chooseLanguage(.en)
    #expect(model.l10n.language == .so)
    model.open(.settings)
    model.open(.language)
    model.chooseLanguage(.en)
    #expect(model.l10n.language == .en)
    #expect(model.settings.language == .en)
    #expect(model.path == [.settings])
    #expect(model.stage == .main)
  }

  /// A screen of a letter comes from the letter's step alone.
  @Test(arguments: [Route.review, .redaction, .processing, .result, .cameraDenied])
  func noScreenOfALetterOpensByItself(route: Route) {
    let model = driver.readyModel()
    model.open(route)
    #expect(model.path == [])
    model.path = [route]
    #expect(model.path == [])
  }

  // MARK: The camera

  @Test func aSecondTapOpensNoSecondScanner() throws {
    let model = driver.readyModel()
    #expect(!model.showsScanner)
    model.startScan()
    let session = try #require(model.session)
    #expect(model.showsScanner)
    #expect(model.path == [])
    model.startScan()
    #expect(model.session === session)
    model.open(.settings)
    #expect(model.path == [])
    #expect(model.counters.total(.scans) == 1)
  }

  @Test(arguments: [true, false])
  func theFirstScanAsksOnceForTheCamera(isAllowed: Bool) async {
    test.camera.status = .notDetermined
    test.camera.isAllowedWhenAsked = isAllowed
    let model = driver.readyModel()
    #expect(model.cameraStatus == .notDetermined)
    model.startScan()
    let request = model.cameraRequest
    // The taps before the question is on the screen.
    model.startScan()
    model.open(.settings)
    await request?.value
    await model.cameraRequest?.value
    #expect(test.camera.questions == 1)
    #expect(model.cameraStatus == (isAllowed ? .granted : .denied))
    #expect((model.session != nil) == isAllowed)
    #expect(model.path == (isAllowed ? [] : [.cameraDenied]))
    #expect(model.counters.total(.cameraAllowed) == (isAllowed ? 1 : 0))
    #expect(model.counters.total(.cameraRefused) == (isAllowed ? 0 : 1))
    #expect(model.counters.total(.scans) == (isAllowed ? 1 : 0))
    // The app becomes active when the system's question goes. That is no return from Settings.
    model.becameActive()
    #expect(model.path == (isAllowed ? [] : [.cameraDenied]))
    #expect(!model.cameraWasTurnedOn)
  }

  @Test func aDeniedCameraShowsTheWayToSettings() {
    test.camera.status = .denied
    let model = driver.readyModel()
    model.startScan()
    model.startScan()
    #expect(model.path == [.cameraDenied])
    #expect(model.session == nil)
    #expect(test.camera.questions == 0)
    model.back(from: .cameraDenied)
    #expect(model.path == [])
  }

  @Test func backFromSettingsWithTheCameraOn() {
    test.camera.status = .denied
    let model = driver.readyModel()
    model.startScan()
    model.settingsOpened()
    test.camera.status = .granted
    model.becameActive()
    #expect(model.path == [])
    #expect(model.cameraStatus == .granted)
    #expect(model.cameraWasTurnedOn)
    #expect(model.session == nil)
    #expect(model.counters.total(.settingsOpened) == 1)
    // Shown until the next tap.
    model.becameActive()
    #expect(model.cameraWasTurnedOn)
    model.startScan()
    #expect(!model.cameraWasTurnedOn)
    #expect(model.session != nil)
  }

  @Test func backFromSettingsWithoutTheCamera() {
    test.camera.status = .denied
    let model = driver.readyModel()
    model.startScan()
    // A phone call, or Settings opened by hand: the steps stay.
    model.becameActive()
    #expect(model.path == [.cameraDenied])
    model.settingsOpened()
    model.becameActive()
    #expect(model.path == [])
    #expect(!model.cameraWasTurnedOn)
    model.startScan()
    model.becameActive()
    #expect(model.path == [.cameraDenied])
  }

  @Test func theCameraTurnedOnByHandAlsoLeadsBack() {
    test.camera.status = .denied
    let model = driver.readyModel()
    model.startScan()
    test.camera.status = .granted
    model.becameActive()
    #expect(model.path == [])
    #expect(model.cameraWasTurnedOn)
    model.open(.settings)
    #expect(!model.cameraWasTurnedOn)
    // Any other screen stays where it is.
    model.becameActive()
    #expect(model.path == [.settings])
  }

  // MARK: The path and the step

  /// The screens of each step, written out by hand. Where there are none, the scan cover is over
  /// Camera Primer.
  private static let screens: [Step: [Route]] = [
    .scanning: [], .pages: [], .reading: [], .unreadable: [],
    .review: [.review], .redaction: [.review, .redaction],
    .sending: [.review, .redaction, .processing], .failed: [.review, .redaction, .processing],
    .finished: [.result],
  ]

  @Test(arguments: Step.all)
  func thePathFollowsTheStep(step: Step) async throws {
    let model = try await driver.model(in: step)
    let screens = try #require(Self.screens[step])
    #expect(model.path == screens)
    #expect(model.showsScanner == screens.isEmpty)
    driver.answerAll()
  }

  /// The step that follows when the last screen of `step` goes, by the button, the swipe or the
  /// scrub. nil is no letter at all; a step without a way back stays.
  private static func back(from step: Step) -> Step? {
    switch step {
    case .review: .pages
    case .redaction: .review
    case .finished: nil
    default: step
    }
  }

  @Test(arguments: Step.all)
  func aPathThatLosesItsLastScreen(step: Step) async throws {
    let model = try await driver.model(in: step)
    let session = model.session
    let before = model.path
    model.path = Array(before.dropLast())
    let expected = Self.back(from: step)
    #expect(model.session?.step == expected)
    #expect(model.path == expected.flatMap { Self.screens[$0] } ?? [])
    #expect(model.showsScanner == expected.map { Self.screens[$0] == [] } ?? false)
    // Back never drops a letter that is still in work.
    if expected != nil {
      #expect(model.session === session)
      #expect(model.session?.pages.isEmpty == (step == .scanning))
    }
    driver.answerAll()
  }

  /// The same by the screen's own Back, and a second tap on it changes nothing.
  @Test(arguments: Step.all)
  func backFromTheLastScreen(step: Step) async throws {
    let model = try await driver.model(in: step)
    guard let screen = model.path.last else { return driver.answerAll() }
    model.back(from: screen)
    let expected = Self.back(from: step)
    #expect(model.session?.step == expected)
    if expected != step {
      model.back(from: screen)
      #expect(model.session?.step == expected)
    }
    driver.answerAll()
  }

  /// `NavigationStack` can take several screens away at once.
  @Test func severalScreensGoAtOnce() async throws {
    let model = try await driver.model(in: .redaction)
    model.path = []
    #expect(model.session?.step == .pages)
    #expect(model.session?.letter == nil)
    #expect(model.session?.document == nil)
  }

  @Test(arguments: Step.all)
  func noOtherPathIsTaken(step: Step) async throws {
    let model = try await driver.model(in: step)
    let before = model.path
    for path in [[.settings], before + [.result], [.result, .review, .review, .review], before] {
      model.path = path
      #expect(model.path == before)
      #expect(model.session?.step == step)
    }
    driver.answerAll()
  }

  // MARK: Letting go of a letter

  @Test(arguments: Step.all)
  func doneClearsLetterData(step: Step) async throws {
    let model = try await driver.model(in: step)
    let session = try #require(model.session)
    model.endSession()
    #expect(model.session == nil)
    #expect(model.path == [])
    #expect(!model.showsScanner)
    // Whoever still holds the session finds nothing in it.
    #expect(session.pages.isEmpty)
    #expect(session.document == nil)
    #expect(session.readBack == nil)
    #expect(session.letter == nil)
    #expect(session.result == nil)
    model.endSession()
    #expect(model.path == [])
    driver.answerAll()
  }

  @Test func aRunningReadHoldsNoLetterAfterwards() async throws {
    let model = driver.readyModel()
    model.startScan()
    let session = try #require(model.session)
    session.scanned([driver.page()])
    let reading = Task { await session.read() }
    let call = try await driver.recognizer.calls.next()
    model.endSession()
    model.startScan()
    call.answer(.success(try driver.document(ModelDriver.letter)))
    await reading.value
    #expect(driver.recognizer.calls.cancelled == 1)
    #expect(session.pages.isEmpty)
    #expect(session.document == nil)
    #expect(session.step == .scanning)
    #expect(model.session?.step == .scanning)
    #expect(model.session?.pages.isEmpty == true)
  }

  @Test func aRunningSendHoldsNoLetterAfterwards() async throws {
    let model = try await driver.model(in: .redaction)
    let session = try #require(model.session)
    let sending = Task { await model.send() }
    let call = try await driver.explainer.calls.next()
    model.endSession()
    call.answer(.success(ModelDriver.result))
    await sending.value
    #expect(driver.explainer.calls.cancelled == 1)
    #expect(session.letter == nil)
    #expect(session.result == nil)
    #expect(model.session == nil)
    #expect(model.path == [])
    #expect(model.counters.total(.results) == 0)
  }

  /// Nothing else keeps the pages or the text either.
  @Test func theSessionGoes() async throws {
    let model = try await driver.model(in: .finished)
    weak var session = model.session
    #expect(session != nil)
    model.endSession()
    #expect(session == nil)
  }

  // MARK: Scanning

  @Test func cancelWithoutAPageGoesToTheStart() {
    let model = driver.readyModel()
    model.startScan()
    model.scannerCancelled()
    #expect(model.session == nil)
    #expect(model.path == [])
    model.scannerCancelled()
    #expect(model.session == nil)
  }

  @Test func cancelWithPagesKeepsThem() async throws {
    let model = try await driver.model(in: .pages)
    model.scannerCancelled()
    #expect(model.session?.step == .pages)
    model.retake(page: 1)
    #expect(model.session?.step == .scanning)
    model.scannerCancelled()
    #expect(model.session?.step == .pages)
    #expect(model.session?.pages.count == 1)
  }

  /// A Cancel that comes late, after the camera has failed, does not close the explanation.
  @Test func cancelAfterAFailureChangesNothing() {
    let model = driver.readyModel()
    model.startScan()
    model.session?.scannerFailed()
    model.scannerCancelled()
    #expect(model.session?.step == .unreadable)
  }

  @Test func scanAgainFromTheReviewDropsTheLetter() async throws {
    let model = try await driver.model(in: .review)
    let session = model.session
    model.scanAgain()
    #expect(model.session === session)
    #expect(model.session?.step == .scanning)
    #expect(model.session?.pages.isEmpty == true)
    #expect(model.showsScanner)
    model.scanAgain()
    #expect(model.counters.total(.retakes) == 1)
    #expect(model.counters.total(.scans) == 1)
  }

  @Test func scanAgainFromAResultStartsANewLetter() async throws {
    let model = try await driver.model(in: .finished)
    let old = model.session
    model.scanAgain()
    #expect(model.session !== old)
    #expect(old?.result == nil)
    #expect(model.session?.step == .scanning)
    #expect(model.path == [])
    model.scanAgain()
    #expect(model.counters.total(.scans) == 2)
    #expect(model.counters.total(.retakes) == 0)
  }

  @Test func scanAgainFromASavedLetter() {
    let model = driver.readyModel()
    model.settings.historyEnabled = true
    model.scanAgain()
    model.open(.history)
    model.scanAgain()
    #expect(model.session == nil)
    model.open(.saved(UUID()))
    model.scanAgain()
    #expect(model.session?.step == .scanning)
    #expect(model.path == [])
  }

  @Test(arguments: Step.all.filter { $0 != .review && $0 != .finished })
  func scanAgainDoesNothingElsewhere(step: Step) async throws {
    let model = try await driver.model(in: step)
    let session = model.session
    model.scanAgain()
    #expect(model.session === session)
    #expect(model.session?.step == step)
    driver.answerAll()
  }

  // MARK: What is counted

  @Test func onboardingIsCountedOnce() {
    let first = driver.model()
    first.launch()
    #expect(totals(first) == [.languageSelect: 1])
    first.chooseLanguage(.so)
    first.backToLanguage()
    first.chooseLanguage(.so)
    #expect(totals(first) == [.languageSelect: 1, .privacyPromise: 1])
    first.acceptPromise()
    first.acceptPromise()
    let reached: [UsageCounters.Counter: Int] = [
      .languageSelect: 1, .privacyPromise: 1, .cameraPrimer: 1,
    ]
    #expect(totals(first) == reached)
    let second = driver.model()
    second.launch()
    second.open(.settings)
    second.open(.language)
    second.chooseLanguage(.nb)
    #expect(totals(second) == reached)
  }

  @Test func aRetakeIsCountedWhereTheUserTakesAPhotoAgain() async throws {
    let model = try await driver.model(in: .pages)
    model.retake(page: 7)
    #expect(model.counters.total(.retakes) == 0)
    model.retake(page: 1)
    model.retake(page: 1)
    #expect(model.counters.total(.retakes) == 1)

    let unreadable = try await driver.model(in: .unreadable)
    unreadable.retryUnreadable()
    unreadable.retryUnreadable()
    #expect(unreadable.counters.total(.retakes) == 2)
    #expect(unreadable.session?.step == .scanning)
    // It did not end there.
    unreadable.endSession()
    #expect(unreadable.counters.total(.unreadable) == 0)
  }

  @Test func aLetterThatEndsUnreadableIsCounted() async throws {
    let model = try await driver.model(in: .unreadable)
    model.endSession()
    model.endSession()
    #expect(model.counters.total(.unreadable) == 1)
  }

  @Test func aResultIsCountedOnce() async throws {
    let model = try await driver.model(in: .redaction)
    let stopped = Task { await model.send() }
    let first = try await driver.explainer.calls.next()
    model.session?.stop()
    let sending = Task { await model.send() }
    try await driver.explainer.calls.next().answer(.success(ModelDriver.result))
    await sending.value
    // The stopped one ends when there is a result already.
    first.answer(.success(ModelDriver.result))
    await stopped.value
    #expect(model.session?.step == .finished)
    #expect(model.counters.total(.results) == 1)
    #expect(model.counters.total(.typeVedtak) == 1)
    #expect(model.counters.total(.confidenceHigh) == 1)
  }

  @Test func aFailureIsNoResult() async throws {
    let model = try await driver.model(in: .failed)
    #expect(totals(model) == [.scans: 1])
  }

  /// From the first time the scanner opens to the first answer, in the run of the first launch.
  @Test func theFirstResultIsTimedInTheFirstRun() async throws {
    let model = driver.model()
    model.launch()
    model.chooseLanguage(.so)
    test.now += 1000
    model.acceptPromise()
    model.startScan()
    test.now += 20
    model.scannerCancelled()
    model.startScan()
    try await driver.advance(model, to: .redaction)
    test.now += 30
    try await driver.send(model, answer: .success(LetterResult(alreadyGuarded: nil)))
    #expect(test.stored["firstResultSeconds"] as? Double == 50)
    model.scanAgain()
    test.now += 5
    try await driver.advance(model, to: .finished)
    #expect(test.stored["firstResultSeconds"] as? Double == 50)
  }

  @Test func aLaterRunIsNotTimed() async throws {
    _ = try await driver.model(in: .finished)
    #expect(test.stored["firstResultSeconds"] == nil)
  }

  // MARK: Helpers

  /// Every counter that is not zero.
  private func totals(_ model: AppModel) -> [UsageCounters.Counter: Int] {
    UsageCounters.Counter.allCases.reduce(into: [:]) { totals, counter in
      let total = model.counters.total(counter)
      if total > 0 { totals[counter] = total }
    }
  }
}
