import XCTest

/// Flow 2 of docs/user-flows.md with a letter that has an ID number (L02): it is in no text on the
/// way to the result.
///
/// The app makes the number, new for each read and valid, so it may belong to someone. This test
/// does not know it. Its messages say what is missing or how many numbers there are, never what is
/// on the screen, and it never opens the letter's full text on Text Review, which shows the number.
///
/// Needs the mock proxy of tools/app-tests.sh on 8787.
final class Flow2IDNumberUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testIDNumberIsRemovedBeforeTheLetterIsSentAndTheDeadlineHasBothQuotes() throws {
    let letter = try LetterFixtures.load("L02").text
    let app = XCUIApplication.brevhjelp(letter: letter, scansAtOnce: true)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()

    // Text Review. All of the screen, and with it the card that says what was read.
    wait(for: "review.label.sender", in: app)
    _ = try textsWithoutNumbers(of: app)
    for row in ["review.label.date", "review.label.date_sentence"] { wait(for: row, in: app) }
    app.readyButton("review.yes").tap()

    // Redaction Preview, down to the end of the letter: the screen scrolls, and has all of it.
    wait(for: "redact.cta", in: app)
    let preview = try textsWithoutNumbers(of: app)
    let count = app.descendants(matching: .any)["redact.count.some"]
    XCTAssertTrue(count.exists, "nothing says that a number was removed")
    XCTAssertTrue(count.label.filter(\.isNumber) == "1", "the count of removed numbers is not 1")
    // The chip has words of the app where the letter has the number and the request our mark.
    let inItsPlace = preview.lazy.compactMap { text in
      text.range(of: "Fødselsnummer:").map { text[$0.upperBound...].prefix { $0 != "\n" } }
    }.first
    XCTAssertTrue(inItsPlace?.contains(where: \.isLetter) == true, "no chip after the label")
    XCTAssertTrue(inItsPlace?.contains("[") == false, "our mark stands there, not the chip")
    app.readyButton("redact.cta").tap()

    // The result. Its AI sheet comes by itself with the first one.
    app.readyButton("aisheet.cta").tap()
    wait(for: "deadline.label", in: app)
    _ = try textsWithoutNumbers(of: app)
    // The banner is one element: the date and its quotes are read together, in this order.
    let banner = app.descendants(matching: .any)["deadline.label"].label
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    let quote = try XCTUnwrap(
      banner.range(
        of: "Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet."),
      "the sentence with the deadline is missing")
    let date = banner[..<quote.lowerBound]
    XCTAssertTrue(date.contains("23") && date.contains("2026"), "the date is not above its quote")
    XCTAssertTrue(
      banner[quote.upperBound...].contains("Dato: 02.12.2026"),
      "the line with the letter's date is missing")
  }

  @MainActor private func wait(
    for identifier: String, in app: XCUIApplication, line: UInt = #line
  ) {
    let element = app.descendants(matching: .any)[identifier].firstMatch
    XCTAssertTrue(element.waitForExistence(timeout: 20), "no \(identifier)", line: line)
  }

  /// Every text of the screen, also of what has to be scrolled to. Fails when there is a run of 11
  /// digits in one of them, also with spaces or line ends between the digits.
  ///
  /// Call it first on a screen: when a tap or a search fails, XCTest can keep the texts of the
  /// screen, whatever the scheme says about attachments. With this failure it does not.
  @MainActor private func textsWithoutNumbers(
    of app: XCUIApplication, line: UInt = #line
  ) throws -> [String] {
    let texts = Self.texts(of: try app.snapshot())
    let numbers = texts.reduce(0) { $0 + $1.matches(of: /\d(?:\s*\d){10}/).count }
    XCTAssertTrue(numbers == 0, "\(numbers) runs of 11 digits in the texts", line: line)
    return texts
  }

  @MainActor private static func texts(of element: any XCUIElementSnapshot) -> [String] {
    let own = [element.label, element.title, element.value as? String, element.placeholderValue]
    return own.compactMap(\.self) + element.children.flatMap(texts)
  }
}
