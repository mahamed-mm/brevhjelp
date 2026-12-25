import Capture
import DocumentText
import Foundation
import TestMaterial
import Testing
import Vision

@testable import Recognition

// On CI this suite hung with its three Vision requests started at once (Phase 9 CI, run
// 50755180735), while the pipeline suites, which recognise one page at a time, finished.
// Serialized for that reason. perform(_:) is synchronous, so the limit cannot stop a hang;
// it names the stuck test in the log, and the job timeout ends the run.
@Suite(.serialized, .timeLimit(.minutes(2))) struct TextRecognizerTests {
  @Test func recognisesSyntheticL01() async throws {
    let page = CapturedPage(number: 1, image: RenderedPages.page())
    let document = try await TextRecognizer().recognize([page])
    #expect(document.joinedText.contains("Vedtak om dagpenger"))
    #expect(document.pageCount == 1)
  }

  @Test func twoPagesJoinWithMarker() async throws {
    let pages = [
      CapturedPage(number: 1, image: RenderedPages.page()),
      CapturedPage(number: 2, image: RenderedPages.page()),
    ]
    let document = try await TextRecognizer().recognize(pages)
    #expect(document.pageCount == 2)
    #expect(document.joinedText.components(separatedBy: "— Page 2 —").count == 2)
  }

  @Test func aDrawnLetterHasItsParagraphs() async throws {
    let paragraphs = [
      """
      Vi har fått søknaden din om plass i barnehagen.
      Du får svar når vi har sett på den.
      """,
      """
      Du trenger ikke å sende oss noe mer nå.
      Hvis vi mangler opplysninger, skriver vi til deg.
      Svaret kommer i posten eller på nettsiden vår.
      """,
      """
      Har du spørsmål om søknaden, kan du ringe oss.
      Telefonen er åpen hver dag fra mandag til fredag.
      """,
    ]
    let image = RenderedPages.page(text: paragraphs.joined(separator: "\n\n"))
    let document = try await TextRecognizer().recognize([CapturedPage(number: 1, image: image)])
    let lines = document.pages[0].lines
    let starts = ParagraphGaps.lineIndices(in: document.pages[0])
    #expect(lines.count == 7)
    #expect(starts == [2, 5])
    #expect(starts.map { lines[$0].string.prefix(6) } == ["Du tre", "Har du"])
  }

  @Test func languagesIncludeNynorskWhenSupported() throws {
    let request = TextRecognizer.makeRequest()
    let supported = try request.supportedRecognitionLanguages()
    let expected = ["nb-NO", "nn-NO", "en-US"].filter { supported.contains($0) }
    #expect(request.recognitionLanguages == expected)
  }

  @Test func recognitionRunsOffMainActor() async throws {
    let flag = Flag()
    let recognizer = TextRecognizer(workHook: { flag.set(onMain: Thread.isMainThread) })
    _ = try await recognizer.recognize([CapturedPage(number: 1, image: RenderedPages.page())])
    #expect(flag.called)
    #expect(!flag.onMain)
  }

  @Test func cancelStopsBeforeNextPage() async throws {
    let pages = (1...3).map { CapturedPage(number: $0, image: RenderedPages.page()) }
    let caller = Caller()
    let recognizer = TextRecognizer(workHook: { caller.hookThenCancel() })
    // The gate keeps the hook from running before the task it cancels is stored.
    let (gate, open) = AsyncStream.makeStream(of: Void.self)
    let task = Task {
      for await _ in gate {}
      return try await recognizer.recognize(pages)
    }
    caller.cancel = { task.cancel() }
    open.finish()
    await #expect(throws: RecognitionFailure.cancelled) { try await task.value }
    #expect(caller.hookCount == 1)
  }

  @Test func cancelDuringOnlyPageThrows() async throws {
    let pages = [CapturedPage(number: 1, image: RenderedPages.page())]
    let caller = Caller()
    let recognizer = TextRecognizer(workHook: { caller.hookThenCancel() })
    let (gate, open) = AsyncStream.makeStream(of: Void.self)
    let task = Task {
      for await _ in gate {}
      return try await recognizer.recognize(pages)
    }
    caller.cancel = { task.cancel() }
    open.finish()
    await #expect(throws: RecognitionFailure.cancelled) { try await task.value }
  }

  @Test func cancelBeforeFirstPageStartsNoWork() async throws {
    let pages = [CapturedPage(number: 1, image: RenderedPages.page())]
    let caller = Caller()
    let recognizer = TextRecognizer(workHook: { caller.hookThenCancel() })
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await recognizer.recognize(pages)
    }
    await #expect(throws: RecognitionFailure.cancelled) { try await task.value }
    #expect(caller.hookCount == 0)
  }

  @Test func keepsPageNumbers() async throws {
    let image = RenderedPages.page()
    let document = try await TextRecognizer().recognize(
      [CapturedPage(number: 1, image: image), CapturedPage(number: 2, image: image)])
    #expect(document.pages.map(\.number) == [1, 2])
    // Pages are never renumbered: anything but 1, 2, 3 … in order is refused.
  }

  @Test func badPageNumbersStartNoWork() async throws {
    let image = RenderedPages.page()
    let caller = Caller()
    let recognizer = TextRecognizer(workHook: { caller.hookThenCancel() })
    // Pages are never renumbered: anything but 1, 2, 3 … in order is refused.
    for numbers in [[2], [1, 3], [2, 1], [1, 1]] {
      let pages = numbers.map { CapturedPage(number: $0, image: image) }
      await #expect(throws: RecognitionFailure.visionFailed) {
        try await recognizer.recognize(pages)
      }
    }
    #expect(caller.hookCount == 0)
  }
}

/// Counts hook calls and cancels the task that called `recognize`.
private final class Caller: @unchecked Sendable {
  private let lock = NSLock()
  private var _hookCount = 0
  private var _cancel: (@Sendable () -> Void)?
  var cancel: (@Sendable () -> Void)? {
    get { lock.withLock { _cancel } }
    set { lock.withLock { _cancel = newValue } }
  }
  var hookCount: Int { lock.withLock { _hookCount } }
  func hookThenCancel() {
    lock.withLock { _hookCount += 1 }
    cancel?()
  }
}

private final class Flag: @unchecked Sendable {
  private let lock = NSLock()
  private var _called = false
  private var _onMain = true
  func set(onMain: Bool) {
    lock.lock()
    defer { lock.unlock() }
    _called = true
    _onMain = onMain
  }
  var called: Bool {
    lock.lock()
    defer { lock.unlock() }
    return _called
  }
  var onMain: Bool {
    lock.lock()
    defer { lock.unlock() }
    return _onMain
  }
}
