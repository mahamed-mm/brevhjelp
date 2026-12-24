import XCTest

/// Flow 1 of docs/user-flows.md: the first launch, to a camera that is not allowed.
final class Flow1FirstLaunchUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor func testFirstLaunchThenTheAppOpensOnThePrimer() {
    let app = XCUIApplication.brevhjelp(camera: "denied")
    app.readyButton("lang.continue").tap()
    app.readyButton("privacy.cta").tap()
    app.readyButton("primer.cta").tap()
    app.readyButton("denied.not_now").tap()
    _ = app.readyButton("primer.cta")
    XCTAssertFalse(app.buttons["denied.not_now"].exists)

    app.terminate()
    let again = XCUIApplication.brevhjelp(reset: false, camera: "denied")
    _ = again.readyButton("primer.cta")
    XCTAssertFalse(again.buttons["lang.continue"].exists)
    XCTAssertFalse(again.buttons["privacy.cta"].exists)
  }
}
