import XCTest

final class SmokeUITests: XCTestCase {
  /// From clean settings, the app starts on Language Select.
  @MainActor func testAppLaunches() {
    let app = XCUIApplication()
    app.launchEnvironment["BH_RESET"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["lang.continue"].waitForExistence(timeout: 10))
  }
}
