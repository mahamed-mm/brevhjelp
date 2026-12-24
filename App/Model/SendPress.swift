import Observation

/// The press on "Send for explanation" or "Try again". One press is one send, however often the
/// button is pressed and however fast the send fails: `ScanSession.send()` takes a second call for
/// "Try again" as soon as the first has failed.
@MainActor @Observable final class SendPress {
  /// From the press until the send has begun.
  private(set) var isWaiting = false

  /// Sends only while the letter is at `step`, the one the button belongs to.
  func send(_ model: AppModel, from step: ScanSession.Step) {
    guard model.session?.step == step else { return }
    once(model.send)
  }

  /// Takes no other `send` until this one has begun. On its own so that a test can give it a send
  /// that never waits.
  func once(_ send: @escaping @MainActor () async -> Void) {
    guard !isWaiting else { return }
    isWaiting = true
    Task {
      // The send leaves its step in this same turn of the main actor, so no press comes in between.
      isWaiting = false
      await send()
    }
  }
}
