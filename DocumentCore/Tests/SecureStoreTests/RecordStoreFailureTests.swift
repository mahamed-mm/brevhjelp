import Foundation
import Testing

@testable import SecureStore

/// What is on the disk after a save or a delete that did not end well, and what the next read
/// makes of it. A folder or a file without permissions stands for a locked phone: the simulator
/// has no Data Protection, and the store hears the same error.
@Suite struct RecordStoreFailureTests {
  private let dir = tempDir()
  private var index: URL { dir.appendingPathComponent("index.json") }
  private func file(_ id: UUID) -> URL { dir.appendingPathComponent("\(id.uuidString).json") }

  private let a = Rec(id: UUID(), title: "title-a", body: "body-a")
  private let b = Rec(id: UUID(), title: "title-b", body: "body-b")

  /// A folder with `a` and `b`, and a store that has just been opened on it.
  private func stored() async throws -> RecordStore<Rec> {
    let store = RecordStore<Rec>(directory: dir)
    try await store.save(a)
    try await store.save(b)
    return RecordStore<Rec>(directory: dir)
  }

  /// Everything in the folder, by name.
  private func contents() throws -> [String: Data] {
    try FileManager.default.contentsOfDirectory(atPath: dir.path).reduce(into: [:]) {
      $0[$1] = (try? Data(contentsOf: dir.appendingPathComponent($1))) ?? Data()
    }
  }

  private func holds(_ text: String) throws -> Bool {
    try contents().values.contains { $0.range(of: Data(text.utf8)) != nil }
  }

  private func permit(_ mode: Int, _ url: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
  }

  /// A folder where index.json belongs: no index can be written.
  private func blockIndex() throws {
    try FileManager.default.removeItem(at: index)
    try FileManager.default.createDirectory(at: index, withIntermediateDirectories: false)
  }

  private func isExcludedFromBackup(_ url: URL) throws -> Bool? {
    try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
  }

  // MARK: A save that fails

  @Test func overwriteIsRolledBackWhenIndexFails() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try blockIndex()
    let before = try contents()
    var new = a
    new.title = "title-new"
    new.body = "body-new"
    await #expect(throws: StoreFailure.writeFailed) { try await store.save(new) }
    #expect(try await store.load(id: a.id)?.body == "body-a")
    #expect(try contents() == before)
    #expect(try isExcludedFromBackup(file(a.id)) == true)
  }

  @Test func aNewRecordIsRolledBackWhenIndexFails() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try blockIndex()
    let before = try contents()
    await #expect(throws: StoreFailure.writeFailed) {
      try await store.save(Rec(id: UUID(), title: "title-c", body: "body-c"))
    }
    #expect(try contents() == before)
  }

  @Test func aSaveOnALockedPhoneSaysSoAndChangesNothing() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    let before = try contents()
    let c = Rec(id: UUID(), title: "title-c", body: "body-c")
    try permit(0o500, dir)
    await #expect(throws: StoreFailure.locked) { try await store.save(c) }
    try permit(0o700, dir)
    #expect(try contents() == before)
    try await store.save(c)
    #expect(try await store.index() == [a.indexRow, b.indexRow, c.indexRow])
  }

  /// Before the first save there is no folder, and it cannot be made either.
  @Test func aFolderThatCannotBeMadeOnALockedPhoneSaysSo() async throws {
    let parent = tempDir()
    defer { cleanup(parent) }
    try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
    let store = RecordStore<Rec>(directory: parent.appendingPathComponent("History"))
    try permit(0o500, parent)
    await #expect(throws: StoreFailure.locked) { try await store.save(a) }
    try permit(0o700, parent)
    try await store.save(a)
    #expect(try await store.index() == [a.indexRow])
  }

  /// Only content that cannot be decoded is damaged. A file that cannot be read now may be whole.
  @Test func aRecordIsDamagedOnlyWhenItsContentIs() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try Data("garbage".utf8).write(to: file(a.id))
    await #expect(throws: StoreFailure.damaged) { try await store.load(id: a.id) }
    try FileManager.default.removeItem(at: file(b.id))
    try FileManager.default.createDirectory(at: file(b.id), withIntermediateDirectories: false)
    await #expect(throws: StoreFailure.readFailed) { try await store.load(id: b.id) }
  }

  /// The index cannot be read, so nobody knows which rows it has: it is not replaced.
  @Test func aLockedIndexIsNotABrokenOne() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try permit(0o000, index)
    await #expect(throws: StoreFailure.locked) { try await store.index() }
    await #expect(throws: StoreFailure.locked) {
      try await store.save(Rec(id: UUID(), title: "title-c", body: "body-c"))
    }
    try permit(0o600, index)
    #expect(try contents().count == 3)
    #expect(try await store.index() == [a.indexRow, b.indexRow])
  }

  /// Without an index the records are read. One that is locked now would be missing in a new index.
  @Test func anIndexIsNotMadeWhileARecordIsLocked() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try FileManager.default.removeItem(at: index)
    try permit(0o000, file(a.id))
    await #expect(throws: StoreFailure.locked) { try await store.index() }
    #expect(!FileManager.default.fileExists(atPath: index.path))
    try permit(0o600, file(a.id))
    #expect(try await store.index().count == 2)
  }

  @Test func anyOtherFailureIsNotCalledLocked() async throws {
    defer { cleanup(dir) }
    try Data("x".utf8).write(to: dir)
    let store = RecordStore<Rec>(directory: dir)
    await #expect(throws: StoreFailure.writeFailed) { try await store.save(a) }
  }

  // MARK: An index that is not right

  @Test(arguments: ["garbage", "", "[]", nil])
  func corruptIndexHealsOnRead(text: String?) async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    if let text {
      try Data(text.utf8).write(to: index)
    } else {
      try FileManager.default.removeItem(at: index)
    }
    let rows = try await store.index()
    #expect(rows.count == 2)
    #expect(rows.contains(a.indexRow))
    #expect(rows.contains(b.indexRow))
    // On the disk too, with the same protection as before.
    #expect(try JSONDecoder().decode([Row].self, from: Data(contentsOf: index)) == rows)
    #expect(try isExcludedFromBackup(index) == true)
  }

  /// The rows are returned also when the healed index cannot be written.
  @Test func anIndexThatCannotBeWrittenStillReads() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try blockIndex()
    #expect(try await Set(store.index().map(\.title)) == ["title-a", "title-b"])
  }

  @Test func readingAGoodIndexWritesNothing() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    let before = try FileManager.default.attributesOfItem(atPath: index.path)
    #expect(try await store.index() == [a.indexRow, b.indexRow])
    let after = try FileManager.default.attributesOfItem(atPath: index.path)
    #expect(
      before[.systemFileNumber] as? Int == after[.systemFileNumber] as? Int)
  }

  // MARK: The app ended in the middle

  /// After the record was written and before its row was.
  @Test func aRecordWithoutARowGetsOne() async throws {
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    try await store.save(a)
    let older = try Data(contentsOf: index)
    try await store.save(b)
    try older.write(to: index)
    #expect(try await RecordStore<Rec>(directory: dir).index() == [a.indexRow, b.indexRow])
  }

  /// After a record was deleted and before its row was.
  @Test func aRowWithoutARecordGoes() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try FileManager.default.removeItem(at: file(a.id))
    #expect(try await store.index() == [b.indexRow])
    #expect(try !holds("title-a"))
  }

  /// In the middle of writing a file: what there is of it is not a record, and it does not stay.
  @Test func anUnfinishedFileGoes() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    for name in ["\(UUID().uuidString).json", "index.json"] {
      try Data("half-written".utf8).write(to: dir.appendingPathComponent("\(name).unfinished"))
    }
    #expect(try await store.index() == [a.indexRow, b.indexRow])
    #expect(try !holds("half-written"))
    #expect(try contents().count == 3)
  }

  // MARK: Deleting

  @Test func deletingSaysWhetherThereWasSomething() async throws {
    defer { cleanup(dir) }
    #expect(try await !RecordStore<Rec>(directory: dir).delete(id: a.id))
    let store = try await stored()
    #expect(try await store.delete(id: a.id))
    #expect(try await !store.delete(id: a.id))
    // Only a row is left.
    try FileManager.default.removeItem(at: file(b.id))
    #expect(try await store.delete(id: b.id))
    #expect(try await !store.deleteAll())
    #expect(try await !store.deleteAll())
    try await store.save(a)
    #expect(try await store.deleteAll())
  }

  /// A record that cannot be decoded gets the row its type has for that, once.
  @Test func anUnreadableRecordCanHaveARow() async throws {
    defer { cleanup(dir) }
    let store = RecordStore<Listed>(directory: dir)
    let id = UUID()
    try await store.save(Listed(id: UUID(), title: "title-a"))
    try Data("garbage".utf8).write(to: file(id))
    let written = Date(timeIntervalSince1970: 1_700_000_000)
    try FileManager.default.setAttributes(
      [.modificationDate: written], ofItemAtPath: file(id).path)
    let rows = try await store.index()
    #expect(rows.count == 2)
    #expect(rows.last == Row(id: id, title: "\(written.timeIntervalSince1970)"))
    #expect(try await RecordStore<Listed>(directory: dir).index() == rows)
    #expect(try await store.delete(id: id))
    #expect(try await store.index() == [rows[0]])
  }

  /// A later version of the app can read it. The row that stood in for it is not kept anywhere.
  @Test func anUnreadableRecordHealsWhenItCanBeRead() async throws {
    defer { cleanup(dir) }
    let store = RecordStore<Listed>(directory: dir)
    let id = UUID()
    try await store.save(Listed(id: id, title: "title-a"))
    let whole = try Data(contentsOf: file(id))
    try Data("garbage".utf8).write(to: file(id))
    try FileManager.default.removeItem(at: index)
    #expect(try await store.index().map(\.title) != ["title-a"])
    // Other calls write the index too.
    let other = Listed(id: UUID(), title: "title-b")
    try await store.save(other)
    #expect(try await store.index().count == 2)
    try whole.write(to: file(id))
    #expect(try await Set(store.index().map(\.title)) == ["title-a", "title-b"])
  }

  /// The record went and its row did not. Deleting it again takes the row too.
  @Test func deletingAgainTakesWhatIsLeft() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try FileManager.default.removeItem(at: file(a.id))
    try await store.delete(id: a.id)
    #expect(try !holds("title-a"))
    #expect(try await store.index() == [b.indexRow])
  }

  /// A row cannot be taken out of an index that cannot be read. The index goes instead, and is
  /// made again from the records.
  @Test func nothingOfADeletedRecordStaysInALockedIndex() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try permit(0o000, index)
    try await store.delete(id: a.id)
    #expect(try contents().keys.sorted() == ["\(b.id.uuidString).json"])
    #expect(try await store.index() == [b.indexRow])
  }

  @Test func aDeleteThatFailsLeavesTheRecordAndItsRow() async throws {
    defer { cleanup(dir) }
    let store = try await stored()
    try permit(0o500, dir)
    await #expect(throws: StoreFailure.self) { try await store.delete(id: a.id) }
    await #expect(throws: StoreFailure.self) { try await store.deleteAll() }
    try permit(0o700, dir)
    #expect(try await store.load(id: a.id)?.body == "body-a")
    #expect(try await store.index() == [a.indexRow, b.indexRow])
  }
}

/// Has a row also when it cannot be read.
private struct Listed: StorableRecord {
  var id: UUID
  var title: String
  var indexRow: Row { Row(id: id, title: title) }
  static func unreadableRow(id: UUID, modified: Date) -> Row? {
    Row(id: id, title: "\(modified.timeIntervalSince1970)")
  }
}
