import DiagnosticLog
import Foundation

/// A record the store can hold. The store knows nothing about letters.
public protocol StorableRecord: Codable, Sendable {
  associatedtype IndexRow: Codable, Sendable, Equatable, Identifiable where IndexRow.ID == UUID
  var id: UUID { get }
  /// Has the `id` of the record.
  var indexRow: IndexRow { get }
  /// For a record that cannot be decoded and has no row in the index, so that the user can still
  /// find and delete it. nil leaves it out. `modified` is when its file was written. It is not
  /// stored: the record is tried again each time the index is read.
  static func unreadableRow(id: UUID, modified: Date) -> IndexRow?
}

extension StorableRecord {
  public static func unreadableRow(id: UUID, modified: Date) -> IndexRow? { nil }
}

public enum StoreFailure: Error, Sendable {
  case writeFailed, readFailed
  /// The file was read, and its content is no record that this version of the app knows.
  case damaged
  /// The files cannot be opened while the phone is locked. Trying again later helps.
  case locked
}

/// One JSON file per record (`<uuid>.json`) plus `index.json`, all device-only:
/// complete file protection and backup exclusion on the directory and on every file.
///
/// The records are what counts. The index repeats their rows, so that a list needs no record; when
/// the two disagree, because the app ended in between or the index is broken, the next call that
/// uses the index makes it right.
public actor RecordStore<Record: StorableRecord> {
  private let directory: URL
  private let log = Log(category: "SecureStore")

  public init(directory: URL) {
    self.directory = directory
  }

  /// After a failure everything is as it was before.
  public func save(_ record: Record) throws(StoreFailure) {
    let data: Data
    do { data = try JSONEncoder().encode(record) } catch {
      log.failure("encode failed")
      throw .writeFailed
    }
    try prepareDirectory()
    let url = recordURL(record.id)
    let previous = try exists(url) ? readData(url) : nil
    let rows = try rows(correcting: storedRows()).filter { $0.id != record.id }
    try write(data, to: url)
    do {
      try writeIndex(rows + [record.indexRow])
    } catch {
      if let previous { try? write(previous, to: url) } else { try? remove(url) }
      throw error
    }
  }

  public func load(id: UUID) throws(StoreFailure) -> Record? {
    let url = recordURL(id)
    return try exists(url) ? read(url) : nil
  }

  public func index() throws(StoreFailure) -> [Record.IndexRow] {
    guard exists(directory) else { return [] }
    let stored = try storedRows()
    var unreadable: [Record.IndexRow] = []
    let rows = try rows(correcting: stored, unreadable: &unreadable)
    // The rows are right also when they cannot be written now.
    if rows != stored { try? writeIndex(rows) }
    return rows + unreadable
  }

  /// There is a folder. Also on a locked phone.
  public func hasFiles() -> Bool { exists(directory) }

  /// Afterwards nothing of the record is left, neither its file nor its row. False when there was
  /// nothing before either.
  @discardableResult
  public func delete(id: UUID) throws(StoreFailure) -> Bool {
    guard exists(directory) else { return false }
    let hadFile = exists(recordURL(id))
    try remove(recordURL(id))
    do {
      let stored = try storedRows()
      try writeIndex(rows(correcting: stored))
      return hadFile || stored?.contains { $0.id == id } == true
    } catch {
      // The row can still be in there. Without an index the next call makes a new one.
      try remove(indexURL)
      return hadFile
    }
  }

  /// Removes the folder. False when there was no record in it.
  @discardableResult
  public func deleteAll() throws(StoreFailure) -> Bool {
    let hadRecords = (try? recordIDs())?.isEmpty == false
    try remove(directory)
    return hadRecords
  }

  // MARK: - Private

  /// The end of the name of a file that is still being written.
  private static var unfinished: String { "unfinished" }

  private var indexURL: URL { directory.appendingPathComponent("index.json") }

  private func recordURL(_ id: UUID) -> URL {
    directory.appendingPathComponent("\(id.uuidString).json")
  }

  private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

  /// Does nothing when there is nothing.
  private func remove(_ url: URL) throws(StoreFailure) {
    guard exists(url) else { return }
    do { try FileManager.default.removeItem(at: url) } catch {
      log.failure("delete failed", (error as NSError).code)
      throw .writeFailed
    }
  }

  private func prepareDirectory() throws(StoreFailure) {
    do {
      try FileManager.default.createDirectory(
        at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.complete])
      try Self.excludeFromBackup(directory)
    } catch {
      log.failure("directory setup failed", (error as NSError).code)
      throw Self.isLocked(error) ? .locked : .writeFailed
    }
  }

  /// The file takes its place when it is complete, protected and excluded from backup. So there is
  /// the old content or the new, whatever fails, and also when the app ends in between.
  private func write(_ data: Data, to url: URL) throws(StoreFailure) {
    let unfinished = url.appendingPathExtension(Self.unfinished)
    do {
      try data.write(to: unfinished, options: .completeFileProtection)
      try Self.excludeFromBackup(unfinished)
      try Self.excludeFromBackup(directory)
      guard rename(unfinished.path, url.path) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
      }
    } catch {
      log.failure("write failed", (error as NSError).code)
      try? remove(unfinished)
      throw Self.isLocked(error) ? .locked : .writeFailed
    }
  }

  /// Nothing else keeps the app from a file in its own folder.
  private static func isLocked(_ error: any Error) -> Bool {
    if let error = error as? POSIXError { return error.code == .EPERM || error.code == .EACCES }
    let error = error as NSError
    return error.domain == NSCocoaErrorDomain
      && [NSFileReadNoPermissionError, NSFileWriteNoPermissionError].contains(error.code)
  }

  private func readData(_ url: URL) throws(StoreFailure) -> Data {
    do { return try Data(contentsOf: url) } catch {
      log.failure("read failed", (error as NSError).code)
      throw Self.isLocked(error) ? .locked : .readFailed
    }
  }

  private func read(_ url: URL) throws(StoreFailure) -> Record {
    let data = try readData(url)
    do { return try JSONDecoder().decode(Record.self, from: data) } catch {
      log.failure("record decode failed")
      throw .damaged
    }
  }

  /// What index.json says. nil when there is none, or one that cannot be decoded. Locked: throws.
  private func storedRows() throws(StoreFailure) -> [Record.IndexRow]? {
    guard exists(indexURL) else { return nil }
    do {
      return try JSONDecoder().decode([Record.IndexRow].self, from: readData(indexURL))
    } catch StoreFailure.locked {
      throw .locked
    } catch {
      log.failure("index broken, rebuilding")
      return nil
    }
  }

  /// `stored` without the rows whose record is gone, and with a row for each record that had none.
  /// Locked: throws.
  private func rows(
    correcting stored: [Record.IndexRow]?
  ) throws(StoreFailure) -> [Record.IndexRow] {
    var unreadable: [Record.IndexRow] = []
    return try rows(correcting: stored, unreadable: &unreadable)
  }

  /// `unreadable` gets the rows of the records that have none of their own.
  private func rows(
    correcting stored: [Record.IndexRow]?, unreadable: inout [Record.IndexRow]
  ) throws(StoreFailure) -> [Record.IndexRow] {
    var missing = try recordIDs()
    var rows = (stored ?? []).filter { missing.remove($0.id) != nil }
    for id in missing.sorted(by: { $0.uuidString < $1.uuidString }) {
      let url = recordURL(id)
      do { rows.append(try read(url).indexRow) } catch {
        if error == .locked { throw .locked }
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        let modified = values?.contentModificationDate ?? .distantPast
        if let row = Record.unreadableRow(id: id, modified: modified) { unreadable.append(row) }
      }
    }
    return rows
  }

  /// The records in the folder. What is left of a file that was never finished goes: only one call
  /// at a time is in here, so nobody is writing it now.
  private func recordIDs() throws(StoreFailure) -> Set<UUID> {
    let files: [URL]
    do {
      files = try FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)
    } catch {
      log.failure("list failed", (error as NSError).code)
      throw Self.isLocked(error) ? .locked : .readFailed
    }
    for file in files where file.pathExtension == Self.unfinished { try? remove(file) }
    return Set(
      files.filter { $0.pathExtension == "json" }
        .compactMap { UUID(uuidString: $0.deletingPathExtension().lastPathComponent) })
  }

  private func writeIndex(_ rows: [Record.IndexRow]) throws(StoreFailure) {
    let data: Data
    do { data = try JSONEncoder().encode(rows) } catch {
      log.failure("encode failed")
      throw .writeFailed
    }
    try write(data, to: indexURL)
  }

  private static func excludeFromBackup(_ url: URL) throws {
    var url = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
  }
}
