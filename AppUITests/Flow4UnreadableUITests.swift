import XCTest

/// Flow 4 of docs/user-flows.md: photos in which no text is found, twice, and then the way to the
/// sender. Nothing is sent, and no proxy is needed.
final class Flow4UnreadableUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testSecondFailureAddsATipAndThePickerLeadsToTheSender() throws {
    let letter = try LetterFixtures.load("L06").text
    let app = XCUIApplication.brevhjelp(letter: letter, scansAtOnce: true, isReadable: false)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    let retry = app.readyButton("unread.retry")
    XCTAssertTrue(app.anyElement("unread.heading").exists)
    XCTAssertFalse(app.anyElement("unread.tip4").exists)

    retry.tap()
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    let cannot = app.readyButton("unread.cant")
    XCTAssertTrue(app.anyElement("unread.tip4").exists)

    cannot.tap()
    app.readyButton("picker.nav").tap()
    let back = app.readyButton("picker.back")
    XCTAssertTrue(app.links["link.row"].exists)

    back.tap()
    app.readyButton("picker.kommune").tap()
    _ = app.readyButton("picker.back")
    XCTAssertTrue(app.anyElement("picker.fallback").exists)
    XCTAssertFalse(app.anyElement("link.row").exists)

    app.readyButton("sheet.close").tap()
    app.readyButton("unread.close").tap()
    _ = app.readyButton("primer.cta")
  }
}
