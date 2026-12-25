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
  /// Returns one recognised page for each photo, in the same order, without lines for one that
  /// has no text. Any other number of pages counts as a failed read.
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
  /// Numbered 1…n, in the order of the letter. A page leaves only when a new photo takes its
  /// place, or when the user removes it.
  private(set) var pages: [CapturedPage] = []
  /// The numbers of the pages that must be taken again, lowest first. The letter does not get
  /// back to `.pages` before each of them is replaced. Empty in `.unreadable` when nobody knows
  /// which page it was.
  private(set) var unreadablePages: [Int] = []
  /// The failed reads and scanner failures of this letter.
  private(set) var failedReads = 0
  /// The text before redaction. Only from `.review` until there is a result.
  private(set) var document: RecognizedDocument?
  private(set) var readBack: ReadBack?
  /// What is sent, and after that the letter text the result is shown with.
  private(set) var letter: PreparedLetter?
  /// The system has reported that the whole body of the latest send was handed over. False does
  /// not mean that nothing has left the phone.
  private(set) var isBodySent = false
  /// True from the first `send()` until `startOver()`, also when it was stopped before anything
  /// had left the phone.
  private(set) var mayHaveBeenSent = false
  /// The failed sends of this letter. A button belongs to the failure it was drawn for, and this
  /// tells one from the next.
  private(set) var failedSends = 0
  private(set) var result: LetterResult?

  private let recognizer: any LetterRecognizing
  private let explainer: any LetterExplaining
  private let quality: @Sendable (CGImage) -> QualityVerdict

  /// The number of the page that the user takes again. It is a good one until it is replaced.
  @ObservationIgnored private var retaken: Int?
  /// The numbers of the pages that the next scan replaces, in order.
  private var toReplace: [Int] { retaken.map { [$0] } ?? unreadablePages }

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
    unreadablePages = []
    retaken = nil
    failedReads = 0
    document = nil
    readBack = nil
    letter = nil
    isBodySent = false
    mayHaveBeenSent = false
    failedSends = 0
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

  /// Also from `.pages`, for "Add page". The new photos replace the pages that wait for one, and
  /// the rest of them follow the last of these, or the last page. No photos means that the user
  /// took none. Leads to `.unreadable` again while an unreadable page is not replaced.
  func scanned(_ new: [CapturedPage]) {
    guard step == .scanning || step == .pages, !(new.isEmpty && pages.isEmpty) else { return }
    if unreadablePages.count == pages.count && !new.isEmpty {
      // Nothing of the letter was readable, so it need not have as many pages as before.
      pages = Self.numbered(new)
      unreadablePages = []
    } else {
      var pages = pages
      for (number, photo) in zip(toReplace, new) { pages[number - 1] = photo }
      pages.insert(contentsOf: new.dropFirst(toReplace.count), at: toReplace.last ?? pages.count)
      self.pages = Self.numbered(pages)
      unreadablePages = Array(unreadablePages.dropFirst(new.count))
    }
    retaken = nil
    step = unreadablePages.isEmpty ? .pages : .unreadable
  }

  func scannerFailed() {
    guard step == .scanning || step == .pages else { return }
    // The user may add a page next, and that photo is not the one that was to be taken again.
    retaken = nil
    failedReads += 1
    step = .unreadable
  }

  /// The page stays until the next scan replaces it.
  func retake(page: Int) {
    guard step == .pages, pages.indices.contains(page - 1) else { return }
    retaken = page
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
    /// With the numbers of the pages to take again, or none when nobody knows which.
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
    case .unreadable(let numbers):
      readFailed(numbers)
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
      // It does not say which page.
      case .visionFailed: return .unreadable([])
      case .cancelled: return .cancelled
      }
    }
    guard document.pageCount == pages.count else { return .unreadable([]) }
    // A blurry page may hide the deadline; a blank back page hides nothing (R7).
    let poor = zip(pages, document.pages)
      .filter { Readability.isTooLittleText($0.1.text) }
      .map { (number: $0.1.number, verdict: quality($0.0.image)) }
    let blurry = poor.filter { $0.verdict == .blurry }
    if !blurry.isEmpty { return .unreadable(blurry.map(\.number)) }
    if hasTooLittleText(document.joinedText) {
      // When all of it is too little, then so is at least one page. A new photo of a blank one
      // would be as blank, so it is only asked for when there is no other.
      let printed = poor.filter { $0.verdict != .tooLittleContent }
      return .unreadable((printed.isEmpty ? poor : printed).map(\.number))
    }
    return .readable(document, LetterReader.readBack(document))
  }

  /// For the text of a whole letter. The markers between its pages are not its own words.
  private nonisolated static func hasTooLittleText(_ text: String) -> Bool {
    let lines = text.split(separator: "\n").filter { PageMarker.pages(in: String($0)).isEmpty }
    return Readability.isTooLittleText(lines.joined(separator: "\n"))
  }

  private func readFailed(_ numbers: [Int]) {
    unreadablePages = numbers
    document = nil
    readBack = nil
    failedReads += 1
    step = .unreadable
  }

  /// To the camera when a page waits for a new photo or there is none at all. Otherwise to the
  /// pages, where the user can read again, or take again or remove a page.
  func retryUnreadable() {
    guard step == .unreadable else { return }
    step = pages.isEmpty || !toReplace.isEmpty ? .scanning : .pages
  }

  // MARK: Review

  func confirmText() {
    guard step == .review, let document else { return }
    let letter = LetterPipeline.prepare(document)
    // The page limit may have left out the pages that had text.
    guard !Self.hasTooLittleText(letter.text.value) else { return readFailed([]) }
    self.letter = letter
    step = .redaction
  }

  /// The pages stay, to be read again, taken again or added to.
  func backToPages() {
    guard step == .review else { return }
    document = nil
    readBack = nil
    step = .pages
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
    mayHaveBeenSent = true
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
      failedSends += 1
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
