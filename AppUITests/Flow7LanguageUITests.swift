import XCTest

/// Flow 7 of docs/user-flows.md, changing the language, with a letter that has no ID number (L06).
///
/// The words of the app are compared with the string catalogue that it ships, and the words of the
/// explanation with the expected output of the letter, which is what the mock proxy answers.
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class Flow7LanguageUITests: XCTestCase {
  private static let languages = ["so", "nb", "en"]

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testTheLanguageOfTheAppChangesEveryScreenAndStays() throws {
    let explanation = try Explanation.load()
    let app = try scannerOpen()
    scan(app, isFirst: true)
    app.readyButton("result.keep").tap()
    turnOn(app)
    app.readyButton("result.done").tap()

    app.readyButton("primer.link.settings").tap()
    app.readyButton("settings.language").tap()
    app.readyButton("lang.option.nb").tap()
    try assertSettings(app, "nb")
    goBack(app)
    try assertStart(app, "nb")
    try lookAtTheSavedLetter(app, "nb", explanation)

    // On the screen of the choice, now that the app is not in Somali.
    app.readyButton("primer.link.settings").tap()
    app.readyButton("settings.language").tap()
    try assertEachLanguageNamesItself(app)
    goBack(app)
    goBack(app)

    app.terminate()
    let again = XCUIApplication.brevhjelp(reset: false)
    try assertStart(again, "nb")
    try lookAtTheSavedLetter(again, "nb", explanation)
    again.readyButton("primer.link.settings").tap()
    try assertSettings(again, "nb")
  }

  @MainActor func testTheLanguageOfTheExplanationIsForOneResultOnly() throws {
    let explanation = try Explanation.load()
    let app = try scannerOpen()
    scan(app, isFirst: true)
    XCTAssertTrue(text(app, explanation.summary["so"]!).waitForExistence(timeout: 10))
    XCTAssertFalse(text(app, explanation.summary["en"]!).exists)

    app.readyButton("result.lang.en").tap()
    XCTAssertTrue(
      text(app, explanation.summary["en"]!).waitForExistence(timeout: 10), "no English")
    XCTAssertTrue(text(app, explanation.summary["so"]!).waitForNonExistence(timeout: 10))
    XCTAssertTrue(item(app, explanation.firstItem["en"]!).exists)

    // The app's own words and the letter's stay as they were.
    try assertLabel(element(app, "result.summary_label"), contains: "result.summary_label", "so")
    try assertLabel(app.buttons["result.done"], contains: "result.done", "so")
    try assertLabel(app.buttons["result.keep"], contains: "result.keep", "so")
    let banner = element(app, "deadline.label").label
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    XCTAssertTrue(banner.contains(explanation.deadlineQuote), banner)

    app.readyButton("result.done").tap()
    try assertStart(app, "so")

    app.readyButton("primer.cta").tap()
    scan(app, isFirst: false)
    XCTAssertTrue(text(app, explanation.summary["so"]!).waitForExistence(timeout: 10))
    XCTAssertFalse(text(app, explanation.summary["en"]!).exists)
    XCTAssertTrue(app.buttons["result.lang.so"].isSelected)
    XCTAssertFalse(app.buttons["result.lang.en"].isSelected)
  }

  // MARK: What is on the screen

  /// Camera Primer, with history on or off.
  @MainActor private func assertStart(
    _ app: XCUIApplication, _ language: String, file: StaticString = #filePath, line: UInt = #line
  ) throws {
    try assertLabel(
      app.readyButton("primer.cta", file: file, line: line), contains: "primer.cta", language,
      file: file, line: line)
    XCTAssertEqual(
      element(app, "primer.sentence").label, try word("primer.sentence", language), file: file,
      line: line)
    try assertLabel(
      app.buttons["primer.link.settings"], contains: "primer.link.settings", language, file: file,
      line: line)
  }

  /// Settings with history on.
  @MainActor private func assertSettings(
    _ app: XCUIApplication, _ language: String, file: StaticString = #filePath, line: UInt = #line
  ) throws {
    let title = app.navigationBars.staticTexts[try word("settings.title", language)]
    XCTAssertTrue(title.waitForExistence(timeout: 10), "title", file: file, line: line)
    let row = app.buttons["settings.language"]
    XCTAssertEqual(row.label, try word("settings.language", language), file: file, line: line)
    let name = try word("lang.option.\(language)", language)
    XCTAssertEqual(row.value as? String, name, file: file, line: line)
    for key in ["settings.delete_all", "settings.history.turn_off_button"] {
      try assertLabel(app.buttons[key], contains: key, language, file: file, line: line)
    }
  }

  /// From Camera Primer to the one saved letter, and back.
  @MainActor private func lookAtTheSavedLetter(
    _ app: XCUIApplication, _ language: String, _ explanation: Explanation,
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    app.readyButton("primer.link.history", file: file, line: line).tap()
    openFirstLetter(app)
    XCTAssertTrue(
      text(app, explanation.summary[language]!).waitForExistence(timeout: 10),
      "no explanation in \(language)", file: file, line: line)
    XCTAssertFalse(text(app, explanation.summary["so"]!).exists, file: file, line: line)
    XCTAssertTrue(item(app, explanation.firstItem[language]!).exists, file: file, line: line)
    try assertLabel(
      element(app, "result.summary_label"), contains: "result.summary_label", language, file: file,
      line: line)
    try assertLabel(
      app.buttons["result.delete"], contains: "result.delete", language, file: file, line: line)
    let done = app.readyButton("result.done", file: file, line: line)
    try assertLabel(done, contains: "result.done", language, file: file, line: line)
    done.tap()
    assertRows(app, 1, file: file, line: line)
    goBack(app)
  }

  /// The heading stands once in every language, and each row has the name of its language as the
  /// language itself writes it.
  @MainActor private func assertEachLanguageNamesItself(
    _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
  ) throws {
    for language in Self.languages {
      let row = app.readyButton("lang.option.\(language)", file: file, line: line)
      XCTAssertEqual(
        row.label, try word("lang.option.\(language)", language), file: file, line: line)
    }
    let headings = app.descendants(matching: .any).matching(identifier: "lang.heading")
    XCTAssertEqual(
      headings.allElementsBoundByIndex.map(\.label),
      try Self.languages.map { try word("lang.heading", $0) }, file: file, line: line)
  }

  /// A button has a symbol beside its words, so the words are looked for in its label.
  @MainActor private func assertLabel(
    _ element: XCUIElement, contains key: String, _ language: String,
    file: StaticString = #filePath, line: UInt = #line
  ) throws {
    XCTAssertTrue(element.waitForExistence(timeout: 10), "no \(key)", file: file, line: line)
    let words = try word(key, language)
    XCTAssertTrue(element.label.contains(words), "\(element.label): \(key)", file: file, line: line)
  }

  @MainActor private func text(_ app: XCUIApplication, _ words: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", words)).firstMatch
  }

  /// A thing that the letter says is read together with its sentence of the letter.
  @MainActor private func item(_ app: XCUIApplication, _ words: String) -> XCUIElement {
    app.descendants(matching: .any)
      .matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
  }
}

/// What the mock proxy answers for L06, from the letter's file.
private struct Explanation {
  /// By the code of the language.
  let summary: [String: String]
  let firstItem: [String: String]
  let deadlineQuote: String

  private struct Output: Decodable {
    struct Item: Decodable {
      let textSo, textNbEasy, textEn: String
    }
    let summarySo, summaryNbEasy, summaryEn, deadlineSourceQuote: String
    let whatToDo: [Item]
  }

  static func load() throws -> Explanation {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let output = try decoder.decode(Output.self, from: LetterFixtures.load("L06").json)
    let item = try XCTUnwrap(output.whatToDo.first)
    return Explanation(
      summary: ["so": output.summarySo, "nb": output.summaryNbEasy, "en": output.summaryEn],
      firstItem: ["so": item.textSo, "nb": item.textNbEasy, "en": item.textEn],
      deadlineQuote: output.deadlineSourceQuote)
  }
}
