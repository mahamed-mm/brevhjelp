import XCTest

/// Flow 6 of docs/user-flows.md, the saved letters, with a letter that has no ID number (L06).
///
/// Every question before a deletion is the system's alert, which opens half a second after the tap.
/// Cancel is followed by a wait for what a deletion would have brought, because the work of one
/// does not end with the alert.
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class Flow6HistoryUITests: XCTestCase {
  /// On one line of L06, and nowhere in the app's own words.
  private static let reference = "SKO-2026-TEST-06"

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testAKeptLetterOpensAndIsDeletedOnlyWhenConfirmed() throws {
    let app = try scannerOpen()
    scan(app, isFirst: true)
    XCTAssertFalse(element(app, "result.saved_on").exists)

    // The letter in work has the photo of its page under its text. This is what the saved copy
    // must not have, so it is looked for here too, with the same words.
    let photo = app.images.matching(
      NSPredicate(format: "label == %@", try word("fulltext.photo_a11y", "so", "1"))
    ).firstMatch
    app.readyButton("original.pill").tap()
    XCTAssertTrue(photo.waitForExistence(timeout: 10), "no photo of the letter in work")
    app.readyButton("fulltext.close").tap()

    app.readyButton("result.keep").tap()
    turnOn(app)
    assertSavedToday(app)
    XCTAssertTrue(app.buttons["result.delete"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["result.keep"].exists)
    app.readyButton("result.done").tap()
    _ = app.readyButton("primer.cta")

    app.readyButton("primer.link.history").tap()
    openFirstLetter(app)
    assertSavedToday(app)
    app.readyButton("original.pill").tap()
    let text = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label CONTAINS %@", Self.reference)).firstMatch
    XCTAssertTrue(text.waitForExistence(timeout: 10))
    XCTAssertFalse(photo.exists)
    app.readyButton("fulltext.close").tap()

    app.readyButton("result.delete").tap()
    try press("confirm.cancel", on: alert(app))
    assertStays(app, "history.empty")
    XCTAssertTrue(app.buttons["result.delete"].exists)

    app.readyButton("result.delete").tap()
    try press("confirm.delete", on: alert(app))
    XCTAssertTrue(element(app, "history.empty").waitForExistence(timeout: 10))
    XCTAssertEqual(rows(app).count, 0)
  }

  @MainActor func testSavedLettersOutliveTheAppAndDeleteAllEmptiesTheList() throws {
    let app = try scannerOpen()
    scan(app, isFirst: true)
    app.readyButton("result.keep").tap()
    turnOn(app)
    assertSavedToday(app)
    app.readyButton("result.done").tap()

    // With history on a result is saved as it arrives.
    app.readyButton("primer.cta").tap()
    scan(app, isFirst: false)
    assertSavedToday(app)
    XCTAssertFalse(app.buttons["result.keep"].exists)
    app.readyButton("result.done").tap()
    _ = app.readyButton("primer.cta")

    app.terminate()
    let again = XCUIApplication.brevhjelp(reset: false)
    again.readyButton("primer.link.history").tap()
    assertRows(again, 2)

    again.readyButton("history.delete_all").tap()
    try press("confirm.cancel", on: alert(again))
    assertStays(again, "history.empty")
    assertRows(again, 2)

    again.readyButton("history.delete_all").tap()
    try press("confirm.delete_all.cta", on: alert(again))
    XCTAssertTrue(element(again, "history.empty").waitForExistence(timeout: 10))
    XCTAssertEqual(rows(again).count, 0)
  }

  @MainActor func testTurningOffDeletesAndNoLetterIsKeptWhileOff() throws {
    let app = try scannerOpen()
    // History has never been on.
    scan(app, isFirst: true)
    app.readyButton("result.done").tap()
    assertNoHistory(app)
    turnOnInSettings(app)
    assertEmptyList(app)

    app.readyButton("primer.cta").tap()
    scan(app, isFirst: false)
    assertSavedToday(app)
    app.readyButton("result.done").tap()

    app.readyButton("primer.link.settings").tap()
    app.readyButton("settings.history.turn_off_button").tap()
    try press("confirm.cancel", on: alert(app))
    // The row is a button only while history is off.
    XCTAssertFalse(app.buttons["settings.history"].waitForExistence(timeout: 3))

    app.readyButton("settings.history.turn_off_button").tap()
    try press("confirm.turn_off.cta", on: alert(app))
    XCTAssertTrue(app.buttons["settings.history"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["settings.history.turn_off_button"].exists)
    goBack(app)
    assertNoHistory(app)

    // Turned off again: nothing of this letter is kept, and nothing of the deleted one comes back.
    app.readyButton("primer.cta").tap()
    scan(app, isFirst: false)
    XCTAssertFalse(element(app, "result.saved_on").exists)
    app.readyButton("result.done").tap()
    assertNoHistory(app)
    turnOnInSettings(app)
    assertEmptyList(app)
  }

  /// Ruling R4: the question is in the language of the app.
  @MainActor func testTheTitleOfEachAlertIsTheApprovedOneInEveryLanguage() throws {
    let app = try scannerOpen()
    scan(app, isFirst: true)
    app.readyButton("result.keep").tap()
    turnOn(app)
    assertSavedToday(app)
    app.readyButton("result.done").tap()

    for language in ["so", "nb", "en"] {
      app.readyButton("primer.link.settings").tap()
      if language != "so" {
        app.readyButton("settings.language").tap()
        app.readyButton("lang.option.\(language)").tap()
      }
      app.readyButton("settings.history.turn_off_button").tap()
      try cancel(alert(app), titled: "confirm.turn_off.title", language)
      goBack(app)

      app.readyButton("primer.link.history").tap()
      app.readyButton("history.delete_all").tap()
      try cancel(alert(app), titled: "confirm.delete_all.title", language)

      openFirstLetter(app)
      app.readyButton("result.delete").tap()
      try cancel(alert(app), titled: "confirm.delete_one.title", language)
      goBack(app)
      assertRows(app, 1)
      goBack(app)
    }
  }

  // MARK: What only this flow looks at

  /// "Saved on" with a date of this year.
  @MainActor private func assertSavedToday(
    _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    let saved = element(app, "result.saved_on")
    XCTAssertTrue(saved.waitForExistence(timeout: 10), "no saved line", file: file, line: line)
    let year = String(Calendar(identifier: .gregorian).component(.year, from: Date()))
    XCTAssertTrue(saved.label.contains(year), saved.label, file: file, line: line)
  }

  /// What a deletion would bring does not come.
  @MainActor private func assertStays(
    _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertFalse(
      element(app, identifier).waitForExistence(timeout: 3), "deleted", file: file, line: line)
  }

  @MainActor private func cancel(
    _ alert: XCUIElement, titled key: String, _ language: String,
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let title = try word(key, language)
    XCTAssertTrue(
      alert.label == title || alert.staticTexts[title].exists, "\(key) in \(language)", file: file,
      line: line)
    try press("confirm.cancel", on: alert, language, file: file, line: line)
  }
}
