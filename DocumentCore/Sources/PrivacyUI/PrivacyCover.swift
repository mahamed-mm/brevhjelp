import SwiftUI

/// Neutral fill. No text, no letter data.
struct PrivacyCoverView: View {
  var body: some View {
    Color(.systemBackground)
      .ignoresSafeArea()
      .accessibilityHidden(true)
  }
}

private struct PrivacyCoverModifier: ViewModifier {
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content.overlay {
      if scenePhase != .active {
        PrivacyCoverView()
      }
    }
  }
}

extension View {
  /// Covers the view with a neutral screen whenever the scene is not active,
  /// so the app switcher snapshot shows no letter content.
  public func privacyCover() -> some View {
    modifier(PrivacyCoverModifier())
  }
}
