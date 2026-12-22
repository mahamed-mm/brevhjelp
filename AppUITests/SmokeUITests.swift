import XCTest

final class SmokeUITests: XCTestCase {
  @MainActor func testAppLaunches() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.staticTexts["Brevhjelp"].waitForExistence(timeout: 10))
  }
}
