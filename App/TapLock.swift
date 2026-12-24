import SwiftUI

extension View {
  /// Takes no taps in the first half second after `value` has changed, from the update in which it
  /// does. For what takes the place of something else: the next tap of a quick finger would press a
  /// button that nobody has read. The system gives a screen that slides in no such moment: it takes
  /// taps from the start.
  ///
  /// `lockedAtFirst` is for what comes with the change itself, as the content of a sheet. A lock
  /// does not reach a sheet or a cover over the view.
  ///
  /// It stops a finger only. VoiceOver, Switch Control and a keyboard press a button without
  /// touching it.
  func tapLock(on value: some Equatable, lockedAtFirst: Bool = false) -> some View {
    modifier(TapLock(value: value, openFor: lockedAtFirst ? nil : value))
  }
}

private struct TapLock<Value: Equatable>: ViewModifier {
  let value: Value

  /// The value whose lock has ended. nil from the next change on: the value can be the same again
  /// after two of them.
  @State private var openFor: Value?
  @State private var newest: Newest

  /// What the last update was drawn with. SwiftUI tells `onChange` and `task` of two changes in
  /// one update and is silent about more, so the lock must not end for the value it began with.
  @MainActor private final class Newest {
    var value: Value
    init(_ value: Value) { self.value = value }
  }

  init(value: Value, openFor: Value?) {
    self.value = value
    _openFor = State(initialValue: openFor)
    _newest = State(initialValue: Newest(value))
  }

  func body(content: Content) -> some View {
    newest.value = value
    return
      content
      .allowsHitTesting(openFor == value)
      .onChange(of: value) { openFor = nil }
      .task(id: value) {
        var waitedFor: Value
        repeat {
          waitedFor = newest.value
          // In parts, because a tap waits while the app is busy, and the clock does not: time in
          // which nothing could be drawn or tapped counts as one part at most. The first part goes
          // to the drawing itself, so that half a second is left of what is seen.
          for _ in 0..<6 { try? await Task.sleep(for: .milliseconds(100)) }
          // Cancelled by the next change, whose own lock has begun.
          if Task.isCancelled { return }
        } while newest.value != waitedFor
        openFor = waitedFor
      }
  }
}
