import SwiftUI

/// What VoiceOver is told besides what is on the screen.
enum VoiceOverNotice: Equatable {
  case announcement(NSAttributedString)
  case screenChanged

  @MainActor func post() {
    switch self {
    case .announcement(let words): AccessibilityNotification.Announcement(words).post()
    case .screenChanged: AccessibilityNotification.ScreenChanged().post()
    }
  }
}

private struct TellVoiceOverKey: EnvironmentKey {
  static let defaultValue: @MainActor @Sendable (VoiceOverNotice) -> Void = { $0.post() }
}

extension EnvironmentValues {
  /// Test seam: the system does not tell what was posted, so a test listens here. The app never
  /// sets it.
  var tellVoiceOver: @MainActor @Sendable (VoiceOverNotice) -> Void {
    get { self[TellVoiceOverKey.self] }
    set { self[TellVoiceOverKey.self] = newValue }
  }
}
