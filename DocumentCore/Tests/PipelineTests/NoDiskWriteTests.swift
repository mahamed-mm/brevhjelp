import ExplainClient
import Foundation
import LetterSchema
import Redaction
import TestMaterial
import Testing

/// Architecture 9.4: with history off, the pipeline writes nothing to disk.
extension Pipeline {
  @Suite struct NoDiskWriteTests {
    enum Scenario: CaseIterable, CustomTestStringConvertible {
      case explained
      case cancelledMidFlight
      case serviceError

      var testDescription: String {
        switch self {
        case .explained: "explained"
        case .cancelledMidFlight: "cancelled mid-flight"
        case .serviceError: "HTTP 500"
        }
      }
    }

    /// Attempts per scenario. A write by the pipeline happens on every run; a stray write
    /// into a watched folder by another process is sporadic. So the file diff must be empty
    /// in at least one attempt, and a path that shows up every time fails the test.
    static let attempts = 3

    @Test(arguments: Scenario.allCases)
    func noDiskWriteDefaultPath(_ scenario: Scenario) async throws {
      var diffs: [[String]] = []
      for _ in 1...Self.attempts {
        let diff = try await attempt(scenario)
        diffs.append(diff)
        if diff.isEmpty { break }
      }
      // Compared by shape, so a file with a fresh random name in each attempt still counts
      // as the same path and cannot slip through the intersection.
      let shapes = diffs.map { Set($0.map(DiskSnapshot.shape)) }
      let persistent = shapes.dropFirst().reduce(shapes[0]) { $0.intersection($1) }
      #expect(persistent.isEmpty, "changed in every attempt: \(persistent.sorted())")
    }

    /// One run with fresh pages, number and stub. Checks that may not be retried (the
    /// scenario's outcome, this process's URLCache, letter content in changed files the diff
    /// does not count) are expected here; returns the diff of the watched paths.
    private func attempt(_ scenario: Scenario) async throws -> [String] {
      var rng = SystemRandomNumberGenerator()
      let number = GeneratedIDNumbers.fodselsnummer(using: &rng)
      let canary = NoContentInLogsTests.canary
      let pages = try L01.pages(idNumber: number, reference: canary)
      let mode: LocalStub.Mode =
        switch scenario {
        case .explained: .respond(status: 200, body: try L01.response())
        case .cancelledMidFlight: .hang
        case .serviceError: .respond(status: 500, body: Data("{}".utf8))
        }
      let stub = try await LocalStub(mode: mode)
      defer { stub.stop() }

      let before = try await DiskSnapshot.settled()
      let task = Task { try await Chain.run(pages, endpoint: stub.endpoint) }
      if scenario == .cancelledMidFlight {
        try await waitUntil { !stub.bodies.isEmpty }
        task.cancel()
      }
      let run = try await task.value
      // Settled too, so a late write (an async cache store, a background flush) still lands
      // in the "after" picture.
      let after = try await DiskSnapshot.settled()

      switch scenario {
      case .explained: #expect((try? run.result.get()) != nil)
      case .cancelledMidFlight: #expect(failure(of: run) == .cancelled)
      case .serviceError: #expect(failure(of: run) == .service)
      }
      // OCR read the canary, so a persisted request body would carry it.
      let carriesCanary = String(decoding: run.letter.request.body, as: UTF8.self).contains(canary)
      #expect(carriesCanary)
      #expect(after.urlCacheDiskUsage == before.urlCacheDiskUsage)
      // What the diff does not count must not hide letter content. Every changed file that is
      // exempt, or outside the watched set on the simulator (another process's folder: logd,
      // Siri, widgets, nsurlsessiond), is searched for this run's rendered number, which only
      // pre-redaction text holds, and for the canary and the redaction token, which a request
      // body or result would hold (rulings R42 and privacy review F1). The logd stores are
      // searched for the number only: logd copies this binary's string literals, the canary
      // and the token among them, into var/db/uuidtext (ruling R40). Counted, so a failure
      // prints nothing.
      let holdingContent = after.searchedChanges(since: before)
        .filter { path in
          let needles =
            DiskSnapshot.isLogStore(path) ? [number] : [number, canary, RedactedText.token]
          return DiskSnapshot.file(path, containsAnyOf: needles)
        }
        .count
      #expect(holdingContent == 0)
      return after.changes(since: before)
    }

    /// Review M6: the R37 Metal exemption matches the runner-relative path on the simulator
    /// and on a phone, and nothing else. Pure path logic, no pipeline run.
    @Test func metalExemptionIsRunnerRelative() {
      let exempt = [
        "Library/Caches/com.apple.dt.xctest.tool/com.apple.metal/functions.list",
        "Library/Caches/com.apple.dt.xctest.tool/com.apple.metal/libraries.list",
        "Library/Caches/com.example.DocumentCoreTests.xctrunner/com.apple.metal/functions.list",
        "Library/Caches/com.apple.metal/libraries.list",
      ]
      let notExempt = [
        "Library/Caches/com.apple.dt.xctest.tool/com.apple.metal/other.list",
        "Library/Caches/runner/com.apple.metal/functions.list.tmp",
        "Library/Caches/runner/nested/com.apple.metal/functions.list",
        "Library/Caches/runner/com.apple.metal/12345/functions.data",
        "Library/Application Support/runner/com.apple.metal/functions.list",
        "tmp/com.apple.metal/functions.list",
        "Library/Caches//com.apple.metal/functions.list",
        "Library/Caches/runner/functions.list",
      ]
      #expect(exempt.allSatisfy(DiskSnapshot.isExempt))
      #expect(!notExempt.contains(where: DiskSnapshot.isExempt))
    }

    /// The daemon exemption names two folders exactly; the app's own Application Support
    /// stores stay watched and counted.
    @Test func systemDaemonExemptionIsExact() {
      #expect(
        DiskSnapshot.isExempt(
          "Library/Application Support/UsageTrackingAgent/UsageTracking.sqlite-wal"))
      #expect(
        DiskSnapshot.isExempt(
          "Library/Application Support/com.apple.ap.promotedcontentd/APCS-TEMP/x.json"))
      #expect(!DiskSnapshot.isExempt("Library/Application Support/History/x"))
      #expect(!DiskSnapshot.isExempt("Library/Application Support/default.store"))
      #expect(!DiskSnapshot.isExempt("Library/Application Support/UsageTrackingAgentX/x"))
      #expect(!DiskSnapshot.isExempt("tmp/UsageTrackingAgent/x"))
    }

    /// Random temp names collapse to one shape; ordinary names are left alone.
    @Test func shapeCollapsesRandomTempNames() {
      #expect(DiskSnapshot.shape("tmp/tmpsqlitetruncatedbYsdZ1T") == "tmp/tmpsqlitetruncated")
      #expect(
        DiskSnapshot.shape("tmp/tmpsqlitetruncatedQ8x2Lpa-journal")
          == "tmp/tmpsqlitetruncated-journal")
      #expect(
        DiskSnapshot.shape("Library/Application Support/default.store")
          == "Library/Application Support/default.store")
      #expect(DiskSnapshot.shape("tmp/x.json") == "tmp/x.json")
      #expect(
        DiskSnapshot.shape("Library/Application Support/UsageTracking.sqlite-wal")
          == "Library/Application Support/UsageTracking.sqlite-wal")
      #expect(
        DiskSnapshot.shape("Library/Application Support/History/letters")
          == "Library/Application Support/History/letters")
    }

    /// The simulator's watched set is the folders an app container would hold, for this
    /// runner only; on a phone the home folder is the container and all of it is watched.
    /// Pure path logic, no pipeline run.
    @Test func watchedSetIsContainerShaped() {
      let id = "com.apple.dt.xctest.tool"
      let watched = [
        "tmp/x.json",
        "Documents/a",
        "Library/Application Support/default.store",
        "Library/Caches/com.apple.dt.xctest.tool/Cache.db",
        "Library/Preferences/com.apple.dt.xctest.tool.plist",
        "Library/Cookies/Cookies.binarycookies",
        "Library/HTTPStorages/com.apple.dt.xctest.tool/httpstorages.sqlite",
        "Library/Saved Application State/x.savedState/data.data",
        "Library/WebKit/com.apple.dt.xctest.tool/x",
      ]
      let notWatched = [
        "Library/Preferences/com.apple.apsd.plist",
        "Library/Caches/locationd/clients.plist",
        "Library/Caches/com.apple.dt.xctest.toolX/Cache.db",
        "Library/HTTPStorages/com.apple.other/httpstorages.sqlite",
        "Library/Biome/streams/restricted/Siri.SELFProcessedEvent/lock",
        "Library/com.apple.nsurlsessiond/x.plist",
        "Containers/Data/PluginKitPlugin/A/SystemData/com.apple.chrono/t",
        "var/db/diagnostics/logdata.statistics.0.txt",
        "tmpfile",
        "Library/Preferences/com.apple.dt.xctest.tool.plist.lock",
      ]
      #expect(watched.allSatisfy { DiskSnapshot.isWatched($0, bundleID: id, wholeHome: false) })
      #expect(!notWatched.contains { DiskSnapshot.isWatched($0, bundleID: id, wholeHome: false) })
      #expect(notWatched.allSatisfy { DiskSnapshot.isWatched($0, bundleID: id, wholeHome: true) })
      #expect(
        DiskSnapshot.isWatched(
          "Library/Preferences/no.example.app.plist", bundleID: id, wholeHome: false))
      #expect(DiskSnapshot.isLogStore("var/db/uuidtext/AB/CDEF"))
      #expect(!DiskSnapshot.isLogStore("var/db/other/x"))
    }

    /// Privacy review F3 and F4: in this process, the folders Foundation hands out for
    /// scratch, documents, app data and caches lie in the watched set, so the diff watches
    /// where writes would really land, and the runner has a bundle identifier to name them.
    @Test func foundationFoldersAreWatched() throws {
      try #require(Bundle.main.bundleIdentifier != nil, "runner has no bundle identifier")
      let home = URL(fileURLWithPath: NSHomeDirectory()).standardizedFileURL
        .resolvingSymlinksInPath()
      let fm = FileManager.default
      let folders: [URL] = [
        URL(fileURLWithPath: NSTemporaryDirectory()),
        try fm.url(
          for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false),
        try fm.url(
          for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        ),
        try fm.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
          .appendingPathComponent(DiskSnapshot.runnerID),
      ]
      for folder in folders {
        let path = folder.standardizedFileURL.resolvingSymlinksInPath().path
        try #require(
          path.hasPrefix(home.path + "/"), "outside the home folder: \(folder.lastPathComponent)")
        let relative = String(path.dropFirst(home.path.count + 1))
        #expect(DiskSnapshot.isWatched(relative + "/probe"), "not watched: \(relative)")
      }
    }

    private func failure(of run: ChainRun) -> ExplainFailure? {
      if case .failure(let f) = run.result { f } else { nil }
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
      let deadline = Date().addingTimeInterval(30)
      while !condition() {
        try #require(Date() < deadline, "stub never received the request")
        try await Task.sleep(for: .milliseconds(20))
      }
    }
  }
}

/// Every regular file under `NSHomeDirectory()` (on the simulator, the whole device data
/// folder) with its size and modification date, plus `URLCache.shared`'s disk usage.
///
/// Architecture 9.4 snapshots the app container. On a phone the test runner is an app and
/// its home folder is its container, so every path is watched. On the simulator a package
/// test process has no container: its home folder is the device data folder that every
/// system daemon shares. There the diff counts only the folders an app container would hold,
/// as this process sees them (`isWatched`), and every other changed file is searched for
/// the letter's content instead (founder decision 2026-12-21, after CI showed daemons on a
/// fresh simulator never stop writing outside them).
struct DiskSnapshot {
  struct Stamp: Equatable {
    let size: Int
    let modified: Date
  }

  /// Where a background URLSession would persist a request body (leak L6). Outside the
  /// watched set on the simulator; its changed files are searched for the canary and token.
  static let backgroundSessionFolder = "Library/com.apple.nsurlsessiond"

  /// True when the home folder is an app container (a phone), so all of it is watched.
  static var homeIsContainer: Bool {
    #if targetEnvironment(simulator)
      false
    #else
      true
    #endif
  }

  /// This runner's bundle identifier: the folder name its caches, HTTP storage and
  /// preferences use inside the device data folder.
  /// A missing identifier fails `foundationFoldersAreWatched` (privacy review F4).
  static let runnerID = Bundle.main.bundleIdentifier ?? "unknown-runner"

  /// Folders of the home folder that belong to this process, each with its reason. A path
  /// is watched when it equals one or lies under it.
  static func watchedRoots(bundleID: String) -> [(path: String, reason: String)] {
    [
      ("tmp", "NSTemporaryDirectory()"),
      ("Documents", "documentDirectory (leak L17)"),
      ("Library/Application Support", "applicationSupportDirectory: SwiftData, file stores"),
      ("Library/Caches/\(bundleID)", "cachesDirectory for this runner, URLCache's disk store (L5)"),
      ("Library/Preferences/\(bundleID).plist", "UserDefaults.standard (L13)"),
      ("Library/Cookies", "HTTPCookieStorage (L7)"),
      ("Library/HTTPStorages/\(bundleID)", "per-app HTTP storage (L7)"),
      ("Library/Saved Application State", "state restoration archives (L15)"),
      ("Library/WebKit/\(bundleID)", "web data stores, never used (S7)"),
    ]
  }

  /// Preference files of a named `UserDefaults` suite (`ContainerPurge` takes a domain;
  /// privacy review F2): any `Library/Preferences/<name>.plist` outside Apple's `com.apple.`
  /// namespace, where the system daemons keep theirs. The runner's own plist is a root above.
  static func isNonSystemPreferences(_ path: String) -> Bool {
    let prefix = "Library/Preferences/"
    guard path.hasPrefix(prefix), path.hasSuffix(".plist") else { return false }
    let name = path.dropFirst(prefix.count)
    return !name.contains("/") && !name.hasPrefix("com.apple.")
  }

  static func isWatched(_ path: String, bundleID: String, wholeHome: Bool) -> Bool {
    if wholeHome { return true }
    return isNonSystemPreferences(path)
      || watchedRoots(bundleID: bundleID).contains {
        path == $0.path || path.hasPrefix($0.path + "/")
      }
  }

  /// logd's stores, which hold copies of this binary's string literals (ruling R40).
  static func isLogStore(_ path: String) -> Bool {
    ["var/db/diagnostics", "var/db/uuidtext"].contains { path.hasPrefix($0 + "/") }
  }

  static func isWatched(_ path: String) -> Bool {
    isWatched(path, bundleID: runnerID, wholeHome: homeIsContainer)
  }

  /// Metal shader-cache index files of the test runner (ruling R37): `functions.list` and
  /// `libraries.list`, updated by the GPU stack the first time Vision runs in the process.
  /// Shader hashes only. Matched by their path relative to the runner's home folder,
  /// `Library/Caches/<runner folder>/com.apple.metal/<file>` (or directly under
  /// `Library/Caches/com.apple.metal/`), never by an absolute folder: on the simulator the
  /// runner folder is `com.apple.dt.xctest.tool`, on a phone the home folder is the runner
  /// app's container and the folder name is not known in advance (review M6). Like every
  /// exempt path, a changed file is still searched for the run's number.
  static let metalCacheIndexFiles: Set<String> = ["functions.list", "libraries.list"]

  static func isMetalCacheIndex(_ path: String) -> Bool {
    let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 4 || parts.count == 5, parts[0] == "Library", parts[1] == "Caches",
      let file = parts.last, metalCacheIndexFiles.contains(file)
    else { return false }
    return parts[parts.count - 2] == "com.apple.metal"
      && parts.dropLast().allSatisfy { !$0.isEmpty }
  }

  let files: [String: Stamp]
  let urlCacheDiskUsage: Int

  static func take() -> DiskSnapshot {
    // Read first: the first access opens the runner's own URLCache database, which is the
    // instrument's side effect and must land in the "before" picture, not in the diff.
    let urlCacheDiskUsage = URLCache.shared.currentDiskUsage
    let root = URL(fileURLWithPath: NSHomeDirectory()).standardizedFileURL
    let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
    var files: [String: Stamp] = [:]
    let walker = FileManager.default.enumerator(
      at: root, includingPropertiesForKeys: Array(keys), errorHandler: { _, _ in true })
    while let url = walker?.nextObject() as? URL {
      guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true
      else { continue }
      let path = String(url.standardizedFileURL.path.dropFirst(root.path.count + 1))
      files[path] = Stamp(
        size: values.fileSize ?? -1, modified: values.contentModificationDate ?? .distantPast)
    }
    return DiskSnapshot(files: files, urlCacheDiskUsage: urlCacheDiskUsage)
  }

  /// A snapshot taken once no watched, non-exempt path has changed for `quiet`. Used before
  /// the run (the pipeline has not started, so waiting hides nothing it does) and after it
  /// (so late writes by the run are caught, not missed).
  static func settled(
    quiet: Duration = .seconds(3), timeout: Duration = .seconds(600)
  ) async throws -> DiskSnapshot {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    var last = take()
    while true {
      try await Task.sleep(for: quiet)
      let next = take()
      let foreign = next.changes(since: last).count
      if foreign == 0 { return next }
      try #require(clock.now < deadline, "watched folders never settled (\(foreign) changes)")
      last = next
    }
  }

  /// Watched, non-exempt paths added, changed or removed since `before`, sorted.
  func changes(since before: DiskSnapshot) -> [String] {
    changed(since: before).filter { Self.isWatched($0) && !Self.isExempt($0) }
  }

  /// Changed paths the diff does not count (exempt, or not watched), searched for content.
  func searchedChanges(since before: DiskSnapshot) -> [String] {
    changed(since: before).filter { !Self.isWatched($0) || Self.isExempt($0) }
  }

  private func changed(since before: DiskSnapshot) -> [String] {
    let paths = Set(files.keys).union(before.files.keys)
    return paths.filter { files[$0] != before.files[$0] }.sorted()
  }

  /// True when the file at `path` (relative to the home folder) contains any of `needles`
  /// as UTF-8 or UTF-16LE bytes. A missing file contains nothing.
  static func file(_ path: String, containsAnyOf needles: [String]) -> Bool {
    let url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(path)
    guard let data = try? Data(contentsOf: url) else { return false }
    return needles.contains { needle in
      [needle.data(using: .utf8), needle.data(using: .utf16LittleEndian)]
        .compactMap { $0 }
        .contains { data.range(of: $0) != nil }
    }
  }

  /// Watched paths that may change during a run: only the Metal shader-cache index files.
  /// System daemons that write into the simulator's shared Application Support while the
  /// tests run (CI run 50929843748). Exact folders only; their files are still searched for
  /// letter content through `searchedChanges`.
  static let systemDaemonFolders = [
    "Library/Application Support/UsageTrackingAgent/",
    "Library/Application Support/com.apple.ap.promotedcontentd/",
  ]

  static func isSystemDaemonWrite(_ path: String) -> Bool {
    systemDaemonFolders.contains { path.hasPrefix($0) }
  }

  static func isExempt(_ path: String) -> Bool {
    isMetalCacheIndex(path) || isSystemDaemonWrite(path)
  }

  /// A path with random temp-file endings removed, so a file named afresh in each attempt
  /// compares equal: in every segment, the 7 letters and digits before an optional SQLite
  /// suffix are dropped when they hold a digit, or an uppercase letter after the first (so
  /// words such as "Support" stay): the random part of a
  /// SQLite temp name as seen in CI run 50929843748 ("tmpsqlitetruncatedbYsdZ1T" -> "tmpsqlitetruncated").
  static func shape(_ path: String) -> String {
    path.split(separator: "/", omittingEmptySubsequences: false).map { segment -> String in
      let s = String(segment)
      guard
        let r = s.range(
          of: "[A-Za-z0-9]{7}(?=(-journal|-wal|-shm)?$)", options: .regularExpression),
        r.lowerBound != s.startIndex,
        s[r].contains(where: \.isNumber) || s[r].dropFirst().contains(where: \.isUppercase)
      else { return s }
      return String(s[..<r.lowerBound] + s[r.upperBound...])
    }.joined(separator: "/")
  }
}
