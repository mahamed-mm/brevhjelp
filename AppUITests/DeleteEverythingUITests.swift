import XCTest

/// "Delete all data" in Settings, with a letter that has no ID number (L06).
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class DeleteEverythingUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testDeleteAllDataAsksAndThenLeavesANewApp() throws {
    let app = try scannerOpen()
    scan(app, isFirst: true)
    app.readyButton("result.keep").tap()
    turnOn(app)
    app.readyButton("result.done").tap()
    app.readyButton("primer.link.settings").tap()
    app.readyButton("settings.language").tap()
    app.readyButton("lang.option.nb").tap()

    try answer("confirm.cancel", in: app)
    XCTAssertFalse(app.buttons["lang.continue"].waitForExistence(timeout: 3), "deleted")
    XCTAssertTrue(app.buttons["settings.history.turn_off_button"].exists)
    XCTAssertEqual(
      app.buttons["settings.delete_all"].label, try word("settings.delete_all", "nb"))
    goBack(app)
    XCTAssertEqual(element(app, "primer.sentence").label, try word("primer.sentence", "nb"))
    app.readyButton("primer.link.history").tap()
    assertRows(app, 1)
    goBack(app)

    app.readyButton("primer.link.settings").tap()
    try answer("confirm.delete", in: app)

    // Language Select, with Somali marked.
    let somali = app.readyButton("lang.option.so")
    XCTAssertTrue(somali.isSelected)
    XCTAssertFalse(app.buttons["lang.option.nb"].isSelected)
    let next = app.readyButton("lang.continue")
    XCTAssertTrue(next.label.contains(try word("lang.continue", "so")), next.label)
    next.tap()
    app.readyButton("privacy.cta").tap()
    assertNoHistory(app)
    XCTAssertEqual(element(app, "primer.sentence").label, try word("primer.sentence", "so"))

    app.terminate()
    let again = XCUIApplication.brevhjelp(reset: false)
    assertNoHistory(again)
    XCTAssertFalse(again.buttons["lang.continue"].exists)
    XCTAssertEqual(element(again, "primer.sentence").label, try word("primer.sentence", "so"))
    // History is off, and turning it on shows that no letter is left on the phone.
    turnOnInSettings(again)
    assertEmptyList(again)
  }

  /// From Settings in bokmål: asks to delete all data and presses the button with this key.
  @MainActor private func answer(_ key: String, in app: XCUIApplication) throws {
    app.readyButton("settings.delete_all").tap()
    let question = alert(app)
    // The red button counts only when its alert has stood for a second (P189).
    pause(1.2)
    try press(key, on: question, "nb")
  }
}
