import DocumentText
import Foundation
import LetterPipeline
import LetterSchema
import SecureStore
import Testing

@testable import Brevhjelp

/// The store of saved letters. A folder or a file without permissions stands for a locked phone:
/// the simulator has no Data Protection, and the app hears the same error.
///
/// The time limit only ends a test that would wait for ever; nothing is concluded from time.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct HistoryTests {
  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }
  private let settings: AppSettings
  private let counters: UsageCounters
  private let store: HistoryStore

  init() throws {
    let driver = try ModelDriver()
    let test = driver.test
    self.driver = driver
    settings = AppSettings(defaults: test.defaults)
    settings.historyEnabled = true
    counters = UsageCounters(defaults: test.defaults) { test.now }
    store = HistoryStore(directory: test.history, settings: settings, counters: counters) {
      test.now
    }
  }

  /// As after the next start of the app.
  private func reopened() async -> HistoryStore {
    let next = HistoryStore(directory: test.history, settings: settings, counters: counters) {
      [test] in test.now
    }
    await next.retryPending()
    return next
  }

  private func letter(_ text: String = ModelDriver.letter) throws -> PreparedLetter {
    LetterPipeline.prepare(try driver.document(text))
  }

  private func save(_ result: LetterResult = ModelDriver.result) async throws -> UUID? {
    await store.save(try letter(), result)
  }

  private var file: SavedFiles { SavedFiles(folder: test.history) }

  /// `saved`, `deletedOne` and `deletedAll`.
  private var counts: [Int] {
    [UsageCounters.Counter.saved, .deletedOne, .deletedAll].map(counters.total)
  }

  // MARK: What is written

  @Test func aSavedLetterComesBack() async throws {
    let letter = try letter()
    let id = try #require(await store.save(letter, ModelDriver.result))
    #expect(counts == [1, 0, 0])
    let next = await reopened()
    #expect(next.rows == store.rows)
    #expect(next.rows.map(\.id) == [id])
    let record = try #require(await next.load(id).record)
    #expect(record.id == id)
    #expect(record.savedAt == test.now)
    #expect(record.recordVersion == 1)
    #expect(record.letterText == letter.text.value)
    #expect(record.result == ModelDriver.result)
  }

  /// R17: Low Confidence A after an answer that could not be read.
  @Test func aLetterWithoutAnExplanationComesBack() async throws {
    let id = try #require(try await save(LetterResult(alreadyGuarded: nil)))
    let record = try #require(await reopened().load(id).record)
    #expect(record.explanation == nil)
    #expect(record.result.variant == .lowConfidenceA)
    #expect(record.letterText.contains("Vedtak om dagpenger"))
  }

  /// What History shows, and no word more.
  @Test func theIndexHoldsTheRowsAndNothingElse() async throws {
    let id = try #require(try await save())
    #expect(
      store.rows == [
        HistoryRow(
          id: id, sender: "NAV", letterType: .vedtak, letterDate: "2026-12-12",
          savedAt: test.now, isNotSure: false)
      ])
    let index = try JSONSerialization.jsonObject(with: Data(contentsOf: file.index))
    let row = try #require((index as? [[String: Any]])?.first)
    #expect(
      Set(row.keys) == ["id", "sender", "letterType", "letterDate", "savedAt", "isNotSure"])
    let record = try JSONSerialization.jsonObject(with: Data(contentsOf: file.record(id)))
    #expect(
      Set(try #require(record as? [String: Any]).keys)
        == ["recordVersion", "id", "savedAt", "letterText", "explanation"])
  }

  @Test(
    arguments: [
      (RunningExample.explanation, false),
      (RunningExample.mediumExplanation, false),
      (RunningExample.informationExplanation, false),
      (RunningExample.with { $0.confidence = .low }, true),
      (RunningExample.with { $0.needsHumanHelp = true }, true),
      (RunningExample.with { $0.deadline = nil }, true),
      (nil, true),
    ] as [(LetterExplanation?, Bool)])
  func lowConfidenceRowsAreNotSure(explanation: LetterExplanation?, isNotSure: Bool) async throws {
    _ = try await save(LetterResult(alreadyGuarded: explanation))
    #expect(store.rows.map(\.isNotSure) == [isNotSure])
    #expect(await reopened().rows.map(\.isNotSure) == [isNotSure])
  }

  /// P157: without a sentence of the letter the name is free text of the AI.
  @Test(arguments: [nil, " – "] as [String?])
  func aSenderWithoutProofIsNotInTheIndex(quote: String?) async throws {
    let explanation = RunningExample.with {
      $0.sender = "CANARY-7Q4Z-NOT-LETTER"
      $0.senderSourceQuote = quote
    }
    let id = try #require(try await save(LetterResult(alreadyGuarded: explanation)))
    let row = try #require(store.rows.first)
    #expect(row.sender == nil)
    #expect(row.letterType == .vedtak)
    #expect(row.letterDate == "2026-12-12")
    #expect(try !file.text(file.index).contains("CANARY"))
    // The search does find a name, and the letter itself is saved whole.
    #expect(try file.text(file.record(id)).contains("CANARY"))
    #expect(await reopened().rows == [row])

    // Also when the index is made again from the letters.
    try FileManager.default.removeItem(at: file.index)
    #expect(await reopened().rows == [row])
    #expect(try !file.text(file.index).contains("CANARY"))
  }

  /// The type follows the same rule as the sender: the list shows it only with its sentence.
  @Test(
    arguments: [LetterType.vedtak, .annet], [nil, " – "] as [String?])
  func aTypeWithoutProofIsNotInTheIndex(type: LetterType, quote: String?) async throws {
    let explanation = RunningExample.with {
      $0.letterType = type
      $0.letterTypeSourceQuote = quote
    }
    _ = try #require(try await save(LetterResult(alreadyGuarded: explanation)))
    let row = try #require(store.rows.first)
    #expect(row.letterType == nil)
    #expect(row.sender == "NAV")
    #expect(row.letterDate == "2026-12-12")
    #expect(await reopened().rows == [row])

    // Also when the index is made again from the letters.
    try FileManager.default.removeItem(at: file.index)
    #expect(await reopened().rows == [row])
  }

  @Test func theNewestIsFirst() async throws {
    var ids: [UUID?] = []
    for _ in 1...3 {
      ids.insert(try await save(), at: 0)
      test.now += 60
    }
    #expect(store.rows.map(\.id) == ids)
    #expect(await reopened().rows.map(\.id) == ids)
  }

  /// The folder, and each file alone: it is moved out first, so that the folder cannot speak for it.
  @Test func everythingIsLeftOutOfTheBackup() async throws {
    _ = try await save()
    _ = try await save()
    func isExcluded(_ path: URL) throws -> Bool? {
      try URL(filePath: path.path).resourceValues(forKeys: [.isExcludedFromBackupKey])
        .isExcludedFromBackup
    }
    #expect(try isExcluded(test.history) == true)
    let names = try file.names()
    #expect(names.count == 3)
    let plain = test.folder.appending(path: "plain")
    try Data("x".utf8).write(to: plain)
    #expect(try isExcluded(plain) == false)
    for name in names {
      let alone = test.folder.appending(path: name)
      try FileManager.default.moveItem(at: test.history.appending(path: name), to: alone)
      #expect(try isExcluded(alone) == true)
    }
  }

  /// A new file takes the class of its folder. So this proves that all is protected, not that each
  /// write asks for it.
  @Test(.enabled(if: !SavedFiles.isSimulator, "The simulator does not report Data Protection."))
  func everythingIsProtected() async throws {
    _ = try await save()
    for path in try file.all() {
      let values = try path.resourceValues(forKeys: [.fileProtectionKey])
      #expect(values.fileProtection == .complete)
    }
  }

  /// Nothing of a letter in a log line or in the message of a failed test.
  @Test func nothingOfALetterIsInADescription() async throws {
    let id = try #require(try await save())
    let record = try #require(await store.load(id).record)
    var texts = [String(describing: record), String(reflecting: record), "\(store.rows)"]
    for value in [record, store.rows, store] as [Any] {
      var text = ""
      Swift.dump(value, to: &text)
      texts.append(text)
    }
    for text in texts {
      #expect(!["NAV", "vedtak", "2026-12-12", "dagpenger"].contains { text.contains($0) })
    }
  }

  // MARK: Off

  @Test func withHistoryOffNothingIsWritten() async throws {
    settings.historyEnabled = false
    #expect(try await save() == nil)
    await store.retryPending()
    #expect(!store.isOn)
    #expect(!file.folderExists)
    #expect(store.rows.isEmpty)
    #expect(counts == [0, 0, 0])
  }

  @Test func turnOffDeletesTheFolder() async throws {
    _ = try await save()
    _ = try await save()
    #expect(store.isOn)
    #expect(await store.turnOffAndDelete())
    #expect(!settings.historyEnabled)
    #expect(!store.isOn)
    // An empty list would invite the user to scan a letter that is not saved.
    #expect(!store.isLoaded)
    #expect(!file.folderExists)
    #expect(store.rows.isEmpty)
    #expect(counts == [2, 0, 1])
    // A second tap, or nothing to delete: that is no other deletion.
    #expect(await store.turnOffAndDelete())
    #expect(counts == [2, 0, 1])
    #expect(try await save() == nil)
    #expect(!file.folderExists)
  }

  @Test func turningOnWritesNothingYet() async {
    settings.historyEnabled = false
    await store.turnOn()
    #expect(settings.historyEnabled)
    #expect(store.isLoaded)
    #expect(store.rows.isEmpty)
    #expect(!file.folderExists)
  }

  /// What was asked for last is what counts, also when nobody waited for the one before.
  @Test(arguments: [[true, false], [false, true], [true, false, true], [false, true, false]])
  func theLastSwitchCounts(switches: [Bool]) async throws {
    _ = try await save()
    let tasks = switches.map { isOn in
      Task { if isOn { await store.turnOn() } else { _ = await store.turnOffAndDelete() } }
    }
    for task in tasks { await task.value }
    #expect(settings.historyEnabled == switches.last)
    #expect(!file.folderExists)
    #expect(store.rows.isEmpty)
    #expect(counts == [1, 0, 1])
  }

  // MARK: A locked phone

  @Test func lockedSaveIsRetried() async throws {
    try file.lock()
    let id = try #require(try await save())
    #expect(store.isWaiting(id))
    #expect(store.rows.isEmpty)
    #expect(counts == [0, 0, 0])
    // Still locked.
    await store.retryPending()
    #expect(store.isWaiting(id))
    try file.unlock()
    #expect(try file.records().isEmpty)

    // The launch and the first activation come at the same time.
    async let first: Void = store.retryPending()
    async let second: Void = store.retryPending()
    _ = await (first, second)
    #expect(!store.isWaiting(id))
    #expect(store.rows.map(\.id) == [id])
    #expect(try file.records() == [id])
    #expect(counts == [1, 0, 0])
    #expect(await reopened().load(id).record?.result == ModelDriver.result)
  }

  /// It was scanned at that time, not when the phone was unlocked.
  @Test func aRetriedLetterKeepsItsTime() async throws {
    let scanned = test.now
    try file.lock()
    _ = try await save()
    try file.unlock()
    test.now += 3600
    await store.retryPending()
    #expect(store.rows.map(\.savedAt) == [scanned])
  }

  @Test func anyOtherFailureIsNoSavedLetter() async throws {
    try file.breakFolder()
    #expect(try await save() == nil)
    #expect(store.rows.isEmpty)
    // Nothing waits either, so nothing is written later that the user was not told about.
    try file.mendFolder()
    await store.retryPending()
    #expect(store.rows.isEmpty)
    #expect(!file.folderExists)
    #expect(counts == [0, 0, 0])
  }

  @Test func aWaitingLetterThatCannotBeWrittenIsDropped() async throws {
    try file.lock()
    let id = try #require(try await save())
    try file.unlock()
    try file.breakFolder()
    await store.retryPending()
    #expect(!store.isWaiting(id))
    #expect(store.rows.isEmpty)
    #expect(counts == [0, 0, 0])
  }

  private enum Drop: CaseIterable { case delete, deleteAll, turnOff }

  private func drop(_ way: Drop, _ id: UUID) async -> Bool {
    switch way {
    case .delete: await store.delete(id)
    case .deleteAll: await store.deleteAll()
    case .turnOff: await store.turnOffAndDelete()
    }
  }

  @Test(arguments: Drop.allCases)
  private func aWaitingLetterThatIsDeletedIsNeverWritten(way: Drop) async throws {
    try file.lock()
    let id = try #require(try await save())
    if way != .delete { try file.unlock() }
    #expect(await drop(way, id))
    #expect(!store.isWaiting(id))
    if way == .delete { try file.unlock() }
    await store.retryPending()
    await store.turnOn()
    #expect(store.rows.isEmpty)
    #expect(try file.records().isEmpty)
    // It was never saved, so nothing was deleted.
    #expect(counts == [0, 0, 0])
  }

  /// An empty list would say that nothing is saved.
  @Test func aListThatCannotBeReadIsNotEmpty() async throws {
    let id = try #require(try await save())
    try file.lock(file.index)
    let next = await reopened()
    #expect(!next.isLoaded)
    #expect(next.rows.isEmpty)
    try file.unlock(file.index)
    await next.retryPending()
    #expect(next.isLoaded)
    #expect(next.rows.map(\.id) == [id])
  }

  // MARK: Calls that overlap

  /// The save is at the disk when the deletion is asked for.
  @Test(arguments: Drop.allCases)
  private func aDeletionDuringASaveWins(way: Drop) async throws {
    let letter = try letter()
    let disk = await HeldDisk(store)
    defer { disk.release() }
    let saving = Task { await store.save(letter, ModelDriver.result) }
    await disk.settle()
    let deleting = Task { await drop(way, UUID()) }
    // Off is off at once, before the disk has done anything.
    try await wait { way != .turnOff || !settings.historyEnabled }
    disk.release()
    let id = await saving.value
    #expect(id != nil)
    #expect(await deleting.value)
    if way == .delete {
      // Another letter: this one stays.
      #expect(store.rows.map(\.id) == [id])
      #expect(await store.delete(try #require(id)))
    }
    #expect(store.rows.isEmpty)
    #expect(try file.records().isEmpty)
    #expect(file.folderExists == (way == .delete))
    #expect(counts == [1, way == .delete ? 1 : 0, way == .delete ? 0 : 1])
  }

  /// The save has to wait for its turn, and history is off when that comes.
  @Test func aSaveBehindTheEndOfHistoryWritesNothing() async throws {
    let letter = try letter()
    let disk = await HeldDisk(store)
    defer { disk.release() }
    let first = Task { await store.save(letter, ModelDriver.result) }
    await disk.settle()
    let second = Task { await store.save(letter, ModelDriver.result) }
    let off = Task { await store.turnOffAndDelete() }
    try await wait { !settings.historyEnabled }
    disk.release()
    _ = await first.value
    #expect(await second.value == nil)
    #expect(await off.value)
    #expect(!file.folderExists)
    #expect(counts == [1, 0, 1])
  }

  /// Whatever the moment: with history off at the end there is nothing, with history on the files
  /// and the rows are the same.
  @Test func anyOrderEndsWell() async throws {
    let letter = try letter()
    for step in 0..<40 {
      settings.historyEnabled = true
      func later(_ yields: Int, _ work: @escaping @MainActor () async -> Void) -> Task<Void, Never>
      {
        Task {
          for _ in 0..<yields { await Task.yield() }
          await work()
        }
      }
      let endsOff = step.isMultiple(of: 2)
      let tasks = [
        later(0) { await store.save(letter, ModelDriver.result) },
        later(step / 2) {
          _ = endsOff ? await store.turnOffAndDelete() : await store.deleteAll()
        },
        later(step / 3) { await store.save(letter, ModelDriver.result) },
        later(step / 4) { await store.retryPending() },
      ]
      for task in tasks { await task.value }
      if endsOff { #expect(!file.folderExists) }
      #expect(try file.records() == Set(store.rows.map(\.id)))
      #expect(await store.deleteAll())
    }
    #expect(counts[0] > 0)
  }

  // MARK: Deleting

  @Test func twoDeletesOfOneLetterCountOnce() async throws {
    let id = try #require(try await save())
    let other = try #require(try await save())
    async let first = store.delete(id)
    async let second = store.delete(id)
    #expect(await (first, second) == (true, true))
    #expect(store.rows.map(\.id) == [other])
    #expect(try file.records() == [other])
    #expect(await store.load(id).isGone)
    #expect(counts == [2, 1, 0])
  }

  @Test func deleteAllLeavesHistoryOn() async throws {
    #expect(await store.deleteAll())
    #expect(counts == [0, 0, 0])
    _ = try await save()
    #expect(await store.deleteAll())
    #expect(!file.folderExists)
    #expect(store.isLoaded)
    #expect(settings.historyEnabled)
    #expect(counts == [1, 0, 1])
    let id = try await save()
    #expect(store.rows.map(\.id) == [id])
  }

  @Test func aDeletionThatFailsIsNotReported() async throws {
    let id = try #require(try await save())
    try file.lock()
    #expect(await !store.delete(id))
    #expect(await !store.deleteAll())
    #expect(store.rows.map(\.id) == [id])
    #expect(store.isLoaded)
    #expect(counts == [1, 0, 0])
    try file.unlock()
    #expect(await store.delete(id))
    #expect(counts == [1, 1, 0])
  }

  /// P117: nothing new is saved, and the user goes on seeing "On" and the letters that are left,
  /// also after a new start. The app tries again, and so does the button.
  @Test(arguments: [true, false])
  func historyStaysOnForTheUserUntilNothingIsLeft(isButton: Bool) async throws {
    let id = try #require(try await save())
    try file.lock()
    #expect(await !store.turnOffAndDelete())
    #expect(!settings.historyEnabled)
    let next = await reopened()
    for store in [store, next] {
      #expect(store.isOn)
      #expect(store.isLoaded)
      #expect(store.rows.map(\.id) == [id])
      #expect(await store.save(try letter(), ModelDriver.result) == nil)
    }
    #expect(counts == [1, 0, 0])
    try file.unlock()
    if isButton { #expect(await next.turnOffAndDelete()) } else { await next.retryPending() }
    #expect(!next.isOn)
    #expect(next.rows.isEmpty)
    #expect(!next.isLoaded)
    #expect(!file.folderExists)
    #expect(counts == [1, 0, 1])
    await next.retryPending()
    #expect(counts == [1, 0, 1])
  }

  /// The setting was lost, and that is not "off": the letters are listed and can be deleted, and
  /// nothing is deleted or saved by itself.
  @Test func lettersWithoutTheirSettingAreListed() async throws {
    let first = try #require(try await save())
    test.now += 1
    let second = try #require(try await save())
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    let lost = AppSettings(defaults: test.defaults)
    let next = HistoryStore(directory: test.history, settings: lost, counters: counters) {
      [test] in test.now
    }
    #expect(!next.isOn)
    await next.retryPending()
    await next.retryPending()
    #expect(!lost.historyEnabled)
    #expect(next.isOn)
    #expect(next.rows.map(\.id) == [second, first])
    #expect(await next.load(first).record != nil)
    #expect(await next.save(try letter(), ModelDriver.result) == nil)
    #expect(await next.delete(first))
    #expect(next.isOn)
    #expect(next.rows.map(\.id) == [second])
    // With the last one history is what it is without letters.
    #expect(await next.delete(second))
    #expect(!next.isOn)
    #expect(!next.isLoaded)
    #expect(!file.folderExists)
  }

  /// The user has deleted each letter, and then the setting was lost. "On" without a letter would
  /// say that the next one is saved.
  @Test func anEmptyFolderWithoutItsSettingGoes() async throws {
    let id = try #require(try await save())
    #expect(await store.delete(id))
    #expect(file.folderExists)
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    let lost = AppSettings(defaults: test.defaults)
    let next = HistoryStore(directory: test.history, settings: lost, counters: counters) {
      [test] in test.now
    }
    await next.retryPending()
    #expect(!next.isOn)
    #expect(!next.isLoaded)
    #expect(!file.folderExists)
    #expect(counts == [0, 0, 0])
  }

  /// A record that cannot be read is no empty folder.
  @Test func aDamagedLetterWithoutItsSettingStays() async throws {
    let id = try #require(try await save())
    try Data("x".utf8).write(to: file.record(id))
    try FileManager.default.removeItem(at: file.index)
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    let lost = AppSettings(defaults: test.defaults)
    let next = HistoryStore(directory: test.history, settings: lost, counters: counters) {
      [test] in test.now
    }
    await next.retryPending()
    #expect(next.isOn)
    #expect(next.rows.map(\.id) == [id])
    #expect(try file.records() == [id])
  }

  @Test func historyWithoutALetterStaysOn() async throws {
    let id = try #require(try await save())
    #expect(await store.delete(id))
    let next = await reopened()
    #expect(next.isOn)
    #expect(next.isLoaded)
    #expect(settings.historyEnabled)
  }

  /// It is "On" until the deletion has worked, also for a letter saved in this run.
  @Test func historyIsOnWhileItIsDeleted() async throws {
    _ = try await save()
    let disk = await HeldDisk(store)
    defer { disk.release() }
    let off = Task { await store.turnOffAndDelete() }
    try await wait { !settings.historyEnabled }
    await disk.settle()
    #expect(store.isOn)
    disk.release()
    #expect(await off.value)
    #expect(!store.isOn)
  }

  @Test func turningOnKeepsLettersWithoutTheirSetting() async throws {
    let id = try await save()
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    let lost = AppSettings(defaults: test.defaults)
    let next = HistoryStore(directory: test.history, settings: lost, counters: counters) {
      [test] in test.now
    }
    await next.turnOn()
    #expect(next.rows.map(\.id) == [id])
    #expect(try await next.save(letter(), ModelDriver.result) != nil)
    #expect(next.rows.count == 2)
  }

  /// "Off" stored again after the settings were wiped, for "Delete all data".
  @Test func offCanBeStoredAgain() async throws {
    _ = try await save()
    try file.lock()
    #expect(await !store.turnOffAndDelete())
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    #expect(!settings.isHistoryTurnedOff)
    settings.historyEnabled = false
    #expect(settings.isHistoryTurnedOff)
    try file.unlock()
    let later = AppSettings(defaults: test.defaults)
    let next = HistoryStore(directory: test.history, settings: later, counters: counters) {
      [test] in test.now
    }
    await next.retryPending()
    #expect(!file.folderExists)
  }

  @Test func lettersOfHistoryThatIsOnAreNoLeftovers() async throws {
    let id = try await save()
    await store.retryPending()
    #expect(store.rows.map(\.id) == [id])
    #expect(file.folderExists)
  }

  // MARK: Records that cannot be read

  /// From a later version of the app, or damaged. With the index it was saved with the row is
  /// whole; without it the user still sees that there is something.
  @Test(arguments: [true, false], ["\"recordVersion\":2", "\"recordVersion\":0", "\"other\":1"])
  func unknownVersionIsUnreadableButDeletable(hasIndex: Bool, version: String) async throws {
    let id = try #require(try await save())
    let text = try String(contentsOf: file.record(id), encoding: .utf8)
    #expect(text.contains("\"recordVersion\":1"))
    try Data(text.replacing("\"recordVersion\":1", with: version).utf8)
      .write(to: file.record(id))
    if !hasIndex { try FileManager.default.removeItem(at: file.index) }

    let next = await reopened()
    let row = try #require(next.rows.first)
    #expect(next.rows.count == 1)
    #expect(row.id == id)
    #expect(row.sender == (hasIndex ? "NAV" : nil))
    #expect(row.isNotSure == !hasIndex)
    #expect(await next.load(id).isUnreadable)
    #expect(await next.delete(id))
    #expect(next.rows.isEmpty)
    #expect(try file.records().isEmpty)
    #expect(counts == [1, 1, 0])
  }

  /// Only a letter that cannot be read is offered for deletion (P118), so the reason matters.
  @Test func aLetterThatDoesNotOpenSaysWhy() async throws {
    let id = try #require(try await save())
    #expect(await store.load(UUID()).isGone)
    try file.lock(file.record(id))
    #expect(await store.load(id).isLocked)
    try file.unlock(file.record(id))
    let whole = try Data(contentsOf: file.record(id))
    // Any other error can pass too: a folder in the place of the file cannot be read as one.
    try FileManager.default.removeItem(at: file.record(id))
    try FileManager.default.createDirectory(
      at: file.record(id), withIntermediateDirectories: false)
    #expect(await store.load(id).isLocked)
    try FileManager.default.removeItem(at: file.record(id))
    try Data("x".utf8).write(to: file.record(id))
    #expect(await store.load(id).isUnreadable)
    try whole.write(to: file.record(id))
    #expect(await store.load(id).record != nil)
    // One that is gone leaves the list.
    try FileManager.default.removeItem(at: file.record(id))
    #expect(await store.load(id).isGone)
    #expect(store.rows.isEmpty)
  }

  @Test func aRecordWithoutItsExplanationIsDamaged() async throws {
    let id = try #require(try await save(LetterResult(alreadyGuarded: nil)))
    let text = try String(contentsOf: file.record(id), encoding: .utf8)
    #expect(text.contains("\"explanation\":null"))
    try Data(text.replacing("\"explanation\":null", with: "\"e\":null").utf8)
      .write(to: file.record(id))
    #expect(await store.load(id).isUnreadable)
  }

  // MARK: The app ended in the middle

  @Test func aSaveThatTheEndOfTheAppCutShortIsWholeOrNothing() async throws {
    let first = try #require(try await save())
    let older = try Data(contentsOf: file.index)
    test.now += 1
    let second = try #require(try await save())
    // The second letter was written, its row was not. A third one was not finished.
    try older.write(to: file.index)
    let third = file.record(UUID()).appendingPathExtension("unfinished")
    try Data(contentsOf: file.record(second)).dropLast(9).write(to: third)

    let next = await reopened()
    #expect(next.rows.map(\.id) == [second, first])
    #expect(try file.names() == ["\(first).json", "\(second).json", "index.json"].sorted())
    #expect(await next.load(second).record?.result == ModelDriver.result)
  }
}

/// `AppModel` and the saved copy of the letter on the result.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SavedLetterTests {
  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }
  private var file: SavedFiles { SavedFiles(folder: test.history) }

  init() throws { driver = try ModelDriver() }

  /// With a letter on Redaction Preview.
  private func model(history isOn: Bool) async throws -> AppModel {
    AppSettings(defaults: test.defaults).historyEnabled = isOn
    return try await driver.model(in: .redaction)
  }

  private func counts(_ model: AppModel) -> [Int] {
    [UsageCounters.Counter.saved, .deletedOne, .deletedAll].map(model.counters.total)
  }

  /// Every file of the app that holds one of `needles`. They are never shown.
  private func filesOfTheApp(holding needles: [Data]) -> Int {
    let home = URL(filePath: NSHomeDirectory())
    let files = FileManager.default.enumerator(at: home, includingPropertiesForKeys: nil)
    var count = 0
    while let file = files?.nextObject() as? URL {
      let name = Data(file.lastPathComponent.utf8)
      let data = (try? Data(contentsOf: file)) ?? Data()
      if needles.contains(where: { name.range(of: $0) != nil || data.range(of: $0) != nil }) {
        count += 1
      }
    }
    return count
  }

  /// Returns when all that the model has asked of the store is done. Asks for nothing itself.
  private func settled(_ model: AppModel) async {
    await Task { _ = await model.history.load(UUID()) }.value
  }

  private static let canary = "CANARY-7Q4Z-NOT-LETTER"

  /// A whole scan of a letter with a photo, `number` and the canary in it.
  private func scan(_ model: AppModel, number: String) async throws -> ScanSession {
    model.startScan()
    let session = try #require(model.session)
    session.scanned([RunningExample.page(1)])
    let reading = Task { await session.read() }
    let text = ModelDriver.letter + "\nFødselsnummer: \(number)\n\(Self.canary)"
    try await driver.recognizer.calls.next().answer(.success(try driver.document(text)))
    await reading.value
    session.confirmText()
    #expect(session.letter?.removedCount == 1)
    try await driver.send(model, answer: .success(ModelDriver.result))
    #expect(session.step == .finished)
    return session
  }

  @Test func offWritesNothing() async throws {
    var random = SystemRandomNumberGenerator()
    let number = GeneratedIDNumbers.fodselsnummer(using: &random)
    let model = driver.readyModel()
    _ = try await scan(model, number: number)
    #expect(model.saving == nil)
    #expect(model.savedID == nil)
    model.becameActive()
    model.endSession()
    await settled(model)
    #expect(!file.folderExists)
    #expect(filesOfTheApp(holding: [Data(number.utf8), Data(Self.canary.utf8)]) == 0)
    #expect(counts(model) == [0, 0, 0])
  }

  @Test func savedFileHoldsNoPhotoAndNoNumber() async throws {
    var random = SystemRandomNumberGenerator()
    let number = GeneratedIDNumbers.fodselsnummer(using: &random)
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = driver.readyModel()
    _ = try await scan(model, number: number)
    await model.saving?.value
    let id = try #require(model.savedID)

    // The canary is letter text: it is in the record, and the search does find it. The number was
    // letter text too.
    #expect(filesOfTheApp(holding: [Data(Self.canary.utf8)]) == 1)
    let hasNumber = filesOfTheApp(holding: [Data(number.utf8)]) > 0
    #expect(!hasNumber)
    #expect(try file.names() == ["\(id).json", "index.json"].sorted())
    #expect(try !file.text(file.index).contains(Self.canary))
    for path in [file.record(id), file.index] {
      let text = try file.text(path)
      // Also with something between the digits.
      let hasDigits = text.filter(\.isNumber).contains(number)
      #expect(!hasDigits)
      // JPEG, PNG, HEIC, TIFF and PDF, as they are and as JSON would have them.
      let data = try Data(contentsOf: path)
      let headers: [[UInt8]] = [
        [0xFF, 0xD8, 0xFF], [0x89, 0x50, 0x4E, 0x47], Array("ftyp".utf8), [0x49, 0x49, 0x2A, 0],
        [0x4D, 0x4D, 0, 0x2A], Array("%PDF".utf8),
      ]
      #expect(!headers.contains { data.range(of: Data($0)) != nil })
      #expect(
        !["/9j/", "\\/9j\\/", "iVBORw", "ZnR5c", "SUkq", "TU0AK", "JVBER"]
          .contains { text.contains($0) })
    }
    let record = try #require(await model.history.load(id).record)
    #expect(record.letterText == model.session?.letter?.text.value)
  }

  // MARK: Saved on arrival

  @Test(arguments: [RunningExample.explanation, RunningExample.with { $0.confidence = .low }, nil])
  func aResultIsSavedOnce(explanation: LetterExplanation?) async throws {
    let model = try await model(history: true)
    #expect(!model.canKeepLetter)
    let result = LetterResult(alreadyGuarded: explanation)
    try await driver.send(model, answer: .success(result))
    await model.saving?.value
    let id = try #require(model.savedID)
    #expect(model.savedRow?.id == id)
    #expect(model.savedRow?.savedAt == test.now)
    #expect(!model.canKeepLetter)
    // More taps, and the app in use again.
    await model.send()
    await model.keepLetter()
    model.becameActive()
    await settled(model)
    #expect(model.savedID == id)
    #expect(try file.records() == [id])
    #expect(counts(model) == [1, 0, 0])
    #expect(await model.history.load(id).record?.result == result)

    model.endSession()
    #expect(model.savedID == nil)
    #expect(model.savedRow == nil)
    #expect(model.history.rows.map(\.id) == [id])
  }

  @Test func aFailureAndAStopSaveNothing() async throws {
    let model = try await model(history: true)
    try await driver.send(model, answer: .failure(.service))
    let sending = Task { await model.send() }
    let call = try await driver.explainer.calls.next()
    model.session?.stop()
    call.answer(.success(ModelDriver.result))
    await sending.value
    #expect(model.saving == nil)
    await settled(model)
    #expect(!file.folderExists)
    #expect(!model.canKeepLetter)
  }

  /// The disk does nothing until the test lets go.
  @Test func theResultDoesNotWaitForTheDisk() async throws {
    let model = try await model(history: true)
    await settled(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    var isOver = false
    let sending = Task {
      try await driver.send(model, answer: .success(ModelDriver.result))
      isOver = true
    }
    try await wait { model.saving != nil }
    await disk.settle()
    #expect(isOver)
    #expect(model.path == [.result])
    #expect(model.counters.total(.results) == 1)
    #expect(model.saving != nil)
    #expect(model.savedID == nil)
    #expect(model.savedRow == nil)
    #expect(!model.canKeepLetter)
    #expect(counts(model) == [0, 0, 0])
    disk.release()
    try await sending.value
    await model.saving?.value
    #expect(model.savedRow != nil)
    #expect(counts(model) == [1, 0, 0])
  }

  /// Done, and the next letter begun, before the first one is written.
  @Test func aLetterThatEndsWhileItIsSavedIsNotTheNextOne() async throws {
    let model = try await model(history: true)
    await settled(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let sending = Task { try await driver.send(model, answer: .success(ModelDriver.result)) }
    try await wait { model.saving != nil }
    await disk.settle()
    let saving = model.saving
    weak let session = model.session
    model.endSession()
    #expect(session == nil)
    #expect(model.saving == nil)
    model.startScan()
    try await driver.advance(model, to: .redaction)
    disk.release()
    await saving?.value
    try await sending.value
    #expect(model.savedID == nil)
    #expect(model.history.rows.count == 1)

    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    #expect(model.history.rows.count == 2)
    #expect(model.savedID != nil)
    #expect(counts(model) == [2, 0, 0])
  }

  /// "Saved" is not said while the letter waits.
  @Test func aWaitingLetterIsSavedWhenTheAppIsInUseAgain() async throws {
    let model = try await model(history: true)
    try file.lock()
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    let id = try #require(model.savedID)
    #expect(model.savedRow == nil)
    #expect(!model.canKeepLetter)
    #expect(counts(model) == [0, 0, 0])
    try file.unlock()
    model.becameActive()
    await settled(model)
    #expect(model.savedID == id)
    #expect(model.savedRow?.id == id)
    #expect(counts(model) == [1, 0, 0])
  }

  /// Two letters wait and one is deleted. A newer letter is saved before or after the phone is
  /// unlocked. The one on the result is none of these.
  @Test(arguments: [true, false])
  func eachWaitingLetterIsItself(newerWaits: Bool) async throws {
    let model = try await model(history: true)
    try file.lock()
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter + "\nAnnet brev"))
    let deleted = try #require(await model.history.save(letter, ModelDriver.result))
    test.now += 60
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    let id = try #require(model.savedID)
    let time = test.now
    test.now += 60
    if !newerWaits { try file.unlock() }
    let newer = try #require(await model.history.save(letter, ModelDriver.result))
    #expect(model.savedRow == nil)
    #expect(await model.history.delete(deleted))
    #expect(model.history.isWaiting(id))
    #expect(model.history.isWaiting(newer) == newerWaits)
    if newerWaits { try file.unlock() }
    model.becameActive()
    await settled(model)
    #expect(model.history.rows.map(\.id) == [newer, id])
    #expect(try file.records() == [newer, id])
    #expect(model.savedID == id)
    #expect(model.savedRow?.id == id)
    #expect(model.savedRow?.savedAt == time)
    #expect(await model.history.load(id).record?.letterText == model.session?.letter?.text.value)
    #expect(counts(model) == [2, 0, 0])
  }

  /// Only the redacted text waits, and the session has nothing left.
  @Test func aWaitingLetterOutlivesItsSession() async throws {
    let model = try await model(history: true)
    try file.lock()
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    let id = try #require(model.savedID)
    weak let session = model.session
    model.endSession()
    #expect(session == nil)
    #expect(model.savedID == nil)
    #expect(model.history.isWaiting(id))
    try file.unlock()
    model.becameActive()
    await settled(model)
    #expect(model.history.rows.map(\.id) == [id])
    #expect(model.savedID == nil)
  }

  @Test func aLetterThatCouldNotBeSavedCanBeKept() async throws {
    let model = try await model(history: true)
    try file.breakFolder()
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    #expect(model.savedID == nil)
    #expect(model.savedRow == nil)
    #expect(model.canKeepLetter)
    await model.keepLetter()
    #expect(model.savedID == nil)
    #expect(model.canKeepLetter)
    try file.mendFolder()
    await model.keepLetter()
    #expect(model.savedRow != nil)
    #expect(counts(model) == [1, 0, 0])
  }

  // MARK: "Keep this letter"

  @Test func keepingALetterTurnsHistoryOn() async throws {
    let model = try await model(history: false)
    await model.keepLetter()
    #expect(!model.settings.historyEnabled)
    try await driver.send(model, answer: .success(ModelDriver.result))
    #expect(model.saving == nil)
    #expect(model.canKeepLetter)
    #expect(!file.folderExists)
    // A double tap.
    async let first: Void = model.keepLetter()
    async let second: Void = model.keepLetter()
    _ = await (first, second)
    await model.keepLetter()
    #expect(model.settings.historyEnabled)
    #expect(AppSettings(defaults: test.defaults).historyEnabled)
    let id = try #require(model.savedID)
    #expect(model.savedRow?.id == id)
    #expect(try file.records() == [id])
    #expect(counts(model) == [1, 0, 0])
    #expect(model.path == [.result])
  }

  // MARK: "Delete this"

  /// As the screen does it, with a second tap.
  @Test func deletingTheLetterOnTheResult() async throws {
    let model = try await model(history: true)
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    let id = try #require(model.savedID)
    for _ in 1...2 where await model.history.delete(id) { model.letterDeleted(from: .result) }
    #expect(model.path == [.history])
    #expect(model.session == nil)
    #expect(model.savedID == nil)
    #expect(model.history.rows.isEmpty)
    #expect(counts(model) == [1, 1, 0])
  }

  /// Whoever deletes it, the result does not go on saying that it is saved.
  @Test func aLetterThatIsGoneIsNotSaved() async throws {
    let model = try await model(history: true)
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    #expect(await model.history.deleteAll())
    #expect(model.savedID == nil)
    #expect(model.savedRow == nil)
  }

  // MARK: The start of the app

  @Test func theListIsReadAtTheStart() async throws {
    let first = try await model(history: true)
    try await driver.send(first, answer: .success(ModelDriver.result))
    await first.saving?.value
    let next = driver.model()
    next.launch()
    await settled(next)
    #expect(next.history.isLoaded)
    #expect(next.history.rows == first.history.rows)
    #expect(counts(next) == [1, 0, 0])
  }

  /// A saved letter in the folder, as if the app had ended while history was turned off.
  private func leaveALetter() async throws -> UUID {
    let model = try await model(history: true)
    try await driver.send(model, answer: .success(ModelDriver.result))
    await model.saving?.value
    return try #require(model.savedID)
  }

  @Test func aDeletionThatWasCutShortIsFinished() async throws {
    _ = try await leaveALetter()
    AppSettings(defaults: test.defaults).historyEnabled = false
    let next = driver.model()
    next.launch()
    next.becameActive()
    await settled(next)
    #expect(!file.folderExists)
    #expect(counts(next) == [1, 0, 1])
  }

  /// The run of the first launch tries again like every other.
  @Test func aFailedDeletionIsTriedAgainInTheFirstRun() async throws {
    let model = driver.model()
    model.launch()
    model.chooseLanguage(.so)
    model.acceptPromise()
    model.startScan()
    try await driver.advance(model, to: .finished)
    await model.keepLetter()
    #expect(model.savedRow != nil)
    model.endSession()
    try file.lock()
    #expect(await !model.history.turnOffAndDelete())
    // For the user it is on: the list opens, and the letter is in it.
    model.open(.history)
    #expect(model.path == [.history])
    model.back(from: .history)
    try file.unlock()
    model.becameActive()
    await settled(model)
    #expect(!file.folderExists)
    #expect(counts(model) == [1, 0, 1])
    model.open(.history)
    #expect(model.path == [])
  }

  /// Right after a restart of the phone the settings can look empty. That is not "off", also when
  /// the user goes through the first launch again.
  @Test func emptySettingsDeleteNothing() async throws {
    let id = try await leaveALetter()
    UserDefaults.standard.removePersistentDomain(forName: test.suite)
    let next = driver.model()
    next.launch()
    next.becameActive()
    await settled(next)
    #expect(try file.records() == [id])
    next.chooseLanguage(.so)
    next.acceptPromise()
    #expect(next.stage == .main)
    next.becameActive()
    await settled(next)
    #expect(try file.records() == [id])
    // This run knows language and promise, and still nothing about history (P120).
    let third = driver.model()
    third.launch()
    third.becameActive()
    await settled(third)
    #expect(try file.records() == [id])
    #expect(third.history.isOn)
    third.open(.history)
    #expect(third.path == [.history])
    #expect(third.history.rows.map(\.id) == [id])
  }
}

extension HistoryStore.Opened {
  fileprivate var isGone: Bool { if case .gone = self { true } else { false } }
  fileprivate var isLocked: Bool { if case .locked = self { true } else { false } }
  fileprivate var isUnreadable: Bool { if case .unreadable = self { true } else { false } }
}

/// Returns when `condition` is true. Throws when the test is out of time.
@MainActor private func wait(until condition: () -> Bool) async throws {
  while !condition() {
    try Task.checkCancellation()
    await Task.yield()
  }
}

/// The folder of saved letters as the disk has it, past the store.
@MainActor struct SavedFiles {
  let folder: URL

  nonisolated static let isSimulator: Bool = {
    #if targetEnvironment(simulator)
      true
    #else
      false
    #endif
  }()

  var index: URL { folder.appending(path: "index.json") }
  func record(_ id: UUID) -> URL { folder.appending(path: "\(id.uuidString).json") }
  var folderExists: Bool { FileManager.default.fileExists(atPath: folder.path) }

  /// Sorted. Empty without a folder.
  func names() throws -> [String] {
    folderExists ? try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() : []
  }

  func records() throws -> Set<UUID> {
    Set(try names().compactMap { UUID(uuidString: $0.replacing(".json", with: "")) })
  }

  /// The folder and all that is in it.
  func all() throws -> [URL] { [folder] + (try names()).map { folder.appending(path: $0) } }

  func text(_ file: URL) throws -> String { try String(contentsOf: file, encoding: .utf8) }

  private func permit(_ mode: Int, _ url: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
  }

  /// Nothing can be written, as on a locked phone.
  func lock() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try permit(0o500, folder)
  }

  func unlock() throws { try permit(0o700, folder) }

  /// The file cannot be read.
  func lock(_ file: URL) throws { try permit(0o000, file) }

  func unlock(_ file: URL) throws { try permit(0o600, file) }

  /// A file where the folder belongs: every save fails, and not because of a lock.
  func breakFolder() throws {
    if folderExists { try FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(
      at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("x".utf8).write(to: folder)
  }

  func mendFolder() throws { try FileManager.default.removeItem(at: folder) }
}

/// Keeps the disk busy until the test lets go. The files of a store belong to one actor, and this
/// sits in it: a save that is asked for has begun for everybody else, and does not end.
struct HeldDisk: Sendable {
  private let end = DispatchSemaphore(value: 0)

  /// Returns when the disk is held.
  @MainActor init(_ store: HistoryStore) async {
    let records = store.records
    await withCheckedContinuation { begun in
      Task.detached { [end] in await records.sit(until: end) { begun.resume() } }
    }
  }

  /// Lets all go on that is asked of the main thread and not of the disk.
  @MainActor func settle() async {
    for _ in 0..<100 { await Task.yield() }
  }

  /// Also harmless a second time.
  func release() { end.signal() }
}

extension RecordStore {
  fileprivate func sit(until end: DispatchSemaphore, begun: () -> Void) {
    begun()
    end.wait()
  }
}
