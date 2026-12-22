import Capture
import CoreGraphics
import DocumentText
import ExplainClient
import LetterPipeline
import LetterReview
import Observation
import Recognition

/// Reads the text of the pages, on the phone.
protocol LetterRecognizing: Sendable {
  func recognize(_ pages: [CapturedPage]) async throws(RecognitionFailure) -> RecognizedDocument
}

/// Sends a letter and gives its checked answer.
protocol LetterExplaining: Sendable {
  /// `onBodySent` may run on any thread, and may arrive just after `explain` has ended.
  func explain(_ letter: PreparedLetter, onBodySent: @escaping @Sendable () -> Void)
    async throws(ExplainFailure) -> LetterResult
}

/// One letter from the camera to its result, and the only place its data is held. A call that
/// makes no sense in the current step does nothing.
///
/// Call `startOver()` before letting go of a session: a read or a send that is still running
/// keeps it alive.
@MainActor @Observable final class ScanSession {
  enum Step: Equatable {
    case scanning, pages, reading, unreadable, review, redaction, sending, failed, finished
  }

  private(set) var step = Step.scanning
  /// Numbered 1…n, in the order of the letter.
  private(set) var pages: [CapturedPage] = []
  /// How many times this letter has led to `.unreadable`.
  private(set) var failedReads = 0
  /// The text before redaction. Only from `.review` until there is a result.
  private(set) var document: RecognizedDocument?
  private(set) var readBack: ReadBack?
  /// What is sent, and after that the letter text the result is shown with.
  private(set) var letter: PreparedLetter?
  /// The system has reported that the whole body of the latest send was handed over. False does
  /// not mean that nothing has left the phone.
  private(set) var isBodySent = false
  private(set) var result: LetterResult?

  private let recognizer: any LetterRecognizing
  private let explainer: any LetterExplaining
  private let quality: @Sendable (CGImage) -> QualityVerdict

  /// The index in `pages` that the next scan replaces.
  @ObservationIgnored private var retaken: Int?
  /// The indices in `pages` where the next scan goes, in order. Empty means after the last page.
  @ObservationIgnored private var gaps: [Int] = []

  @ObservationIgnored private var reading: Task<Reading, Never>?
  @ObservationIgnored private var sending: Task<Result<LetterResult, ExplainFailure>, Never>?
  /// Changes when a read or a send ends or is dropped. What one of them reports counts only
  /// while this still has the value it started with.
  @ObservationIgnored private var generation = 0

  init(
    recognizer: any LetterRecognizing, explainer: any LetterExplaining,
    quality: @escaping @Sendable (CGImage) -> QualityVerdict
  ) {
    self.recognizer = recognizer
    self.explainer = explainer
    self.quality = quality
  }

  /// Drops the letter and everything known about it, also in the middle of a read or a send.
  func startOver() {
    endWork()
    pages = []
    retaken = nil
    gaps = []
    failedReads = 0
    document = nil
    readBack = nil
    letter = nil
    isBodySent = false
    result = nil
    step = .scanning
  }

  private func endWork() {
    generation += 1
    reading?.cancel()
    reading = nil
    sending?.cancel()
    sending = nil
  }

  // MARK: Pages

  /// Also from `.pages`, for "Add page". No pages means that the user took none: the pages stay
  /// as they were.
  func scanned(_ new: [CapturedPage]) {
    guard step == .scanning || step == .pages, !(new.isEmpty && pages.isEmpty) else { return }
    var pages = pages
    if let retaken, !new.isEmpty {
      pages.remove(at: retaken)
      gaps = [retaken]
    }
    // One new page for each gap, and the rest of them in the last. From the last gap to the
    // first, so that the indices still to be used stay valid.
    var rest = new[...]
    for (count, gap) in (gaps.isEmpty ? [pages.count] : gaps).enumerated().reversed() {
      pages.insert(contentsOf: rest.dropFirst(count), at: gap)
      rest = rest.prefix(count)
    }
    self.pages = Self.numbered(pages)
    retaken = nil
    gaps = []
    step = .pages
  }

  func scannerFailed() {
    guard step == .scanning || step == .pages else { return }
    failedReads += 1
    step = .unreadable
  }

  /// The page stays until the next scan replaces it.
  func retake(page: Int) {
    guard step == .pages, pages.indices.contains(page - 1) else { return }
    retaken = page - 1
    step = .scanning
  }

  func remove(page: Int) {
    guard step == .pages, pages.indices.contains(page - 1) else { return }
    var pages = pages
    pages.remove(at: page - 1)
    self.pages = Self.numbered(pages)
    if pages.isEmpty { step = .scanning }
  }

  private static func numbered(_ pages: [CapturedPage]) -> [CapturedPage] {
    pages.enumerated().map { CapturedPage(number: $0.offset + 1, image: $0.element.image) }
  }

  // MARK: Reading

  private enum Reading: Sendable {
    case readable(RecognizedDocument, ReadBack)
    /// With the indices of the pages to take again.
    case unreadable([Int])
    case cancelled
  }

  /// Returns when the read is over. Cancelling the caller does not end it, `startOver()` does.
  func read() async {
    guard step == .pages else { return }
    step = .reading
    let generation = generation
    let task = Task { [pages, recognizer, quality] in
      await Self.read(pages, with: recognizer, quality: quality)
    }
    reading = task
    let outcome = await task.value
    guard generation == self.generation else { return }
    endWork()
    switch outcome {
    case .readable(let document, let readBack):
      self.document = document
      self.readBack = readBack
      step = .review
    case .unreadable(let bad):
      dropUnreadable(bad)
    case .cancelled:
      step = .pages
    }
  }

  /// Off the main actor: the quality check and the matchers take time.
  @concurrent private nonisolated static func read(
    _ pages: [CapturedPage], with recognizer: any LetterRecognizing,
    quality: @Sendable (CGImage) -> QualityVerdict
  ) async -> Reading {
    let document: RecognizedDocument
    do {
      document = try await recognizer.recognize(pages)
    } catch {
      switch error {
      // It does not say which page, and the same page would fail again.
      case .visionFailed: return .unreadable(Array(pages.indices))
      case .cancelled: return .cancelled
      }
    }
    // A blurry page may hide the deadline; a blank back page hides nothing (R7).
    let poor = zip(pages, document.pages).enumerated()
      .filter { Readability.isTooLittleText($0.element.1.text) }
    let blurry = poor.filter { quality($0.element.0.image) == .blurry }
    if !blurry.isEmpty { return .unreadable(blurry.map(\.offset)) }
    // Without the page markers, which are not the letter's. When all of it is too little, then
    // so is at least one page.
    let text = document.pages.map(\.text).joined(separator: "\n")
    if Readability.isTooLittleText(text) { return .unreadable(poor.map(\.offset)) }
    return .readable(document, LetterReader.readBack(document))
  }

  /// `bad`: the indices of the pages to take again, lowest first. The next scan takes their
  /// places.
  private func dropUnreadable(_ bad: [Int]) {
    gaps = bad.enumerated().map { $0.element - $0.offset }
    pages = Self.numbered(pages.enumerated().filter { !bad.contains($0.offset) }.map(\.element))
    document = nil
    readBack = nil
    failedReads += 1
    step = .unreadable
  }

  func retryUnreadable() {
    guard step == .unreadable else { return }
    step = .scanning
  }

  // MARK: Review

  func confirmText() {
    guard step == .review, let document else { return }
    let letter = LetterPipeline.prepare(document)
    // The page limit may have left out the pages that had text.
    guard !Readability.isTooLittleText(letter.text.value) else {
      dropUnreadable(Array(pages.indices))
      return
    }
    self.letter = letter
    step = .redaction
  }

  func backToReview() {
    guard step == .redaction else { return }
    letter = nil
    step = .review
  }

  // MARK: Sending

  /// The only way a letter leaves the phone: for "Send for explanation", and for "Try again",
  /// which sends the same `letter`. Returns when the send is over. Cancelling the caller does
  /// not end it, `stop()` and `startOver()` do.
  func send() async {
    guard step == .redaction || step == .failed, let letter else { return }
    step = .sending
    isBodySent = false
    let generation = generation
    let onBodySent: @Sendable () -> Void = { [weak self] in
      Task { @MainActor [weak self] in self?.bodySent(generation) }
    }
    let task = Task { [explainer] () -> Result<LetterResult, ExplainFailure> in
      // Stopped before it began.
      if Task.isCancelled { return .failure(.cancelled) }
      do throws(ExplainFailure) {
        return .success(try await explainer.explain(letter, onBodySent: onBodySent))
      } catch {
        return .failure(error)
      }
    }
    sending = task
    let outcome = await task.value
    guard generation == self.generation else { return }
    endWork()
    switch outcome {
    case .success(let result):
      self.result = result
      // The result shows the redacted text, with the photos beside it.
      document = nil
      readBack = nil
      step = .finished
    case .failure:
      // Also `.cancelled`: after `stop()` it does not get here, so the user did not ask for it.
      step = .failed
    }
  }

  private func bodySent(_ generation: Int) {
    guard generation == self.generation else { return }
    isBodySent = true
  }

  func stop() {
    guard step == .sending else { return }
    endWork()
    step = .redaction
  }

  func backToLetter() {
    guard step == .failed else { return }
    step = .redaction
  }
}

/// Nothing about the letter: not in text, not in a dump.
extension ScanSession: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  nonisolated var description: String { "ScanSession" }
  nonisolated var debugDescription: String { description }
  nonisolated var customMirror: Mirror { Mirror(self, children: [], displayStyle: .class) }
}
