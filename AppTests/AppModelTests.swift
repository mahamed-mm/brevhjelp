import ExplainClient
import Foundation
import LetterPipeline
import LetterSchema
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

  /// The lock on a first screen that has just come in hangs on this number.
  @Test func everyChangeOfTheFirstScreenHasANumber() {
    let model = driver.model()
    model.launch()
    #expect(model.stageChanges == 0)
    model.acceptPromise()
    #expect(model.stageChanges == 0)
    model.chooseLanguage(.so)
    #expect(model.stageChanges == 1)
    model.backToLanguage()
    #expect(model.stageChanges == 2)
    model.chooseLanguage(.so)
    model.open(.privacyPolicy)
    model.back(from: .privacyPolicy)
    #expect(model.stageChanges == 3)
    model.acceptPromise()
    #expect(model.stageChanges == 4)
    model.open(.settings)
    model.open(.language)
    model.chooseLanguage(.en)
    #expect(model.stageChanges == 4)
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
    // There is no letter in work that could end. Done is a way back too.
    model.endSession()
    #expect(model.path == [.history, .saved(second)])
    model.back(from: .saved(second))
    #expect(model.path == [.history])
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

  /// The privacy cover stays away while this is true.
  @Test(arguments: [true, false])
  func theCameraQuestionLastsUntilItsAnswer(isAllowed: Bool) async throws {
    let camera = HeldCamera()
    let model = driver.readyModel(camera: camera)
    #expect(!model.isAskingForCamera)
    model.open(.settings)
    model.startScan()
    #expect(!model.isAskingForCamera)
    model.back(from: .settings)
    model.startScan()
    #expect(model.isAskingForCamera)
    let request = model.cameraRequest
    let call = try await camera.calls.next()
    #expect(model.isAskingForCamera)
    #expect(model.session == nil)
    #expect(model.path == [])
    call.answer(isAllowed)
    await request?.value
    #expect(!model.isAskingForCamera)
  }

  /// The cover in the views has to hear of the question, also when nothing else has changed.
  @Test func theCameraQuestionTellsTheViews() async throws {
    let camera = HeldCamera()
    let model = driver.readyModel(camera: camera)
    await confirmation { told in
      withObservationTracking {
        #expect(!model.isAskingForCamera)
      } onChange: {
        told()
      }
      model.startScan()
    }
    let request = model.cameraRequest
    try await camera.calls.next().answer(false)
    await request?.value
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
  /// scrub. nil is no letter at all; a step without a screen stays.
  private static func back(from step: Step) -> Step? {
    switch step {
    case .review: .pages
    case .redaction: .review
    case .sending, .failed: .redaction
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
  @Test(arguments: [Step.redaction, .sending, .failed])
  func severalScreensGoAtOnce(step: Step) async throws {
    let model = try await driver.model(in: step)
    model.path = []
    #expect(model.session?.step == .pages)
    #expect(model.session?.letter == nil)
    #expect(model.session?.document == nil)
    driver.answerAll()
  }

  /// The system took Processing away while the letter was being sent. That is a stop: an answer
  /// that still comes shows nothing and counts nothing.
  @Test func aSendWhoseScreenIsGoneIsStopped() async throws {
    let model = try await driver.model(in: .redaction)
    let sending = Task { await model.send() }
    let call = try await driver.explainer.calls.next()
    model.path = [.review, .redaction]
    call.answer(.success(ModelDriver.result))
    await sending.value
    #expect(driver.explainer.calls.cancelled == 1)
    #expect(model.session?.step == .redaction)
    #expect(model.session?.result == nil)
    #expect(model.path == [.review, .redaction])
    #expect(model.counters.total(.results) == 0)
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

  /// "Delete this", when the saved copy is gone: to the list, from both screens that have it.
  @Test func aDeletedLetterLeadsToTheList() async throws {
    let model = try await driver.model(in: .finished)
    model.settings.historyEnabled = true
    let session = model.session
    model.letterDeleted(from: .saved(UUID()))
    #expect(model.path == [.result])
    model.letterDeleted(from: .result)
    #expect(model.path == [.history])
    #expect(model.session == nil)
    #expect(session?.result == nil)
    #expect(session?.letter == nil)

    let (first, second) = (UUID(), UUID())
    model.open(.saved(first))
    // Late, or a second time: what is on the screen now is something else.
    model.letterDeleted(from: .result)
    model.letterDeleted(from: .saved(second))
    model.letterDeleted(from: .history)
    #expect(model.path == [.history, .saved(first)])
    model.letterDeleted(from: .saved(first))
    model.letterDeleted(from: .saved(first))
    #expect(model.path == [.history])
    model.letterDeleted(from: .history)
    #expect(model.path == [.history])
  }

  @Test(arguments: Step.all.filter { $0 != .finished })
  func onlyALetterWithAResultCanBeDeleted(step: Step) async throws {
    let model = try await driver.model(in: step)
    let path = model.path
    for route in path + [.result] { model.letterDeleted(from: route) }
    #expect(model.session?.step == step)
    #expect(model.path == path)
    driver.answerAll()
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

  @Test func scanAgainDoesNothingWithoutALetter() {
    let model = driver.readyModel()
    model.settings.historyEnabled = true
    for route in [nil, Route.history, .saved(UUID())] {
      if let route { model.open(route) }
      let path = model.path
      model.scanAgain()
      #expect(model.session == nil)
      #expect(model.path == path)
    }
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

  // MARK: What Apple's scanner may have left

  private func plantPhoto() throws {
    try Data("x".utf8).write(to: test.scratch.appending(path: "photo.jpg"))
  }

  private var isPhotoThere: Bool {
    FileManager.default.fileExists(atPath: test.scratch.appending(path: "photo.jpg").path)
  }

  @Test(arguments: Step.all)
  func theEndOfALetterEmptiesTheWorkingFolders(step: Step) async throws {
    let model = try await driver.model(in: step)
    try plantPhoto()
    model.endSession()
    // At once: "Scan a letter" can be the next tap.
    #expect(!isPhotoThere)
    #expect(FileManager.default.fileExists(atPath: test.scratch.path))
    driver.answerAll()
  }

  /// The rest of Caches is the system's, and the next letter is read with it.
  @Test func onlyTheScansGoFromCachesWithALetter() async throws {
    let model = try await driver.model(in: .finished)
    try FileManager.default.createDirectory(at: test.scans, withIntermediateDirectories: true)
    let scan = test.scans.appending(path: "scan.jpg")
    let other = test.caches.appending(path: "other")
    for file in [scan, other] { try Data("x".utf8).write(to: file) }
    model.endSession()
    #expect(!FileManager.default.fileExists(atPath: scan.path))
    #expect(FileManager.default.fileExists(atPath: test.scans.path))
    #expect(FileManager.default.fileExists(atPath: other.path))
    driver.model().launch()
    #expect(!FileManager.default.fileExists(atPath: other.path))
  }

  /// No view has seen the new step when the call returns, so no scanner is open yet.
  @Test(arguments: [Step.pages, .review, .finished])
  func aNewScannerFindsEmptyWorkingFolders(step: Step) async throws {
    let model = try await driver.model(in: step)
    try plantPhoto()
    if step == .pages { model.startOver() } else { model.scanAgain() }
    #expect(!isPhotoThere)
    #expect(model.session?.step == .scanning)
    #expect(model.session?.pages.isEmpty == true)
    #expect(model.counters.total(.retakes) == (step == .review ? 1 : 0))
    // What the new scanner writes stays.
    try plantPhoto()
    for _ in 0..<100 { await Task.yield() }
    #expect(isPhotoThere)
  }

  @Test(arguments: Step.all.filter { $0 != .pages })
  func startOverDoesNothingElsewhere(step: Step) async throws {
    let model = try await driver.model(in: step)
    try plantPhoto()
    model.startOver()
    #expect(model.session?.step == step)
    #expect(isPhotoThere)
    driver.answerAll()
  }

  /// The letter goes on, so Apple's files of its pages may still be needed.
  @Test func aPhotoOfALetterInWorkStays() async throws {
    let model = try await driver.model(in: .pages)
    try plantPhoto()
    let session = try #require(model.session)
    // Added, taken again, removed, and a scanner that is closed without a photo.
    session.scanned([driver.page()])
    #expect(session.pages.count == 2)
    #expect(isPhotoThere)
    model.retake(page: 2)
    #expect(session.step == .scanning)
    #expect(isPhotoThere)
    model.scannerCancelled()
    #expect(session.step == .pages)
    #expect(isPhotoThere)
    session.remove(page: 2)
    #expect(session.pages.count == 1)
    #expect(isPhotoThere)

    let unreadable = try await driver.model(in: .unreadable)
    // `driver.model(in:)` is a new start, which empties the folders.
    try plantPhoto()
    unreadable.retryUnreadable()
    #expect(unreadable.session?.step == .scanning)
    #expect(unreadable.session?.pages.count == 1)
    #expect(isPhotoThere)
  }

  /// Also one that is still being written when the user taps Done.
  @Test func aSavedLetterStaysWhenItEnds() async throws {
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = try await driver.model(in: .redaction)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    try await driver.send(model, answer: .success(ModelDriver.result))
    let saving = try #require(model.saving)
    await disk.settle()
    try plantPhoto()
    model.endSession()
    #expect(!isPhotoThere)
    disk.release()
    await saving.value
    // Returns when all that was asked of the store before is done.
    _ = await model.history.load(UUID())
    #expect(model.history.rows.count == 1)
    #expect(try SavedFiles(folder: test.history).records() == Set(model.history.rows.map(\.id)))
  }

  // MARK: What is counted

  /// Also by someone who leaves the app in the middle and begins again.
  @Test func onboardingIsCountedOnceForThePhone() {
    for _ in 1...2 {
      let model = driver.model()
      model.launch()
      #expect(totals(model) == [.languageSelect: 1])
    }
    let first = driver.model()
    first.launch()
    first.chooseLanguage(.so)
    first.backToLanguage()
    first.chooseLanguage(.so)
    #expect(totals(first) == [.languageSelect: 1, .privacyPromise: 1])
    let second = driver.model()
    second.launch()
    #expect(second.stage == .promise)
    #expect(totals(second) == [.languageSelect: 1, .privacyPromise: 1])
    second.acceptPromise()
    second.acceptPromise()
    let reached: [UsageCounters.Counter: Int] = [
      .languageSelect: 1, .privacyPromise: 1, .cameraPrimer: 1,
    ]
    #expect(totals(second) == reached)
    let third = driver.model()
    third.launch()
    third.open(.settings)
    third.open(.language)
    third.chooseLanguage(.nb)
    #expect(totals(third) == reached)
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

  /// What prd.md section 6 measures as a share of the results or of the screens.
  private static func use(_ model: AppModel) {
    for _ in 1...3 {
      model.letterTextOpened()
      model.contactTapped()
      for language in [AppLanguage.nb, .so, .nb, .en] { model.explanationSwitched(to: language) }
    }
  }

  private static let uses: [UsageCounters.Counter] = [
    .letterTextViewed, .contactTaps, .switchedToSo, .switchedToNb, .switchedToEn,
  ]

  /// A phone number or a link on an ordinary result is not a way out of a doubt.
  @Test(
    arguments: [
      (RunningExample.explanation, [1, 0, 1, 1, 1]),
      (RunningExample.with { $0.confidence = .low }, [1, 1, 1, 1, 1]),
      (nil, [1, 1, 1, 1, 1]),
    ] as [(LetterExplanation?, [Int])])
  func aUseIsCountedOnceForALetter(explanation: LetterExplanation?, counts: [Int]) async throws {
    let model = try await driver.model(in: .redaction)
    let answer = Result<LetterResult, ExplainFailure>.success(
      LetterResult(alreadyGuarded: explanation))
    try await driver.send(model, answer: answer)
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == counts)
    // The next letter counts for itself.
    model.scanAgain()
    try await driver.advance(model, to: .redaction)
    try await driver.send(model, answer: answer)
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == counts.map { $0 * 2 })
  }

  /// The same letter on two screens: Error Unreadable, twice, and then a result.
  @Test func aContactTapIsCountedForEachScreen() async throws {
    let model = try await driver.model(in: .unreadable)
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == [0, 1, 0, 0, 0])
    model.retryUnreadable()
    try await driver.advance(model, to: .unreadable)
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == [0, 1, 0, 0, 0])
    model.retryUnreadable()
    try await driver.advance(model, to: .redaction)
    try await driver.send(model, answer: .success(LetterResult(alreadyGuarded: nil)))
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == [1, 2, 1, 1, 1])
  }

  @Test(arguments: Step.all.filter { $0 != .unreadable && $0 != .finished })
  func noUseIsCountedBeforeTheResult(step: Step) async throws {
    let model = try await driver.model(in: step)
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == [0, 0, 0, 0, 0])
    driver.answerAll()
  }

  @Test func noUseOfASavedLetterIsCounted() {
    let model = driver.readyModel()
    model.settings.historyEnabled = true
    Self.use(model)
    model.open(.history)
    Self.use(model)
    model.open(.saved(UUID()))
    Self.use(model)
    #expect(Self.uses.map(model.counters.total) == [0, 0, 0, 0, 0])
  }

  @Test func aFailureIsNoResult() async throws {
    let model = try await driver.model(in: .failed)
    #expect(totals(model) == [.cameraPrimer: 1, .scans: 1])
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
