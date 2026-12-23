import SwiftUI

extension View {
  /// Takes no taps for half a second each time `changes` goes up, from the update in which it does.
  /// For screens that replace each other at once: the second tap of a double tap would press a
  /// button that nobody has read. A screen that is pushed has such a moment from the system.
  ///
  /// It stops a finger only. VoiceOver, Switch Control and a keyboard press a button without
  /// touching it.
  func tapLock(changes: Int) -> some View { modifier(TapLock(changes: changes)) }
}

private struct TapLock: ViewModifier {
  let changes: Int

  /// The change whose lock has ended.
  @State private var ended = 0

  func body(content: Content) -> some View {
    content
      .allowsHitTesting(ended == changes)
      .task(id: changes) {
        try? await Task.sleep(for: .milliseconds(500))
        // Cancelled by the next change, whose own lock has begun.
        if !Task.isCancelled { ended = changes }
      }
  }
}
