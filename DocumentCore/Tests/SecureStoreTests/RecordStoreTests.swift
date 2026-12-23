import Foundation
import Testing

@testable import SecureStore

struct Row: Codable, Sendable, Equatable, Identifiable {
  var id: UUID
  var title: String
}

struct Rec: StorableRecord {
  var id: UUID
  var title: String
  var body: String
  var indexRow: Row { Row(id: id, title: title) }
  enum CodingKeys: String, CodingKey { case id, title, body }
}

func tempDir() -> URL {
  FileManager.default.temporaryDirectory.appendingPathComponent(
    "SecureStoreTests-\(UUID().uuidString)")
}

func cleanup(_ url: URL) { try? FileManager.default.removeItem(at: url) }

let isSimulator: Bool = {
  #if targetEnvironment(simulator)
    true
  #else
    false
  #endif
}()

@Suite struct RecordStoreTests {
  @Test func savedFilesAreExcludedFromBackup() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let rec = Rec(id: UUID(), title: "t", body: "b")
    try await store.save(rec)
    for url in [
      dir, dir.appendingPathComponent("index.json"),
      dir.appendingPathComponent("\(rec.id.uuidString).json"),
    ] {
      #expect(
        try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }
  }

  @Test(
    .enabled(
      if: !isSimulator,
      "The simulator does not report Data Protection; Gate 8 runs this on a phone."))
  func savedFilesHaveCompleteProtection() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let rec = Rec(id: UUID(), title: "t", body: "b")
    try await store.save(rec)
    // The directory too (review T14b): its class is the default for files created in it.
    for url in [
      dir, dir.appendingPathComponent("index.json"),
      dir.appendingPathComponent("\(rec.id.uuidString).json"),
    ] {
      #expect(try url.resourceValues(forKeys: [.fileProtectionKey]).fileProtection == .complete)
    }
  }

  @Test func indexHoldsOnlyIndexRows() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let rec = Rec(id: UUID(), title: "t", body: "secret-body")
    try await store.save(rec)
    let data = try Data(contentsOf: dir.appendingPathComponent("index.json"))
    #expect(try JSONDecoder().decode([Row].self, from: data) == [rec.indexRow])
    let raw = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    #expect(Set(raw[0].keys) == ["id", "title"])
    #expect(try await store.index() == [rec.indexRow])
    #expect(try await store.load(id: rec.id)?.body == "secret-body")
  }

  @Test func deleteAllRemovesDirectory() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    try await store.save(Rec(id: UUID(), title: "t", body: "b"))
    try await store.deleteAll()
    #expect(!FileManager.default.fileExists(atPath: dir.path))
    #expect(try await store.index().isEmpty)
  }

  @Test func deleteOneRemovesFileAndRow() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let a = Rec(id: UUID(), title: "a", body: "1")
    let b = Rec(id: UUID(), title: "b", body: "2")
    try await store.save(a)
    try await store.save(b)
    try await store.delete(id: a.id)
    #expect(
      !FileManager.default.fileExists(
        atPath: dir.appendingPathComponent("\(a.id.uuidString).json").path))
    #expect(try await store.index() == [b.indexRow])
    #expect(try await store.load(id: a.id) == nil)
  }

  @Test func rewriteKeepsAttributes() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let id = UUID()
    try await store.save(Rec(id: id, title: "one", body: "b"))
    try await store.save(Rec(id: id, title: "two", body: "b"))
    for url in [
      dir, dir.appendingPathComponent("index.json"),
      dir.appendingPathComponent("\(id.uuidString).json"),
    ] {
      #expect(
        try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }
    #expect(try await store.index() == [Row(id: id, title: "two")])
    if !isSimulator {
      let v = try dir.appendingPathComponent("\(id.uuidString).json").resourceValues(forKeys: [
        .fileProtectionKey
      ])
      #expect(v.fileProtection == .complete)
    }
  }

  @Test func corruptRecordDoesNotBlockSave() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    try await store.save(Rec(id: UUID(), title: "a", body: "1"))
    try Data("garbage".utf8).write(to: dir.appendingPathComponent("\(UUID().uuidString).json"))
    let b = Rec(id: UUID(), title: "b", body: "2")
    try await store.save(b)
    #expect(try await store.index().contains(b.indexRow))
    #expect(try await store.load(id: b.id)?.body == "2")
  }

  @Test func corruptRecordDoesNotBlockDelete() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let a = Rec(id: UUID(), title: "a", body: "1")
    let b = Rec(id: UUID(), title: "b", body: "2")
    try await store.save(a)
    try await store.save(b)
    try Data("garbage".utf8).write(to: dir.appendingPathComponent("\(UUID().uuidString).json"))
    try await store.delete(id: a.id)
    #expect(
      !FileManager.default.fileExists(
        atPath: dir.appendingPathComponent("\(a.id.uuidString).json").path))
    #expect(try await store.index() == [b.indexRow])
    // A corrupt record can itself be deleted by id.
    let bad = UUID()
    try Data("garbage".utf8).write(to: dir.appendingPathComponent("\(bad.uuidString).json"))
    try await store.delete(id: bad)
    #expect(
      !FileManager.default.fileExists(
        atPath: dir.appendingPathComponent("\(bad.uuidString).json").path))
    #expect(try await store.index() == [b.indexRow])
  }

  @Test func missingIndexRebuiltFromReadableRecords() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    let a = Rec(id: UUID(), title: "a", body: "1")
    let b = Rec(id: UUID(), title: "b", body: "2")
    try await store.save(a)
    try await store.save(b)
    try Data("garbage".utf8).write(to: dir.appendingPathComponent("\(UUID().uuidString).json"))
    try FileManager.default.removeItem(at: dir.appendingPathComponent("index.json"))
    let c = Rec(id: UUID(), title: "c", body: "3")
    try await store.save(c)
    let rows = try await store.index()
    #expect(Set(rows.map(\.id)) == [a.id, b.id, c.id])
    #expect(rows.count == 3)
  }

  @Test func saveKeepsIndexConsistentAfterFailure() async throws {
    let dir = tempDir()
    defer { cleanup(dir) }
    let store = RecordStore<Rec>(directory: dir)
    try await store.save(Rec(id: UUID(), title: "a", body: "1"))
    // A directory where index.json belongs makes the index write fail deterministically.
    let indexURL = dir.appendingPathComponent("index.json")
    try FileManager.default.removeItem(at: indexURL)
    try FileManager.default.createDirectory(at: indexURL, withIntermediateDirectories: false)
    let b = Rec(id: UUID(), title: "b", body: "2")
    await #expect(throws: StoreFailure.self) { try await store.save(b) }
    #expect(
      !FileManager.default.fileExists(
        atPath: dir.appendingPathComponent("\(b.id.uuidString).json").path))
  }
}
