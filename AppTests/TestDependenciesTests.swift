import Foundation
import Testing

@testable import Brevhjelp

/// What a crashed run has left goes with the next run, and nothing else (P177).
@MainActor struct TestDependenciesTests {
  @Test func onlyWhatAnEarlierRunHasLeftIsRemoved() throws {
    let files = FileManager.default
    let place = files.temporaryDirectory.appending(path: "Leftovers-\(UUID().uuidString)")
    defer { try? files.removeItem(at: place) }
    let (temporary, preferences) = (
      place.appending(path: "tmp"), place.appending(path: "Preferences")
    )
    let start = Date.now
    let (old, new) = (start.addingTimeInterval(-3600), start.addingTimeInterval(1))
    func date(_ url: URL, _ date: Date) throws {
      try files.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }
    func makeFolder(_ name: String, _ changed: Date, isLocked: Bool = false) throws {
      let history = temporary.appending(path: name).appending(path: "History")
      try files.createDirectory(at: history, withIntermediateDirectories: true)
      try Data("x".utf8).write(to: history.appending(path: "index.json"))
      if isLocked {
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: history.path)
      }
      try date(temporary.appending(path: name), changed)
    }
    func makeStore(_ name: String, _ changed: Date) throws {
      try files.createDirectory(at: preferences, withIntermediateDirectories: true)
      try Data("x".utf8).write(to: preferences.appending(path: name))
      try date(preferences.appending(path: name), changed)
    }
    let (left, kept) = (UUID().uuidString, UUID().uuidString)
    try makeFolder("BrevhjelpTests-\(left)", old)
    try makeFolder("BrevhjelpTests-\(UUID().uuidString)", old, isLocked: true)
    try makeFolder("BrevhjelpTests-\(kept)", new)
    try makeFolder("Scans-\(left)", old)
    try makeStore("BrevhjelpTests.\(left).plist", old)
    try makeStore("BrevhjelpTests.\(kept).plist", new)
    try makeStore("com.example.brevhjelp.plist", old)

    TestDependencies.removeLeftovers(in: temporary, preferences: preferences, before: start)

    func names(_ place: URL) throws -> Set<String> {
      Set(try files.contentsOfDirectory(atPath: place.path))
    }
    #expect(try names(temporary) == ["BrevhjelpTests-\(kept)", "Scans-\(left)"])
    #expect(
      try names(preferences) == ["BrevhjelpTests.\(kept).plist", "com.example.brevhjelp.plist"])
  }

  /// A second test does not take away what the first one still uses.
  @Test func aRunningTestKeepsWhatIsItsOwn() throws {
    let first = try TestDependencies()
    first.defaults.set(true, forKey: "historyEnabled")
    let second = try TestDependencies()
    #expect(FileManager.default.fileExists(atPath: first.scratch.path))
    #expect(first.stored.count == 1)
    #expect(second.stored.isEmpty)
  }
}
