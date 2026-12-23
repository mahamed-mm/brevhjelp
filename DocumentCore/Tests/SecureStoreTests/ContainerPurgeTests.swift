import Foundation
import Testing

@testable import SecureStore

@Suite struct ContainerPurgeTests {
  @Test func purgeScratchEmptiesCachesAndTmp() throws {
    let root = tempDir()
    defer { cleanup(root) }
    let caches = root.appendingPathComponent("Caches")
    let tmp = root.appendingPathComponent("tmp")
    for dir in [caches, tmp] {
      try FileManager.default.createDirectory(
        at: dir.appendingPathComponent("sub"), withIntermediateDirectories: true)
      try Data("x".utf8).write(to: dir.appendingPathComponent("a.bin"))
      try Data("y".utf8).write(to: dir.appendingPathComponent("sub/b.bin"))
    }
    try ContainerPurge.purgeScratch(directories: [caches, tmp])
    for dir in [caches, tmp] {
      #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }
  }

  /// What the app gives when it launches.
  @Test func theScratchFoldersAreCachesAndTmp() {
    let names = ContainerPurge.scratchDirectories().map(\.lastPathComponent)
    #expect(names.first == "Caches")
    #expect(names.count == 2)
    #expect(ContainerPurge.scratchDirectories().last == FileManager.default.temporaryDirectory)
  }

  @Test func purgeEverythingLeavesNoHistoryAndEmptyDefaults() async throws {
    let root = tempDir()
    defer { cleanup(root) }
    let history = root.appendingPathComponent("History")
    let tmp = root.appendingPathComponent("tmp")
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    try Data("x".utf8).write(to: tmp.appendingPathComponent("a.bin"))
    let store = RecordStore<Rec>(directory: history)
    try await store.save(Rec(id: UUID(), title: "t", body: "b"))

    let domain = "SecureStoreTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defaults.set("so", forKey: "language")
    defaults.set(3, forKey: "counter")
    #expect(!defaults.persistentDomain(forName: domain)!.isEmpty)

    ContainerPurge.purgeEverything(
      historyDirectory: history, scratchDirectories: [tmp],
      urlCache: URLCache(memoryCapacity: 1024, diskCapacity: 0),
      defaults: defaults, defaultsDomain: domain)

    #expect(!FileManager.default.fileExists(atPath: history.path))
    #expect(try FileManager.default.contentsOfDirectory(atPath: tmp.path).isEmpty)
    #expect((defaults.persistentDomain(forName: domain) ?? [:]).isEmpty)
    defaults.removePersistentDomain(forName: domain)
  }
}
