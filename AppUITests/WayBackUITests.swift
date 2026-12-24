import XCTest

/// The way back by the swipe from the edge, in a language read from left to right. The letter is
/// made up and has no ID number.
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class WayBackUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testTheSwipeFromTheLeadingEdgeGoesBackAndTheOneFromTheTrailingEdgeDoesNot()
    throws
  {
    let app = try scannerOpen()
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    // Back from Text Review is the page prompt (P82).
    swipes(app, on: "review.yes", leadTo: "multipage.done")

    app.readyButton("multipage.done").tap()
    app.readyButton("review.yes").tap()
    app.readyButton("redact.cta").tap()
    let understood = app.readyButton("aisheet.cta")
    pause(0.5)
    understood.tap()
    XCTAssertTrue(understood.waitForNonExistence(timeout: 10))
    app.readyButton("result.keep").tap()
    turnOn(app)
    app.readyButton("result.done").tap()

    app.readyButton("primer.link.settings").tap()
    swipes(app, on: "settings.language", leadTo: "primer.cta")

    app.readyButton("primer.link.history").tap()
    openFirstLetter(app)
    swipes(app, on: "original.pill", leadTo: "history.row.saved")
  }

  /// On the screen that has `here`: nothing from the trailing edge, then back from the leading one.
  @MainActor private func swipes(
    _ app: XCUIApplication, on here: String, leadTo there: String,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    _ = app.readyButton(here, file: file, line: line)
    swipe(app, from: 0.999, to: 0.1)
    pause(1.5)
    XCTAssertTrue(app.buttons[here].isHittable, "\(here) has gone", file: file, line: line)
    XCTAssertFalse(app.buttons[there].exists, "\(there) has come", file: file, line: line)

    swipe(app, from: 0.001, to: 0.9)
    XCTAssertTrue(
      app.buttons[there].firstMatch.waitForExistence(timeout: 10), "no way back from \(here)",
      file: file, line: line)
    XCTAssertTrue(
      app.buttons[here].waitForNonExistence(timeout: 10), "\(here) stayed", file: file, line: line)
  }

  /// Across the middle of the screen, from and to a share of its width.
  @MainActor private func swipe(_ app: XCUIApplication, from: CGFloat, to: CGFloat) {
    let window = app.windows.firstMatch
    window.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
      .press(
        forDuration: 0.05,
        thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)))
  }
}
