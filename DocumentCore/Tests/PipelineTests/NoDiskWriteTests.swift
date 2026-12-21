import ExplainClient
import Foundation
import LetterSchema
import Redaction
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

    /// Attempts per scenario. A write by the pipeline happens on every run; a system
    /// daemon's write into the shared device data folder is sporadic. So the file diff must
    /// be empty in at least one attempt, and a path that shows up every time fails the test.
    static let attempts = 3

    @Test(arguments: Scenario.allCases)
    func noDiskWriteDefaultPath(_ scenario: Scenario) async throws {
      var diffs: [[String]] = []
      for _ in 1...Self.attempts {
        let diff = try await attempt(scenario)
        diffs.append(diff)
        if diff.isEmpty { break }
      }
      let persistent = diffs.dropFirst().reduce(Set(diffs[0])) { $0.intersection($1) }
      #expect(diffs.last == [], "changed in every attempt: \(persistent.sorted())")
    }

    /// One run with fresh pages, number and stub. Checks that may not be retried (the
    /// scenario's outcome, this process's URLCache, letter content in exempt files) are
    /// expected here; returns the file diff outside the exempt paths.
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
      let carriesCanary = String(decoding: run.request.body, as: UTF8.self).contains(canary)
      #expect(carriesCanary)
      #expect(after.urlCacheDiskUsage == before.urlCacheDiskUsage)
      // An exemption must not hide letter content. Every exempt file that changed is searched
      // for this run's rendered number: fresh per run, so it can match neither a string
      // literal of this binary (logd copies those into var/db/uuidtext) nor old log entries
      // (ruling R40). Files of the background-URLSession daemon are also searched for what a
      // persisted request body would hold, the canary and the redaction token (ruling R42).
      // Counted, so a failure prints nothing.
      let holdingContent = after.exemptChanges(since: before)
        .filter { path in
          let needles =
            path.hasPrefix(DiskSnapshot.backgroundSessionFolder + "/")
            ? [number, canary, RedactedText.token] : [number]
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
struct DiskSnapshot {
  struct Stamp: Equatable {
    let size: Int
    let modified: Date
  }

  /// Paths (relative to the home folder) that may change during a run, each with its
  /// reason. Matched as exact paths or folder prefixes. None is written by DocumentCore code,
  /// and every exempt file that changed is still searched for the letter's content.
  /// Where a background URLSession would persist a request body (leak L6).
  static let backgroundSessionFolder = "Library/com.apple.nsurlsessiond"

  static let exempt: [(path: String, reason: String)] = [
    (
      "var/db/diagnostics",
      "logd's unified log store and its own diagnostics log. On the simulator the home folder"
        + " is the whole device data folder, and logd (another process) writes here whenever"
        + " any process starts or logs. What this process logs is checked by 9.7 (ruling R40)."
    ),
    (
      "var/db/uuidtext",
      "logd's format-string tables, added the first time a binary image logs. Static strings"
        + " from the binaries, never message arguments (ruling R40)."
    ),
    (
      backgroundSessionFolder,
      "nsurlsessiond's task database (background transfers). The daemon writes it on its own"
        + " every 20 to 60 s with no test running; ExplainClient's ephemeral in-process session"
        + " never uses background transfer. Its changed files are searched for the canary,"
        + " the token and the number (ruling R42)."
    ),
  ]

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

  /// A snapshot taken once nothing under the home folder has changed (outside the exempt
  /// paths) for `quiet`. On the simulator the home folder is the device data folder shared
  /// with every system daemon, and after a boot they write all over it for a while. Used
  /// before the run (the pipeline has not started, so waiting hides nothing it does) and
  /// after it (so late writes by the run are caught, not missed).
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
      try #require(clock.now < deadline, "device data folder never settled (\(foreign) changes)")
      last = next
    }
  }

  /// Added, changed and removed paths since `before`, sorted, minus the exempt paths.
  func changes(since before: DiskSnapshot) -> [String] {
    let paths = Set(files.keys).union(before.files.keys)
    return paths.filter { files[$0] != before.files[$0] && !Self.isExempt($0) }.sorted()
  }

  /// Exempt paths that changed since `before`.
  func exemptChanges(since before: DiskSnapshot) -> [String] {
    let paths = Set(files.keys).union(before.files.keys)
    return paths.filter { files[$0] != before.files[$0] && Self.isExempt($0) }.sorted()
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

  static func isExempt(_ path: String) -> Bool {
    exempt.contains { path == $0.path || path.hasPrefix($0.path + "/") }
      || isMetalCacheIndex(path)
  }
}
