import XCTest

/// Flow 5 of docs/user-flows.md with L05, a letter of two pages. Nothing is sent, and no proxy is
/// needed.
final class Flow5PagesUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testPagesCanBeAddedRemovedAndStartedOver() throws {
    let letter = try LetterFixtures.load("L05").text
    let app = XCUIApplication.brevhjelp(letter: letter, scansAtOnce: true)
    let pages = app.buttons.matching(identifier: "page.a11y.thumb")
    app.readyButton("debug.scanner.one").tap()
    assertPages(1, in: app)

    addPage(to: app)
    assertPages(2, in: app)

    // The dialog of a page has no Cancel on iOS 27: a tap outside closes it.
    pages.element(boundBy: 1).tap()
    // XCTest finds the button of the system's popover twice.
    let remove = app.buttons.matching(identifier: "pageactions.remove").firstMatch
    XCTAssertTrue(remove.waitForExistence(timeout: 10))
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
    XCTAssertTrue(remove.waitForNonExistence(timeout: 10))
    assertPages(2, in: app)

    // A press in the first second removes nothing, and the dialog comes again (P198). No wait
    // before the press: `waitForExistence` looks for the first time after a second.
    let opened = Date()
    pages.element(boundBy: 1).tap()
    remove.tap()
    let pressed = Date().timeIntervalSince(opened)
    pause(2)
    XCTAssertTrue(remove.exists, "no dialog again, pressed \(pressed) s after the page")

    // It counts only when the dialog has stood for a second. Not `readyButton`: XCTest calls a
    // button of this dialog not hittable, and a swipe closes it.
    pause(1.2)
    remove.tap()
    XCTAssertTrue(pages.element(boundBy: 1).waitForNonExistence(timeout: 10))
    assertPages(1, in: app)

    addPage(to: app)
    assertPages(2, in: app)

    app.readyButton("multipage.start_over").tap()
    // Back at the camera, and nothing of the old pages comes with the next one.
    app.readyButton("debug.scanner.one").tap()
    assertPages(1, in: app)

    // Cancel on the page prompt ends the letter (P109).
    app.readyButton("pageactions.cancel").tap()
    _ = app.readyButton("primer.cta")
    XCTAssertFalse(app.anyElement("multipage.question").exists)
  }

  @MainActor private func addPage(to app: XCUIApplication) {
    app.readyButton("multipage.add").tap()
    app.readyButton("debug.scanner.one").tap()
  }

  /// At the page prompt, by its photos and by the number in its line of words.
  @MainActor private func assertPages(
    _ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    _ = app.readyButton("multipage.done", file: file, line: line)
    XCTAssertEqual(
      app.buttons.matching(identifier: "page.a11y.thumb").count, count, file: file, line: line)
    let words = app.anyElement("multipage.count").label
    XCTAssertTrue(words.contains(String(count)), words, file: file, line: line)
  }
}
