import XCTest

/// The safety rules of CLAUDE.md on every kind of result, as a user meets them. The letters have
/// no ID number, because XCTest may keep a picture when a test fails.
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class GuardrailUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// A sure result with a date (L06, L19) and both results the app is not sure of: L20, and L01
  /// without its ID number line, as in Flow 3.
  @MainActor func testEveryResultNamesTheAIAndOpensTheLetterAndQuotesItsDeadline() throws {
    let partial = try LetterFixtures.load("L01")
    let withoutNumber = partial.text.split(separator: "\n", omittingEmptySubsequences: false)
      .filter { !$0.contains("[ID number removed]") }
      .joined(separator: "\n")
    let server = try AnsweringServer(body: partial.json)

    for id in ["L06", "L19", "L20"] {
      let letter = try LetterFixtures.load(id)
      try check(id, text: letter.text, answer: letter.json, endpoint: nil)
    }
    try check("L01", text: withoutNumber, answer: partial.json, endpoint: server.address)
  }

  /// Judged by Safari's bar, so that no page of the internet is needed.
  @MainActor func testTheOfficialLinkOpensSafarisPageInTheAppAndClosesAgain() throws {
    let app = result(of: try LetterFixtures.load("L06").text, endpoint: nil)
    let link = app.anyElement("link.row")
    XCTAssertTrue(link.waitForExistence(timeout: 10))
    var swipes = 0
    while !link.isHittable && swipes < 12 {
      app.swipeUp()
      swipes += 1
    }
    pause(1)
    link.tap()

    let close = app.otherElements["TopBrowserBar"].buttons["Close"]
    XCTAssertTrue(close.waitForExistence(timeout: 20), "no page of Safari")
    // Only Safari's own bar: the result and its letter, which name the site too, stay in the tree
    // behind the page.
    let address = app.otherElements["TopBrowserBar"].buttons["URL"]
    XCTAssertTrue(address.waitForExistence(timeout: 20), "no address in Safari's bar")
    let site = address.value as? String ?? ""
    XCTAssertTrue(site.contains("skatteetaten.no"), site)

    close.tap()
    XCTAssertTrue(close.waitForNonExistence(timeout: 10))
    XCTAssertTrue(link.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["result.done"].exists)
  }

  /// `answer` is what the server says of the letter.
  @MainActor private func check(
    _ id: String, text: String, answer: Data, endpoint: String?
  ) throws {
    let app = result(of: text, endpoint: endpoint)

    let disclosure = app.buttons["result.disclosure"]
    XCTAssertTrue(disclosure.waitForExistence(timeout: 10), "\(id): no line about the AI")
    XCTAssertTrue(disclosure.isHittable, "\(id): the line about the AI is not on the screen")
    XCTAssertTrue(disclosure.label.contains(try word("result.disclosure", "so")), id)

    // A deadline that is shown has the letter's sentence with it; without one, no date stands.
    let banner = app.anyElement("deadline.label")
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let deadline = try decoder.decode(Deadline.self, from: answer)
    if deadline.deadline != nil {
      XCTAssertTrue(banner.waitForExistence(timeout: 10), "\(id): no deadline")
      let quote = oneLine(try XCTUnwrap(deadline.deadlineSourceQuote))
      XCTAssertTrue(oneLine(banner.label).contains(quote), "\(id): \(banner.label)")
    } else if banner.exists {
      XCTAssertNil(banner.label.rangeOfCharacter(from: .decimalDigits), "\(id): \(banner.label)")
    }

    app.readyButton("original.pill").tap()
    let sheet = app.scrollViews.containing(.button, identifier: "fulltext.close").firstMatch
    XCTAssertTrue(sheet.waitForExistence(timeout: 10), "\(id): the letter text did not open")
    // A whole line of the letter's first page.
    let line = try XCTUnwrap(
      text.split(separator: "\n").map(String.init).first { $0.count > 40 }, id)
    let shown = sheet.descendants(matching: .any)
      .matching(NSPredicate(format: "label CONTAINS %@", line)).firstMatch
    XCTAssertTrue(shown.waitForExistence(timeout: 10), "\(id): the text is not the letter's")
    app.terminate()
  }

  /// At the result, with the AI sheet closed.
  @MainActor private func result(of letter: String, endpoint: String?) -> XCUIApplication {
    let app = XCUIApplication.brevhjelp(letter: letter, endpoint: endpoint, scansAtOnce: true)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    app.readyButton("review.yes").tap()
    app.readyButton("redact.cta").tap()
    let understood = app.readyButton("aisheet.cta")
    // The sheet may take no tap for longer than a screen does.
    pause(0.5)
    understood.tap()
    XCTAssertTrue(understood.waitForNonExistence(timeout: 10))
    return app
  }

  private func oneLine(_ text: String) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }
}

private struct Deadline: Decodable {
  let deadline: String?
  let deadlineSourceQuote: String?
}
