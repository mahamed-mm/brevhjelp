import DiagnosticLog
import Foundation

/// A record the store can hold. The store knows nothing about letters.
public protocol StorableRecord: Codable, Sendable {
  associatedtype IndexRow: Codable, Sendable, Equatable
  var id: UUID { get }
  var indexRow: IndexRow { get }
}

public enum StoreFailure: Error, Sendable {
  case writeFailed, readFailed, locked
}

/// One JSON file per record (`<uuid>.json`) plus `index.json`, all device-only:
/// complete file protection and backup exclusion on the directory and on every file,
/// re-applied after every write (an atomic write creates a new file).
public actor RecordStore<Record: StorableRecord> {
  private let directory: URL
  private let log = Log(category: "SecureStore")

  public init(directory: URL) {
    self.directory = directory
  }

  public func save(_ record: Record) throws(StoreFailure) {
    try prepareDirectory()
    let data: Data
    do { data = try JSONEncoder().encode(record) } catch {
      log.failure("encode failed")
      throw .writeFailed
    }
    let url = recordURL(record.id)
    let existed = FileManager.default.fileExists(atPath: url.path)
    let oldRow = existed ? (try? read(url))?.indexRow : nil
    try write(data, to: url)
    do {
      if existed && oldRow == nil {
        try rebuildIndex()  // the old row cannot be identified
      } else {
        try updateIndex(removing: oldRow, adding: record.indexRow)
      }
    } catch {
      // Keep record files and index consistent: a new record whose row was not written is removed.
      if !existed { try? FileManager.default.removeItem(at: url) }
      throw error
    }
  }

  public func load(id: UUID) throws(StoreFailure) -> Record? {
    let url = recordURL(id)
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try read(url)
  }

  public func index() throws(StoreFailure) -> [Record.IndexRow] {
    let url = indexURL
    guard FileManager.default.fileExists(atPath: url.path) else { return [] }
    let data = try readData(url)
    do { return try JSONDecoder().decode([Record.IndexRow].self, from: data) } catch {
      log.failure("index decode failed")
      throw .readFailed
    }
  }

  public func delete(id: UUID) throws(StoreFailure) {
    let url = recordURL(id)
    var oldRow: Record.IndexRow?
    var unknownRow = false
    if FileManager.default.fileExists(atPath: url.path) {
      oldRow = (try? read(url))?.indexRow
      unknownRow = oldRow == nil
      do { try FileManager.default.removeItem(at: url) } catch {
        log.failure("delete failed")
        throw .writeFailed
      }
    }
    guard FileManager.default.fileExists(atPath: directory.path) else { return }
    if unknownRow {
      try rebuildIndex()
    } else if let oldRow {
      try updateIndex(removing: oldRow, adding: nil)
    }
  }

  public func deleteAll() throws(StoreFailure) {
    guard FileManager.default.fileExists(atPath: directory.path) else { return }
    do { try FileManager.default.removeItem(at: directory) } catch {
      log.failure("delete all failed")
      throw .writeFailed
    }
  }

  // MARK: - Private

  private var indexURL: URL { directory.appendingPathComponent("index.json") }

  private func recordURL(_ id: UUID) -> URL {
    directory.appendingPathComponent("\(id.uuidString).json")
  }

  private func prepareDirectory() throws(StoreFailure) {
    do {
      try FileManager.default.createDirectory(
        at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.complete])
      try Self.excludeFromBackup(directory)
    } catch {
      log.failure("directory setup failed")
      throw .writeFailed
    }
  }

  private func write(_ data: Data, to url: URL) throws(StoreFailure) {
    do {
      try data.write(to: url, options: [.atomic, .completeFileProtection])
      try Self.excludeFromBackup(url)
      try Self.excludeFromBackup(directory)
    } catch {
      let code = (error as NSError).code
      log.failure("write failed", code)
      throw .writeFailed
    }
  }

  private func readData(_ url: URL) throws(StoreFailure) -> Data {
    do { return try Data(contentsOf: url) } catch {
      let ns = error as NSError
      if ns.domain == NSCocoaErrorDomain, ns.code == NSFileReadNoPermissionError {
        log.failure("read locked")
        throw .locked
      }
      log.failure("read failed", ns.code)
      throw .readFailed
    }
  }

  private func read(_ url: URL) throws(StoreFailure) -> Record {
    let data = try readData(url)
    do { return try JSONDecoder().decode(Record.self, from: data) } catch {
      log.failure("record decode failed")
      throw .readFailed
    }
  }

  /// Reads index.json. Missing or corrupt: rebuilt from the readable records. Locked: throws.
  private func currentRows() throws(StoreFailure) -> (rows: [Record.IndexRow], rebuilt: Bool) {
    if FileManager.default.fileExists(atPath: indexURL.path) {
      do {
        let data = try readData(indexURL)
        if let rows = try? JSONDecoder().decode([Record.IndexRow].self, from: data) {
          return (rows, false)
        }
        log.failure("index corrupt, rebuilding")
      } catch .locked {
        throw .locked
      } catch {
        log.failure("index unreadable, rebuilding")
      }
    }
    return (try readableRows(), true)
  }

  private func updateIndex(removing old: Record.IndexRow?, adding new: Record.IndexRow?)
    throws(StoreFailure)
  {
    var (rows, rebuilt) = try currentRows()
    // A rebuild already reflects the record files, so there is nothing to add or remove.
    if rebuilt { return try writeIndex(rows) }
    if let old, let at = rows.firstIndex(of: old) { rows.remove(at: at) }
    if let new { rows.append(new) }
    try writeIndex(rows)
  }

  private func rebuildIndex() throws(StoreFailure) {
    try writeIndex(try readableRows())
  }

  /// Rows of every readable record; unreadable ones are skipped. A locked device is not a skip.
  private func readableRows() throws(StoreFailure) -> [Record.IndexRow] {
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else {
      log.failure("list failed")
      throw .readFailed
    }
    var rows: [Record.IndexRow] = []
    for name in names.sorted() where name.hasSuffix(".json") && name != "index.json" {
      do {
        rows.append(try read(directory.appendingPathComponent(name)).indexRow)
      } catch .locked {
        throw .locked
      } catch {
        log.failure("skipped unreadable record")
      }
    }
    return rows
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
