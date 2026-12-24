import XCTest

/// The ways through the app and the looks at it that the flows of the saved letters, of the
/// language and of "Delete all data" share. Every letter is made up and has no ID number.
extension XCTestCase {
  // MARK: The way through the app

  @MainActor func scannerOpen() throws -> XCUIApplication {
    .brevhjelp(letter: try LetterFixtures.load("L06").text, scansAtOnce: true)
  }

  /// From the open scanner to the result. The first result of an install brings the AI sheet.
  @MainActor func scan(_ app: XCUIApplication, isFirst: Bool) {
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    app.readyButton("review.yes").tap()
    app.readyButton("redact.cta").tap()
    if isFirst { app.readyButton("aisheet.cta").tap() }
    XCTAssertTrue(app.buttons["result.done"].waitForExistence(timeout: 20))
  }

  /// "Turn on history" on the explanation sheet.
  @MainActor func turnOn(_ app: XCUIApplication) {
    let button = app.readyButton("hsheet.cta")
    // The sheet's buttons take no tap for longer than a screen does.
    pause(0.5)
    button.tap()
    XCTAssertTrue(button.waitForNonExistence(timeout: 10))
  }

  /// From Camera Primer, and back to it.
  @MainActor func turnOnInSettings(_ app: XCUIApplication) {
    app.readyButton("primer.link.settings").tap()
    app.readyButton("settings.history").tap()
    turnOn(app)
    XCTAssertTrue(app.buttons["settings.history.turn_off_button"].waitForExistence(timeout: 10))
    goBack(app)
  }

  /// The button of the top bar, which has no identifier.
  @MainActor func goBack(_ app: XCUIApplication) {
    let back = app.navigationBars.buttons.firstMatch
    XCTAssertTrue(back.waitForExistence(timeout: 10), "no way back")
    pause(1)
    back.tap()
  }

  @MainActor func openFirstLetter(_ app: XCUIApplication) {
    let row = rows(app).element(boundBy: 0)
    XCTAssertTrue(row.waitForExistence(timeout: 10), "no saved letter in the list")
    pause(1)
    row.tap()
  }

  /// For what nothing on the screen tells the end of.
  @MainActor func pause(_ seconds: TimeInterval) {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
  }

  // MARK: What is on the screen

  @MainActor func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
    app.descendants(matching: .any)[identifier]
  }

  @MainActor func rows(_ app: XCUIApplication) -> XCUIElementQuery {
    app.buttons.matching(identifier: "history.row.saved")
  }

  @MainActor func assertRows(
    _ app: XCUIApplication, _ count: Int, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      rows(app).element(boundBy: count - 1).waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(rows(app).count, count, file: file, line: line)
  }

  /// Camera Primer without the way to saved letters.
  @MainActor func assertNoHistory(
    _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    _ = app.readyButton("primer.cta", file: file, line: line)
    XCTAssertFalse(app.buttons["primer.link.history"].exists, file: file, line: line)
  }

  /// From Camera Primer to the list, which has nothing in it, and back.
  @MainActor func assertEmptyList(
    _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) {
    app.readyButton("primer.link.history", file: file, line: line).tap()
    XCTAssertTrue(
      element(app, "history.empty").waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(rows(app).count, 0, file: file, line: line)
    goBack(app)
  }

  // MARK: The alerts

  @MainActor func alert(
    _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let alert = app.alerts.firstMatch
    XCTAssertTrue(alert.waitForExistence(timeout: 10), "no question", file: file, line: line)
    return alert
  }

  /// By the identifier, or by the approved words where the system's alert does not keep it.
  @MainActor func press(
    _ key: String, on alert: XCUIElement, _ language: String = "so",
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let button = alert.buttons.matching(
      NSPredicate(format: "identifier == %@ OR label == %@", key, try word(key, language))
    ).firstMatch
    XCTAssertTrue(button.waitForExistence(timeout: 10), "no button \(key)", file: file, line: line)
    // A red button counts only when its alert has stood for a second (P189).
    if key != "confirm.cancel" { pause(1.2) }
    button.tap()
    XCTAssertTrue(alert.waitForNonExistence(timeout: 10), file: file, line: line)
  }

  // MARK: The approved words

  /// The words that the app ships, from its string catalogue in the repository. `argument` takes
  /// the place of the one placeholder.
  func word(_ key: String, _ language: String, _ argument: String = "") throws -> String {
    let file = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../App/Resources/Localizable.xcstrings").standardizedFileURL
    let catalogue = try JSONDecoder().decode(Catalogue.self, from: Data(contentsOf: file))
    let value = try XCTUnwrap(
      catalogue.strings[key]?.localizations?[language]?.stringUnit?.value,
      "no \(language) for \(key)")
    return value.replacingOccurrences(of: "%@", with: argument)
  }
}

private struct Catalogue: Decodable {
  struct Entry: Decodable {
    struct Localization: Decodable {
      struct Unit: Decodable { let value: String }
      let stringUnit: Unit?
    }
    let localizations: [String: Localization]?
  }
  let strings: [String: Entry]
}
