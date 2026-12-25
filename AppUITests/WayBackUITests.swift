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
    // Between two groups of rows: a row takes a finger that is lifted on it for a tap.
    let gap = app.readyButton("settings.delete_all").frame.minY - 12
    swipes(app, on: "settings.language", leadTo: "primer.cta", at: gap)

    app.readyButton("primer.link.history").tap()
    openFirstLetter(app)
    swipes(app, on: "original.pill", leadTo: "history.row.saved")
  }

  /// On the screen that has `here`: nothing from the trailing edge, then back from the leading one.
  /// `height` is where, from the top of the screen, without it the middle.
  @MainActor private func swipes(
    _ app: XCUIApplication, on here: String, leadTo there: String, at height: CGFloat? = nil,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    _ = app.readyButton(here, file: file, line: line)
    swipe(app, from: 0.999, to: 0.1, at: height)
    pause(1.5)
    XCTAssertTrue(app.buttons[here].isHittable, "\(here) has gone", file: file, line: line)
    XCTAssertFalse(app.buttons[there].exists, "\(there) has come", file: file, line: line)

    swipe(app, from: 0.001, to: 0.9, at: height)
    XCTAssertTrue(
      app.buttons[there].firstMatch.waitForExistence(timeout: 10), "no way back from \(here)",
      file: file, line: line)
    XCTAssertTrue(
      app.buttons[here].waitForNonExistence(timeout: 10), "\(here) stayed", file: file, line: line)
  }

  /// From and to a share of the screen's width.
  @MainActor private func swipe(
    _ app: XCUIApplication, from: CGFloat, to: CGFloat, at height: CGFloat?
  ) {
    let window = app.windows.firstMatch
    let y = height.map { $0 / window.frame.height } ?? 0.5
    window.coordinate(withNormalizedOffset: CGVector(dx: from, dy: y))
      .press(
        forDuration: 0.05,
        thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: to, dy: y)))
  }
}
