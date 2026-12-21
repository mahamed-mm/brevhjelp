import Capture
import Foundation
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
