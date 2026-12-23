import Capture
import DocumentText
import ExplainClient
import LetterPipeline
import Recognition

@testable import Brevhjelp

// Test doubles that answer when the test says so, and never after a time.

/// Something to wait for once. Throws when the test is out of time.
@MainActor final class Signal {
  private var hasFired = false
  private var waiting: CheckedContinuation<Void, Never>?

  func fire() {
    hasFired = true
    waiting?.resume()
    waiting = nil
  }

  func wait() async throws {
    await withTaskCancellationHandler {
      if !hasFired { await withCheckedContinuation { waiting = $0 } }
    } onCancel: {
      Task { @MainActor in self.fire() }
    }
    try Task.checkCancellation()
  }
}

/// The calls to a test double, each held until the test answers it.
@MainActor final class HeldCalls<Input: Sendable, Output: Sendable> {
  struct Call: Sendable {
    let input: Input
    let answer: @Sendable (Output) -> Void
  }

  private(set) var count = 0
  /// How many had been cancelled when they were answered.
  private(set) var cancelled = 0
  private var held: [Call] = []
  private var arrival: Signal?

  func answer(to input: Input) async -> Output {
    count += 1
    let output = await withCheckedContinuation { continuation in
      held.append(Call(input: input) { continuation.resume(returning: $0) })
      arrival?.fire()
      arrival = nil
    }
    if Task.isCancelled { cancelled += 1 }
    return output
  }

  /// Returns when there is a call that was not taken yet.
  func arrived() async throws {
    guard held.isEmpty else { return }
    let signal = Signal()
    arrival = signal
    try await signal.wait()
  }

  func next() async throws -> Call {
    try await arrived()
    return held.removeFirst()
  }

  func answerAll(_ output: Output) {
    for call in held { call.answer(output) }
    held = []
  }
}

struct HeldRecognizer: LetterRecognizing {
  let calls: HeldCalls<[CapturedPage], Result<RecognizedDocument, RecognitionFailure>>

  @MainActor init() { calls = HeldCalls() }

  func recognize(
    _ pages: [CapturedPage]
  ) async throws(RecognitionFailure) -> RecognizedDocument {
    try await calls.answer(to: pages).get()
  }
}

struct HeldExplainer: LetterExplaining {
  struct Input: Sendable {
    let letter: PreparedLetter
    let onBodySent: @Sendable () -> Void
  }

  let calls: HeldCalls<Input, Result<LetterResult, ExplainFailure>>

  @MainActor init() { calls = HeldCalls() }

  func explain(
    _ letter: PreparedLetter, onBodySent: @escaping @Sendable () -> Void
  ) async throws(ExplainFailure) -> LetterResult {
    try await calls.answer(to: Input(letter: letter, onBodySent: onBodySent)).get()
  }
}

/// The system's question stays on the screen until the test answers it.
struct HeldCamera: CameraPermission {
  let calls: HeldCalls<Void, Bool>

  @MainActor init() { calls = HeldCalls() }

  var status: CameraStatus { .notDetermined }
  func request() async -> Bool { await calls.answer(to: ()) }
}
