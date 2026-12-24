import Foundation
import LetterPipeline
import Observation
import SecureStore

/// The letters the user has chosen to keep, on this phone only (architecture 4.2). While history
/// is off there is nothing on the disk, not even the folder; where a deletion has failed, `isOn`
/// stays true until that is so.
///
/// Each call begins when the ones before it have ended, so what was asked for last is what counts:
/// a save never ends behind the deletion that was asked for after it. A call goes on when its
/// caller is cancelled. All work on files is off the main thread.
@MainActor @Observable final class HistoryStore {
  /// Newest first.
  private(set) var rows: [HistoryRow] = []
  /// False until the list has been read. Then no rows does not mean that nothing is saved.
  private(set) var isLoaded = false
  /// The folder is there.
  private var isOnDisk = false
  /// The letters that could not be written because the phone was locked. In memory only.
  private var waiting: [HistoryRecord] = []

  /// The files. Only for this store, and for a test that keeps them busy.
  @ObservationIgnored let records: RecordStore<HistoryRecord>
  @ObservationIgnored private let settings: AppSettings
  @ObservationIgnored private let counters: UsageCounters
  @ObservationIgnored private let now: () -> Date
  /// Ends when everything asked for until now is done.
  @ObservationIgnored private var last: Task<Void, Never>?

  init(
    directory: URL, settings: AppSettings, counters: UsageCounters, now: @escaping () -> Date
  ) {
    records = RecordStore(directory: directory)
    self.settings = settings
    self.counters = counters
    self.now = now
  }

  /// What the user sees as "On": history is on, or there is something on the disk all the same,
  /// after a deletion that failed or without its setting. Saving asks for `settings.historyEnabled`
  /// and not for this.
  var isOn: Bool { settings.historyEnabled || isOnDisk }

  private func inTurn<Value: Sendable>(
    _ work: @escaping @MainActor () async -> Value
  ) async -> Value {
    let task = Task { [last] in
      await last?.value
      return await work()
    }
    last = Task { _ = await task.value }
    return await task.value
  }

  // MARK: Saving

  /// The id of the saved letter, also when it waits because the phone is locked. nil when it is
  /// not saved and will not be: history is off, or the file could not be written.
  @discardableResult
  func save(_ letter: PreparedLetter, _ result: LetterResult) async -> UUID? {
    let record = HistoryRecord(id: UUID(), savedAt: now(), letter: letter, result: result)
    return await inTurn { [self] in await write(record) ? record.id : nil }
  }

  /// False when the letter is not saved and does not wait either.
  private func write(_ record: HistoryRecord) async -> Bool {
    guard settings.historyEnabled else { return false }
    do {
      try await records.save(record)
    } catch {
      waiting.removeAll { $0.id == record.id }
      if error == .locked { waiting.append(record) }
      return error == .locked
    }
    waiting.removeAll { $0.id == record.id }
    isOnDisk = true
    rows = Self.newestFirst([record.indexRow] + rows)
    counters.add(.saved)
    return true
  }

  /// Call it each time the app comes to the front, for then the phone is not locked. Writes what
  /// waits, reads the list if that has not worked yet, and ends a deletion that failed or that the
  /// end of the app cut short.
  func retryPending() async {
    await inTurn { [self] in
      if !settings.historyEnabled { waiting = [] }
      for record in waiting { _ = await write(record) }
      isOnDisk = await records.hasFiles()
      if settings.isHistoryTurnedOff && isOnDisk { _ = await removeAll() }
      if isOn && !isLoaded { await readRows() }
      await removeEmptyFolder()
    }
  }

  /// The saved letter `id` waits because the phone was locked. It is not on the disk.
  func isWaiting(_ id: UUID) -> Bool { waiting.contains { $0.id == id } }

  // MARK: Reading

  enum Opened: Sendable {
    case letter(HistoryRecord)
    /// There is no such letter, and it is not in the list any more.
    case gone
    /// Not now: the phone is locked, or the file could not be read for another reason that can pass.
    /// The letter is whole, as far as anybody knows.
    case locked
    /// Damaged, or from a later version of the app. All the user can do with it is delete it.
    case unreadable

    var record: HistoryRecord? { if case .letter(let record) = self { record } else { nil } }
  }

  func load(_ id: UUID) async -> Opened {
    await inTurn { [self] in
      do throws(StoreFailure) {
        if let record = try await records.load(id: id) { return .letter(record) }
      } catch {
        return error == .damaged ? .unreadable : .locked
      }
      if rows.contains(where: { $0.id == id }) {
        await readRows()
        await removeEmptyFolder()
      }
      return .gone
    }
  }

  /// What is really on the disk. Keeps the rows there are when it cannot be read.
  private func readRows() async {
    guard let rows = try? await records.index() else { return }
    self.rows = Self.newestFirst(rows)
    isLoaded = true
  }

  private static func newestFirst(_ rows: [HistoryRow]) -> [HistoryRow] {
    rows.sorted { $0.savedAt > $1.savedAt }
  }

  // MARK: Deleting

  /// True when nothing of the letter is left, also when it was gone before. One that still waits
  /// was never saved: it is dropped, and nothing is counted.
  func delete(_ id: UUID) async -> Bool {
    await inTurn { [self] in
      guard !isWaiting(id) else {
        waiting.removeAll { $0.id == id }
        return true
      }
      guard let wasSaved = try? await records.delete(id: id) else { return false }
      rows.removeAll { $0.id == id }
      if wasSaved { counters.add(.deletedOne) }
      await removeEmptyFolder()
      return true
    }
  }

  /// Without a letter history is on only when its setting says so. A letter that cannot be read has
  /// a row, so nothing goes unseen.
  private func removeEmptyFolder() async {
    if !settings.historyEnabled && isLoaded && rows.isEmpty { _ = await removeAll() }
  }

  /// True when nothing is left. After false the rows are the letters that are.
  func deleteAll() async -> Bool {
    await inTurn { [self] in await removeAll() }
  }

  private func removeAll() async -> Bool {
    waiting = []
    guard let hadLetters = try? await records.deleteAll() else {
      isOnDisk = await records.hasFiles()
      await readRows()
      return false
    }
    isOnDisk = false
    rows = []
    isLoaded = settings.historyEnabled
    if hadLetters { counters.add(.deletedAll) }
    return true
  }

  // MARK: On and off

  /// "Turn on history".
  func turnOn() async {
    await inTurn { [self] in
      settings.historyEnabled = true
      await readRows()
    }
  }

  /// False when something is still on the disk. Nothing more is saved then either, but `isOn` stays
  /// true; `retryPending()` and the next call try again.
  func turnOffAndDelete() async -> Bool {
    // At once, for the saves that have not begun, and again after a `turnOn()` that was before.
    settings.historyEnabled = false
    return await inTurn { [self] in
      settings.historyEnabled = false
      return await removeAll()
    }
  }
}
