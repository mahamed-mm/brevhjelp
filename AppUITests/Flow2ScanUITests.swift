import XCTest

/// Flow 2 of docs/user-flows.md with a letter that has no ID number (L06), so that what XCTest may
/// keep of a failed test is made up all through.
///
/// Needs the mock proxies of tools/app-tests.sh: 8787 answers at once, 8788 after some seconds.
final class Flow2ScanUITests: XCTestCase {
  /// On one line of L06, and nowhere in the app's own words.
  private static let reference = "SKO-2026-TEST-06"

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testResultHasTheDeadlineWithItsQuoteAndDoneEndsTheLetter() throws {
    let app = try preview(endpoint: nil)
    app.readyButton("redact.cta").tap()
    // It comes by itself with the first result.
    app.readyButton("aisheet.cta").tap()

    // The banner is one element: the date and its quote are read together.
    let banner = app.descendants(matching: .any)["deadline.label"]
    XCTAssertTrue(banner.waitForExistence(timeout: 10))
    let read = banner.label.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    let quote = "Fristen for å klage er 15. februar 2027."
    XCTAssertTrue(read.contains(quote), read)
    // The date of the app, beside the one inside the quote.
    let rest = read.replacingOccurrences(of: quote, with: "")
    XCTAssertTrue(rest.contains("15") && rest.contains("2027"), read)

    app.readyButton("result.done").tap()
    _ = app.readyButton("primer.cta")
    XCTAssertFalse(app.buttons["result.done"].exists)
  }

  @MainActor func testStopReturnsToThePreviewAndTheLateAnswerChangesNothing() throws {
    let app = try preview(endpoint: "http://127.0.0.1:8788/v1/explain")
    app.readyButton("redact.cta").tap()
    app.readyButton("processing.stop").tap()
    _ = app.readyButton("redact.cta")

    // Longer than the proxy waits before it answers: a result would have come with its AI sheet.
    XCTAssertFalse(app.buttons["aisheet.cta"].waitForExistence(timeout: 9))
    XCTAssertTrue(app.buttons["redact.cta"].exists)
    XCTAssertFalse(app.buttons["result.done"].exists)
    XCTAssertFalse(app.buttons["processing.stop"].exists)
  }

  @MainActor func testFailedSendCanBeTriedAgainAndTheLetterIsKept() throws {
    // Nothing listens there.
    let app = try preview(endpoint: "http://127.0.0.1:8799/v1/explain")
    app.readyButton("redact.cta").tap()
    let retry = app.readyButton("processing.error.retry")
    XCTAssertTrue(app.descendants(matching: .any)["processing.error.server_title"].exists)
    retry.tap()
    app.readyButton("processing.error.back").tap()

    let reference = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label CONTAINS %@", Self.reference)).firstMatch
    XCTAssertTrue(reference.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["redact.cta"].exists)
  }

  /// At Redaction Preview. Without an `endpoint` the letter goes where a Debug build sends it.
  @MainActor private func preview(endpoint: String?) throws -> XCUIApplication {
    let letter = try LetterFixtures.load("L06").text
    let app = XCUIApplication.brevhjelp(letter: letter, endpoint: endpoint, scansAtOnce: true)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    app.readyButton("review.yes").tap()
    return app
  }
}
