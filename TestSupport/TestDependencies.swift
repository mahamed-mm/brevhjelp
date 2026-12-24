import Capture
import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import Recognition
import os

@testable import Brevhjelp

/// What an `AppModel` needs, without the camera and the network. The settings and the folders are
/// the test's own and go when this object goes: keep it for as long as the model is used.
@MainActor final class TestDependencies {
  /// The name of the settings store.
  let suite = "BrevhjelpTests.\(UUID().uuidString)"
  let folder = FileManager.default.temporaryDirectory
    .appending(path: "BrevhjelpTests-\(UUID().uuidString)")
  let camera: TestCamera
  private let clock = TestClock()
  /// What the app takes for the time.
  var now: Date {
    get { clock.now }
    set { clock.now = newValue }
  }

  init(camera: CameraStatus = .granted) throws {
    Self.cleanUp
    self.camera = TestCamera(camera)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
  }

  deinit {
    UserDefaults.standard.removePersistentDomain(forName: suite)
    try? FileManager.default.removeItem(at: folder)
  }

  /// A run that crashed has never come to `deinit`, and the store of any run leaves an empty file.
  /// Once in a process, before its first test makes anything, so all there is came from earlier ones
  /// (P177).
  private static let cleanUp: Void = removeLeftovers(
    in: FileManager.default.temporaryDirectory,
    preferences: URL.libraryDirectory.appending(path: "Preferences"), before: .now)

  /// Removes the folders and the settings stores with the names from above that were last changed
  /// before `start`, and nothing else.
  static func removeLeftovers(in temporary: URL, preferences: URL, before start: Date) {
    let files = FileManager.default
    func remove(in place: URL, prefix: String, suffix: String) {
      let found = try? files.contentsOfDirectory(
        at: place, includingPropertiesForKeys: [.contentModificationDateKey])
      for url in found ?? [] {
        let name = url.lastPathComponent
        guard name.hasPrefix(prefix), name.hasSuffix(suffix),
          UUID(uuidString: String(name.dropFirst(prefix.count).dropLast(suffix.count))) != nil,
          let changed = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            .contentModificationDate, changed < start
        else { continue }
        // A test that stands for a locked phone may have crashed.
        try? files.setAttributes(
          [.posixPermissions: 0o700], ofItemAtPath: url.appending(path: "History").path)
        try? files.removeItem(at: url)
      }
    }
    remove(in: temporary, prefix: "BrevhjelpTests-", suffix: "")
    remove(in: preferences, prefix: "BrevhjelpTests.", suffix: ".plist")
  }

  var defaults: UserDefaults { UserDefaults(suiteName: suite)! }
  /// Everything written to the settings store.
  var stored: [String: Any] { defaults.persistentDomain(forName: suite) ?? [:] }
  var scratch: URL { folder.appending(path: "Scratch") }
  /// Not there until a test makes it.
  var caches: URL { folder.appending(path: "Caches") }
  /// Where Apple's scanner may leave photos, in `caches`.
  var scans: URL { caches.appending(path: "Scans") }
  var history: URL { folder.appending(path: "History") }

  /// Without a recogniser and an explainer of its own, every read and every send fails.
  func dependencies(
    recognizer: any LetterRecognizing = FailingCalls(),
    explainer: any LetterExplaining = FailingCalls()
  ) -> Dependencies {
    Dependencies(
      defaults: defaults, defaultsDomain: suite, recognizer: recognizer, explainer: explainer,
      camera: camera, historyDirectory: history, scratchDirectories: [scratch, caches],
      letterDirectories: [scratch, scans],
      quality: { _ in .sharp }, now: { [clock] in clock.now })
  }
}

/// The app holds it, not the test: a screen can still ask for the time when its test is over.
@MainActor private final class TestClock {
  var now = Date(timeIntervalSince1970: 1_800_000_000)
}

/// A camera permission that the test sets, also while the app runs.
final class TestCamera: CameraPermission {
  private struct State {
    var status: CameraStatus
    var isAllowedWhenAsked = true
    var questions = 0
  }

  private let state: OSAllocatedUnfairLock<State>

  init(_ status: CameraStatus) {
    state = OSAllocatedUnfairLock(initialState: State(status: status))
  }

  var status: CameraStatus {
    get { state.withLock { $0.status } }
    set { state.withLock { $0.status = newValue } }
  }
  /// The user's answer to the system's question.
  var isAllowedWhenAsked: Bool {
    get { state.withLock { $0.isAllowedWhenAsked } }
    set { state.withLock { $0.isAllowedWhenAsked = newValue } }
  }
  /// How often the system's question was shown.
  var questions: Int { state.withLock { $0.questions } }

  func request() async -> Bool {
    state.withLock {
      $0.questions += 1
      $0.status = $0.isAllowedWhenAsked ? .granted : .denied
      return $0.isAllowedWhenAsked
    }
  }
}

struct FailingCalls: LetterRecognizing, LetterExplaining {
  func recognize(
    _ pages: [CapturedPage]
  ) async throws(RecognitionFailure) -> RecognizedDocument {
    throw .visionFailed
  }

  func explain(
    _ letter: PreparedLetter, onBodySent: @escaping @Sendable () -> Void
  ) async throws(ExplainFailure) -> LetterResult {
    throw .service
  }
}
