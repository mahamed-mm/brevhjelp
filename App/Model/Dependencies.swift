import Capture
import CoreGraphics
import Foundation
import Recognition
import SecureStore

/// What the app takes from outside itself. Tests give their own.
struct Dependencies {
  /// For `AppSettings`, `UsageCounters` and the key of `AppModel.deleteEverything()`, and nobody
  /// else.
  var defaults: UserDefaults
  /// The name `defaults` is stored under, for "Delete all data".
  var defaultsDomain: String
  var recognizer: any LetterRecognizing
  var explainer: any LetterExplaining
  var camera: any CameraPermission
  /// Where saved letters are, when the user turns saving on.
  var historyDirectory: URL
  /// Emptied at every launch and for "Delete all data".
  var scratchDirectories: [URL]
  /// Emptied when all pages of a letter are dropped: what Apple's scanner may leave. Not all of
  /// Caches, where the system keeps what it reads and draws with.
  var letterDirectories: [URL]
  var quality: @Sendable (CGImage) -> QualityVerdict
  var now: () -> Date

  static func live() -> Dependencies {
    Dependencies(
      defaults: .standard,
      defaultsDomain: Bundle.main.bundleIdentifier ?? "",
      recognizer: TextRecognizer(),
      explainer: LiveExplainer(endpoint: AppEndpoint.url(from: Bundle.main.infoDictionary ?? [:])),
      camera: SystemCameraPermission(),
      historyDirectory: .applicationSupportDirectory.appending(path: "History"),
      scratchDirectories: ContainerPurge.scratchDirectories(),
      // The name of Apple's folder was seen on the simulator. It is not documented.
      letterDirectories: [
        .temporaryDirectory, .cachesDirectory.appending(path: "com.apple.DocumentCamera/Scans"),
      ],
      quality: QualityCheck.verdict,
      now: { Date() })
  }
}
