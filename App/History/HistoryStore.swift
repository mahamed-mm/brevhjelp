import Foundation
import LetterPipeline
import Observation
import SecureStore

/// The letters the user has chosen to keep, on this phone only (architecture 4.2). While history
/// is off there is nothing on the disk, not even the folder.
///
/// Each call begins when the ones before it have ended, so what was asked for last is what counts:
/// a save never ends behind the deletion that was asked for after it. A call goes on when its
/// caller is cancelled. All work on files is off the main thread.
@MainActor @Observable final class HistoryStore {
  /// Newest first.
  private(set) var rows: [HistoryRow] = []
  /// False until the list has been read. Then no rows does not mean that nothing is saved.
  private(set) var isLoaded = false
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
    rows = Self.newestFirst([record.indexRow] + rows)
    counters.add(.saved)
    return true
  }

  /// Call it each time the app comes to the front, for then the phone is not locked. Writes what
  /// waits, and reads the list if that has not worked yet.
  func retryPending() async {
    await inTurn { [self] in
      if !settings.historyEnabled { waiting = [] }
      for record in waiting { _ = await write(record) }
      if settings.historyEnabled && !isLoaded { await readRows() }
    }
  }

  /// The saved letter `id` waits because the phone was locked. It is not on the disk.
  func isWaiting(_ id: UUID) -> Bool { waiting.contains { $0.id == id } }

  // MARK: Reading

  /// nil when there is none, and when it cannot be read.
  func load(_ id: UUID) async -> HistoryRecord? {
    await inTurn { [self] in try? await records.load(id: id) }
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
      return true
    }
  }

  /// True when nothing is left. After false the rows are the letters that are.
  func deleteAll() async -> Bool {
    await inTurn { [self] in await removeAll() }
  }

  private func removeAll() async -> Bool {
    waiting = []
    let hadLetters = try? await records.deleteAll()
    if settings.historyEnabled {
      await readRows()
    } else {
      rows = []
      isLoaded = false
    }
    if hadLetters == true { counters.add(.deletedAll) }
    return hadLetters != nil
  }

  // MARK: On and off

  /// "Turn on history".
  func turnOn() async {
    await inTurn { [self] in
      settings.historyEnabled = true
      await readRows()
    }
  }

  /// False when something is still on the disk. History is off then too, and `removeLeftovers()`
  /// tries again.
  func turnOffAndDelete() async -> Bool {
    // At once, for the saves that have not begun, and again after a `turnOn()` that was before.
    settings.historyEnabled = false
    return await inTurn { [self] in
      settings.historyEnabled = false
      return await removeAll()
    }
  }

  /// Only when it is certain that the user has turned history off: a deletion that did not work,
  /// or that the end of the app cut short, is done now.
  func removeLeftovers() async {
    await inTurn { [self] in
      if !settings.historyEnabled { _ = await removeAll() }
    }
  }
}
