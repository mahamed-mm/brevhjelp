import Foundation
import LetterPipeline
import Observation
import Security
import Testing

@testable import Brevhjelp

/// "Delete all data": the seven steps of architecture 4.5, and what can come in between.
///
/// The time limit only ends a test that would wait for ever; nothing is concluded from time.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct DeleteEverythingTests {
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"
  /// What `AppModel` stores while a deletion is not finished.
  private static let key = "deletionAsked"

  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }
  private var file: SavedFiles { SavedFiles(folder: test.history) }

  init() throws { driver = try ModelDriver() }

  // MARK: Helpers

  /// In Norwegian, with everything seen that is shown once.
  private func usedModel(history isOn: Bool = true) -> AppModel {
    AppSettings(defaults: test.defaults).historyEnabled = isOn
    let model = driver.readyModel()
    model.open(.settings)
    model.open(.language)
    model.chooseLanguage(.nb)
    model.back(from: .settings)
    model.settings.aiSheetSeen = true
    #expect(model.path.isEmpty)
    return model
  }

  /// With the result of a letter that has the canary in it.
  private func modelWithResult(history isOn: Bool = true) async throws -> AppModel {
    let model = usedModel(history: isOn)
    model.startScan()
    let session = try #require(model.session)
    session.scanned([driver.page()])
    let reading = Task { await session.read() }
    let text = ModelDriver.letter + "\n" + Self.canary
    try await driver.recognizer.calls.next().answer(.success(try driver.document(text)))
    await reading.value
    session.confirmText()
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    #expect(session.step == .finished)
    return model
  }

  private func plantScratch() throws {
    try Data(Self.canary.utf8).write(to: test.scratch.appending(path: "photo.tmp"))
    let folder = test.scratch.appending(path: "folder")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data(Self.canary.utf8).write(to: folder.appending(path: "more.tmp"))
  }

  private func scratchFiles() throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: test.scratch.path)
  }

  /// Every file of the app with the canary in its name or its content.
  private func filesWithTheCanary() -> Int {
    let needle = Data(Self.canary.utf8)
    let home = URL(filePath: NSHomeDirectory())
    let files = FileManager.default.enumerator(at: home, includingPropertiesForKeys: nil)
    var count = 0
    while let file = files?.nextObject() as? URL {
      let data = (try? Data(contentsOf: file)) ?? Data()
      if file.lastPathComponent.contains(Self.canary) || data.range(of: needle) != nil {
        count += 1
      }
    }
    return count
  }

  /// Returns when all that was asked of the store is done. Asks for nothing itself.
  private func settled(_ model: AppModel) async {
    await Task { _ = await model.history.load(UUID()) }.value
  }

  /// Asks for the deletion. The disk does nothing of it until it is released.
  private func stop(_ model: AppModel) async throws -> StoppedDeletion {
    let disk = await HeldDisk(model.history)
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    await disk.settle()
    return StoppedDeletion(disk: disk, deleting: deleting)
  }

  private func deletionEnds(_ model: AppModel) async throws {
    try await HostedView.wait(for: "the end of the deletion") { !model.isDeletingEverything }
  }

  /// Language Select, with Somali marked, and nothing in memory.
  private func isAsNew(_ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(model.session == nil, sourceLocation: sourceLocation)
    #expect(model.saving == nil, sourceLocation: sourceLocation)
    #expect(model.savedID == nil, sourceLocation: sourceLocation)
    #expect(model.stage == .language, sourceLocation: sourceLocation)
    #expect(model.path.isEmpty, sourceLocation: sourceLocation)
    #expect(model.l10n.language == .so, sourceLocation: sourceLocation)
    #expect(model.settings.language == nil, sourceLocation: sourceLocation)
    #expect(!model.settings.historyEnabled, sourceLocation: sourceLocation)
    #expect(!model.settings.promiseSeen, sourceLocation: sourceLocation)
    #expect(!model.settings.aiSheetSeen, sourceLocation: sourceLocation)
    #expect(!model.cameraWasTurnedOn, sourceLocation: sourceLocation)
    #expect(!model.isAskingForCamera, sourceLocation: sourceLocation)
    #expect(!model.isDeletingEverything, sourceLocation: sourceLocation)
  }

  private func nothingIsLeft(
    _ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    #expect(!file.folderExists, sourceLocation: sourceLocation)
    #expect(!model.history.isOn, sourceLocation: sourceLocation)
    #expect(model.history.rows.isEmpty, sourceLocation: sourceLocation)
    #expect(try scratchFiles().isEmpty, sourceLocation: sourceLocation)
    #expect(test.stored.keys.sorted() == [], sourceLocation: sourceLocation)
  }

  // MARK: The seven steps

  @Test func deleteEverythingRunsAllSevenSteps() async throws {
    let model = try await modelWithResult()
    #expect(model.savedRow != nil)
    try plantScratch()
    let request = URLRequest(url: try #require(URL(string: "http://127.0.0.1:8787/planted")))
    let response = URLResponse(
      url: try #require(request.url), mimeType: "text/plain", expectedContentLength: 7,
      textEncodingName: nil)
    URLCache.shared.storeCachedResponse(
      CachedURLResponse(response: response, data: Data("planted".utf8)), for: request)
    try await HostedView.wait(for: "the cached response") {
      URLCache.shared.cachedResponse(for: request) != nil
    }
    // The search finds the saved letter and both files.
    #expect(filesWithTheCanary() == 3)
    let changes = model.stageChanges

    await model.deleteEverything()

    isAsNew(model)
    #expect(model.stageChanges == changes + 1)
    try nothingIsLeft(model)
    #expect(filesWithTheCanary() == 0)
    try await HostedView.wait(for: "the empty cache") {
      URLCache.shared.cachedResponse(for: request) == nil
    }
  }

  /// Step 6. The app stores nothing there today.
  @Test func theKeychainIsEmptied() async throws {
    let item: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "planted",
    ]
    var new = item
    new[kSecValueData as String] = Data("planted".utf8)
    SecItemDelete(item as CFDictionary)
    try #require(SecItemAdd(new as CFDictionary, nil) == errSecSuccess)
    await usedModel().deleteEverything()
    #expect(SecItemCopyMatching(item as CFDictionary, nil) == errSecItemNotFound)
  }

  /// Of the official pages that were open in the app (P10-3). Not when the app starts or a letter
  /// ends, and before the key goes: a deletion that is cut short there goes on at the next start.
  @Test func theWebsiteDataIsCleared() async throws {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .nb
    settings.promiseSeen = true
    let keys = Keys()
    let model = AppModel(dependencies: test.dependencies()) { [test] in
      keys.whenCleared.append(test.stored[Self.key] as? Bool)
    }
    model.launch()
    model.startScan()
    model.endSession()
    #expect(keys.whenCleared.isEmpty)
    await model.deleteEverything()
    #expect(keys.whenCleared == [true])
    isAsNew(model)
  }

  @Test func withNothingToDeleteItIsTheFirstLaunch() async throws {
    let model = driver.model()
    model.launch()
    await model.deleteEverything()
    isAsNew(model)
    try nothingIsLeft(model)
  }

  /// The next letter is the first one of a new app, and nothing of it is saved.
  @Test func theAppBeginsAgain() async throws {
    let model = try await modelWithResult()
    #expect(test.stored["firstResultSeconds"] == nil)
    await model.deleteEverything()
    model.chooseLanguage(.en)
    model.acceptPromise()
    #expect(model.stage == .main)
    model.startScan()
    try await driver.advance(model, to: .finished)
    await settled(model)
    #expect(model.path == [.result])
    #expect(model.counters.total(.results) == 1)
    #expect(test.stored["firstResultSeconds"] != nil)
    #expect(model.savedID == nil)
    #expect(!file.folderExists)
  }

  // MARK: What is still running

  /// The answer comes when all is over, or while the disk still works.
  @Test(arguments: [false, true])
  func lateAnswerAfterDeleteAllSavesNothing(isDuring: Bool) async throws {
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = try await driver.model(in: .sending)
    let call = try await driver.explainer.calls.next()
    await settled(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    #expect(model.session == nil)
    if isDuring { call.answer(.success(ModelDriver.result)) }
    await disk.settle()
    disk.release()
    await deleting.value
    if !isDuring { call.answer(.success(ModelDriver.result)) }
    try await HostedView.wait(for: "the end of the send") {
      driver.explainer.calls.cancelled == 1
    }
    await disk.settle()
    await settled(model)
    isAsNew(model)
    try nothingIsLeft(model)
  }

  @Test func theTextOfALetterThatIsBeingReadGoes() async throws {
    let model = try await driver.model(in: .reading)
    let call = try await driver.recognizer.calls.next()
    weak let session = model.session
    await model.deleteEverything()
    call.answer(.success(try driver.document(ModelDriver.letter + "\n" + Self.canary)))
    try await HostedView.wait(for: "the end of the read") {
      driver.recognizer.calls.cancelled == 1 && session == nil
    }
    isAsNew(model)
    try nothingIsLeft(model)
  }

  /// The system's question cannot be taken back. Its answer opens no scanner and counts nothing.
  @Test(arguments: [true, false])
  func theAnswerToTheCameraQuestionComesTooLate(isAllowed: Bool) async throws {
    let camera = HeldCamera()
    let model = driver.readyModel(camera: camera)
    model.startScan()
    let question = try await camera.calls.next()
    let request = try #require(model.cameraRequest)
    await model.deleteEverything()
    isAsNew(model)
    question.answer(isAllowed)
    await request.value
    isAsNew(model)
    try nothingIsLeft(model)
  }

  // MARK: Saves

  @Test func aLetterThatWaitsForTheUnlockIsNotWritten() async throws {
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = try await driver.model(in: .redaction)
    try file.lock()
    defer { try? file.unlock() }
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    let id = try #require(model.savedID)
    #expect(model.history.isWaiting(id))
    try file.unlock()

    await model.deleteEverything()

    #expect(!model.history.isWaiting(id))
    try nothingIsLeft(model)
    // Not even when the user turns history on again.
    await model.history.turnOn()
    model.becameActive()
    await settled(model)
    #expect(model.history.rows.isEmpty)
    #expect(!file.folderExists)
  }

  /// The save is at the disk when everything is deleted.
  @Test func aLetterThatIsBeingWrittenGoes() async throws {
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = try await driver.model(in: .redaction)
    await settled(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let sending = Task { try await driver.send(model, answer: .success(ModelDriver.result)) }
    try await HostedView.wait(for: "the save") { model.saving != nil }
    await disk.settle()
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    disk.release()
    await deleting.value
    try await sending.value
    await settled(model)
    isAsNew(model)
    try nothingIsLeft(model)
  }

  /// "Keep this letter" would turn history on behind the deletion.
  @Test func aLetterThatWasJustKeptIsNotSaved() async throws {
    let model = try await modelWithResult(history: false)
    let keeping = Task { await model.keepLetter() }
    let deleting = Task { await model.deleteEverything() }
    await keeping.value
    await deleting.value
    await settled(model)
    isAsNew(model)
    try nothingIsLeft(model)
  }

  // MARK: Taps while it runs

  @Test func nothingBeginsWhileItRuns() async throws {
    let model = try await modelWithResult()
    model.endSession()
    model.open(.settings)
    let changes = model.stageChanges
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let first = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    // Returns although the disk is held.
    await model.deleteEverything()
    #expect(model.isDeletingEverything)
    model.open(.language)
    #expect(model.path == [.settings])
    model.back(from: .settings)
    #expect(model.history.isOn)
    for route in [Route.history, .settings] {
      model.open(route)
      #expect(model.path.isEmpty)
    }
    model.startScan()
    #expect(model.session == nil)
    model.becameActive()
    disk.release()
    await first.value
    await settled(model)
    isAsNew(model)
    #expect(model.stageChanges == changes + 1)
    try nothingIsLeft(model)
  }

  // MARK: What cannot be deleted, and a stop in the middle

  /// P120: only "off" is stored, so that the app deletes what is left.
  @Test func lettersThatAreLeftGoAtTheNextStart() async throws {
    let model = try await modelWithResult()
    let id = try #require(model.savedID)
    try plantScratch()
    try file.lock()
    // Else nobody could delete the folder, and the next test run would find it.
    defer { try? file.unlock() }
    await model.deleteEverything()
    isAsNew(model)
    #expect(try scratchFiles().isEmpty)
    #expect(test.stored.keys.sorted() == ["historyEnabled", "settingsVersion"])
    #expect(test.stored["historyEnabled"] as? Bool == false)
    // The user still sees that there is something (P117).
    #expect(model.history.isOn)
    #expect(model.history.rows.map(\.id) == [id])
    #expect(try file.records() == [id])

    try file.unlock()
    let next = driver.model()
    next.launch()
    await settled(next)
    #expect(next.stage == .language)
    #expect(!next.history.isOn)
    #expect(!file.folderExists)
    #expect(filesWithTheCanary() == 0)
  }

  /// The first try fails and a later one does not.
  @Test func aDeletionThatWorksInTheEndLeavesNothing() async throws {
    let model = try await modelWithResult()
    try file.lock()
    defer { try? file.unlock() }
    // The first setting goes after the first try and before the last one.
    withObservationTracking {
      _ = model.settings.language
    } onChange: { [file] in
      MainActor.assumeIsolated { try? file.unlock() }
    }
    await model.deleteEverything()
    isAsNew(model)
    try nothingIsLeft(model)
    #expect(filesWithTheCanary() == 0)
  }

  /// The app ends before the disk has done anything. The next start goes on with the deletion, and
  /// nobody sees the old start screen or can tap meanwhile (P180).
  @Test func aStopBeforeTheLettersAreGone() async throws {
    let model = try await modelWithResult()
    try plantScratch()
    let stopped = try await stop(model)
    defer { stopped.disk.release() }
    #expect(try file.records().count == 1)

    let next = driver.model()
    next.launch()
    // At once, because the first screen is drawn after this.
    #expect(next.isDeletingEverything)
    #expect(next.stage == .language)
    #expect(next.l10n.language == .so)
    next.chooseLanguage(.nb)
    #expect(next.stage == .language)
    next.becameActive()
    try await deletionEnds(next)
    await settled(next)
    isAsNew(next)
    try nothingIsLeft(next)
    #expect(filesWithTheCanary() == 0)
    await stopped.end()
  }

  /// No circle: the deletion goes on once, and then only the store tries again, as after every
  /// deletion that failed. The user can use the app.
  @Test func aStopWithLettersThatCannotBeDeleted() async throws {
    let model = try await modelWithResult()
    let id = try #require(model.savedID)
    let stopped = try await stop(model)
    defer { stopped.disk.release() }
    try file.lock()
    defer { try? file.unlock() }

    let next = driver.model()
    next.launch()
    try await deletionEnds(next)
    isAsNew(next)
    #expect(test.stored.keys.sorted() == ["historyEnabled", "settingsVersion"])
    #expect(next.history.isOn)
    #expect(next.history.rows.map(\.id) == [id])
    next.chooseLanguage(.en)
    next.acceptPromise()
    next.open(.history)
    #expect(next.stage == .main)
    #expect(next.path == [.history])

    let third = driver.model()
    third.launch()
    #expect(!third.isDeletingEverything)
    await settled(third)
    #expect(third.stage == .main)
    #expect(third.l10n.language == .en)
    #expect(third.history.rows.map(\.id) == [id])

    try file.unlock()
    let fourth = driver.model()
    fourth.launch()
    await settled(fourth)
    #expect(fourth.stage == .main)
    #expect(!fourth.history.isOn)
    #expect(!file.folderExists)
    await stopped.end()
  }

  /// The app starts again in the middle of the wipe, and once more after it: there is nothing to go
  /// on with, and nothing of the user.
  @Test func aStopAfterTheWipeIsAFirstLaunch() async throws {
    let model = try await modelWithResult()
    let starts = Starts()
    let start: @MainActor @Sendable () -> Void = { [driver] in
      let next = driver.model()
      next.launch()
      starts.all.append((next, driver.test.stored.keys.sorted()))
    }
    // The first setting goes when the store has just been emptied, the language when all is.
    withObservationTracking {
      _ = model.settings.language
    } onChange: {
      MainActor.assumeIsolated { start() }
    }
    withObservationTracking {
      _ = model.l10n.language
    } onChange: {
      MainActor.assumeIsolated { start() }
    }
    await model.deleteEverything()
    #expect(starts.all.count == 2)
    for (next, stored) in starts.all {
      #expect(stored == ["count.languageSelect"])
      isAsNew(next)
      await settled(next)
      #expect(next.history.rows.isEmpty)
    }
    #expect(filesWithTheCanary() == 0)
  }

  /// P183. A start that could not read the key let the user go on, and they turned history on.
  @Test func anOldKeyDeletesNothingThatWasKeptAfterIt() async throws {
    let model = try await modelWithResult()
    let id = try #require(model.savedID)
    test.defaults.set(true, forKey: Self.key)
    let next = driver.model()
    next.launch()
    #expect(!next.isDeletingEverything)
    #expect(next.stage == .main)
    #expect(next.l10n.language == .nb)
    #expect(test.stored[Self.key] == nil)
    await settled(next)
    #expect(next.settings.historyEnabled)
    #expect(next.history.rows.map(\.id) == [id])
    #expect(try file.records() == [id])
  }

  /// "Off" is stored first, so a key with history on is never a deletion that has just begun.
  @Test func aStopBeforeTheKeyStillDeletesTheLetters() async throws {
    let model = try await modelWithResult()
    let keys = Keys()
    withObservationTracking {
      _ = model.settings.historyEnabled
    } onChange: { [test] in
      MainActor.assumeIsolated { keys.whenTurnedOff = test.stored.keys.sorted() }
    }
    let stopped = try await stop(model)
    defer { stopped.disk.release() }
    #expect(test.stored[Self.key] as? Bool == true)
    #expect(try #require(keys.whenTurnedOff).contains(Self.key) == false)
    #expect(try file.records().count == 1)

    // As it was between the two.
    test.defaults.removeObject(forKey: Self.key)
    let next = driver.model()
    next.launch()
    await settled(next)
    #expect(next.stage == .main)
    #expect(!next.history.isOn)
    #expect(!file.folderExists)
    #expect(filesWithTheCanary() == 0)
    await stopped.end()
  }

  /// The phone was restarted after the stop. The settings look empty until it is unlocked.
  @Test func aStopBeforeARestartWaitsForTheUnlock() async throws {
    let model = try await modelWithResult()
    let id = try #require(model.savedID)
    let stopped = try await stop(model)
    defer { stopped.disk.release() }
    let before = test.stored as NSDictionary
    let phone = Phone()
    let start = AppStart(
      notifications: NotificationCenter(), isProtectedDataAvailable: { phone.isUnlocked },
      makeModel: { [driver] in
        let model = driver.model()
        model.launch()
        return model
      })
    start.tryNow()
    #expect(start.model == nil)
    #expect(before.isEqual(to: test.stored))
    #expect(try file.records() == [id])

    // The app does not wait for ever (P171), and then finds nothing in the settings.
    let unreadable = try TestDependencies()
    var dependencies = test.dependencies()
    dependencies.defaults = unreadable.defaults
    let early = AppModel(dependencies: dependencies)
    early.launch()
    await settled(early)
    #expect(!early.isDeletingEverything)
    #expect(before.isEqual(to: test.stored))
    #expect(try file.records() == [id])

    phone.isUnlocked = true
    start.tryNow()
    let next = try #require(start.model)
    try await deletionEnds(next)
    isAsNew(next)
    try nothingIsLeft(next)
    #expect(filesWithTheCanary() == 0)
    await stopped.end()
  }
}

/// A deletion that has begun and goes no further: for the next start the app has ended there.
private struct StoppedDeletion {
  let disk: HeldDisk
  let deleting: Task<Void, Never>

  /// Call it when all is checked, because what is left of the old run writes to the same settings.
  func end() async {
    disk.release()
    await deleting.value
  }
}

/// The models that were started while another one was deleting, each with what was stored then.
@MainActor private final class Starts {
  var all: [(model: AppModel, stored: [String])] = []
}

/// What was stored when the deletion turned history off, and the key each time the website data was
/// cleared.
@MainActor private final class Keys {
  var whenTurnedOff: [String]?
  var whenCleared: [Bool?] = []
}

@MainActor private final class Phone {
  var isUnlocked = false
}
