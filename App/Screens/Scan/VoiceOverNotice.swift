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

private struct MoveVoiceOverKey: EnvironmentKey {
  static let defaultValue: @MainActor @Sendable (AccessibilityFocusState<Bool>.Binding) -> Void = {
    $0.wrappedValue = true
  }
}

extension EnvironmentValues {
  /// Moves VoiceOver to the view with this focus. Test seam: while VoiceOver is off the system
  /// drops the focus at once and tells nobody, so a test listens here. The app never sets it.
  var moveVoiceOver: @MainActor @Sendable (AccessibilityFocusState<Bool>.Binding) -> Void {
    get { self[MoveVoiceOverKey.self] }
    set { self[MoveVoiceOverKey.self] = newValue }
  }

  /// Test seam: the system does not tell what was posted, so a test listens here. The app never
  /// sets it.
  var tellVoiceOver: @MainActor @Sendable (VoiceOverNotice) -> Void {
    get { self[TellVoiceOverKey.self] }
    set { self[TellVoiceOverKey.self] = newValue }
  }
}
