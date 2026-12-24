import Foundation
import os

/// A clock that stands still until the test moves it.
final class HeldClock: Clock {
  struct Instant: InstantProtocol {
    var sinceStart = Duration.zero

    func advanced(by duration: Duration) -> Self { Self(sinceStart: sinceStart + duration) }
    func duration(to other: Self) -> Duration { other.sinceStart - sinceStart }
    static func < (left: Self, right: Self) -> Bool { left.sinceStart < right.sinceStart }
  }

  private struct Sleeper {
    let deadline: Instant
    let wake: CheckedContinuation<Void, any Error>
  }

  private struct State {
    var now = Instant()
    var sleepers: [UUID: Sleeper] = [:]
  }

  private let state = OSAllocatedUnfairLock(initialState: State())

  var now: Instant { state.withLock { $0.now } }
  var minimumResolution: Duration { .zero }
  /// How many wait for a later time.
  var sleepers: Int { state.withLock { $0.sleepers.count } }

  func advance(by duration: Duration) {
    let due = state.withLock { state in
      state.now = state.now.advanced(by: duration)
      let due = state.sleepers.filter { $0.value.deadline <= state.now }
      for id in due.keys { state.sleepers[id] = nil }
      return due.values.map(\.wake)
    }
    for wake in due { wake.resume() }
  }

  func sleep(until deadline: Instant, tolerance: Duration?) async throws {
    let id = UUID()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (wake: CheckedContinuation<Void, any Error>) in
        let isCancelled = Task.isCancelled
        let isOver = state.withLock { state in
          if isCancelled || deadline <= state.now { return true }
          state.sleepers[id] = Sleeper(deadline: deadline, wake: wake)
          return false
        }
        guard isOver else {
          // Cancelled between the question and the lock.
          if Task.isCancelled { cancel(id) }
          return
        }
        if isCancelled { wake.resume(throwing: CancellationError()) } else { wake.resume() }
      }
    } onCancel: {
      cancel(id)
    }
  }

  private func cancel(_ id: UUID) {
    state.withLock { $0.sleepers.removeValue(forKey: id) }?.wake
      .resume(throwing: CancellationError())
  }
}
