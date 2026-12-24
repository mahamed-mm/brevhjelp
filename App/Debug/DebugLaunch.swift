#if DEBUG
  import ExplainClient
  import Foundation
  import os

  /// What a UI test asks of the app, by the environment it is launched with. Without any of the
  /// keys the app is as the user gets it.
  ///
  /// - `BH_RESET`: `1` deletes the settings, the counters and the saved letters first.
  /// - `BH_LETTER`: the text of a made-up letter. The scanner and the recogniser then have
  ///   stand-ins, and the camera is allowed.
  /// - `BH_LETTER_MODE`: `text`, or `unreadable` for photos in which no text is found.
  /// - `BH_CAMERA`: `notDetermined`, `granted` or `denied`. The system's question is answered yes.
  /// - `BH_ENDPOINT`: where the letter is sent, on this machine only.
  /// - `BH_SCAN`: `1` starts after the first launch, in Somali, with the scanner open.
  ///
  /// This folder is not compiled for a Release build; `tools/app-tests.sh all` looks.
  struct DebugLaunch: Sendable {
    let isReset: Bool
    let letter: DebugLetter?
    let isReadable: Bool
    let camera: CameraStatus?
    let endpoint: String?
    let opensScanner: Bool

    init(environment: [String: String]) {
      isReset = environment["BH_RESET"] == "1"
      letter = environment["BH_LETTER"].map(DebugLetter.init)
      isReadable = environment["BH_LETTER_MODE"] != "unreadable"
      let status: CameraStatus? =
        switch environment["BH_CAMERA"] {
        case "notDetermined": .notDetermined
        case "granted": .granted
        case "denied": .denied
        default: nil
        }
      camera = status ?? (letter == nil ? nil : .granted)
      endpoint = environment["BH_ENDPOINT"]
      opensScanner = environment["BH_SCAN"] == "1"
    }

    /// Call it once, before anything reads the settings.
    @MainActor func dependencies(from live: Dependencies) -> Dependencies {
      var dependencies = live
      if isReset {
        for key in live.defaults.dictionaryRepresentation().keys {
          live.defaults.removeObject(forKey: key)
        }
        try? FileManager.default.removeItem(at: live.historyDirectory)
      }
      if opensScanner {
        let settings = AppSettings(defaults: live.defaults)
        settings.language = .so
        settings.promiseSeen = true
      }
      if let letter {
        dependencies.recognizer = DebugRecognizer(letter: letter, isReadable: isReadable)
      }
      if let camera { dependencies.camera = DebugCamera(camera) }
      // With an address that is refused every send fails. It never goes to the usual one instead.
      if let endpoint {
        dependencies.explainer = LiveExplainer(endpoint: Self.loopback(endpoint))
      }
      return dependencies
    }

    /// The address when it is on this machine, and nil for every other. The whole of it has to
    /// look like this, so that no two readers of an address can take another host out of it.
    static func loopback(_ address: String) -> URL? {
      let form = /http:\/\/(127\.0\.0\.1|localhost|\[::1\])(:[0-9]{1,5})?(\/[A-Za-z0-9\/_-]*)?/
      guard address.wholeMatch(of: form) != nil else { return nil }
      return URL(string: address)
    }
  }

  /// Answers for the system, and remembers it like the system.
  private struct DebugCamera: CameraPermission {
    private let state: OSAllocatedUnfairLock<CameraStatus>

    init(_ status: CameraStatus) { state = OSAllocatedUnfairLock(initialState: status) }

    var status: CameraStatus { state.withLock { $0 } }

    func request() async -> Bool {
      state.withLock {
        if $0 == .notDetermined { $0 = .granted }
        return $0 == .granted
      }
    }
  }
#endif
