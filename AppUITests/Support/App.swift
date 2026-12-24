import XCTest

extension XCUIApplication {
  /// Starts the app as a UI test asks for it, by the keys of App/Debug/DebugLaunch.swift. What is
  /// not given is as the user gets it, except that `reset` starts as a new install does.
  ///
  /// `letter` is the text of a made-up letter, for the scanner and the recogniser to stand in with.
  /// `camera` is "notDetermined", "granted" or "denied". `scansAtOnce` starts after the first
  /// launch, in Somali, with the scanner open. `textSize` is the name of a content size category.
  /// Without `isReadable` no text is found in any photo.
  @MainActor static func brevhjelp(
    reset: Bool = true, letter: String? = nil, camera: String? = nil, endpoint: String? = nil,
    scansAtOnce: Bool = false, textSize: String? = nil, isReadable: Bool = true
  ) -> XCUIApplication {
    let app = XCUIApplication()
    var keys: [String: String] = [:]
    keys["BH_RESET"] = reset ? "1" : nil
    keys["BH_LETTER"] = letter
    keys["BH_LETTER_MODE"] = isReadable ? nil : "unreadable"
    keys["BH_CAMERA"] = camera
    keys["BH_ENDPOINT"] = endpoint
    keys["BH_SCAN"] = scansAtOnce ? "1" : nil
    // Each time a test looks at the screen, XCTest logs all texts of it in the app, and the result
    // bundle keeps that log, also of a test that passes. This turns the app's log off.
    keys["OS_ACTIVITY_MODE"] = "disable"
    app.launchEnvironment = keys
    if let textSize {
      app.launchArguments = ["-UIPreferredContentSizeCategoryName", textSize]
    }
    app.launch()
    return app
  }

  /// The element with this identifier, whatever kind it is.
  @MainActor func anyElement(_ identifier: String) -> XCUIElement {
    descendants(matching: .any)[identifier]
  }

  /// The button with this identifier, once its screen has come and a tap on it counts: it is
  /// scrolled to, and the screen has stood long enough to take taps.
  @MainActor func readyButton(
    _ identifier: String, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let button = buttons[identifier]
    XCTAssertTrue(
      button.waitForExistence(timeout: 20), "no button \(identifier)", file: file, line: line)
    // A screen takes no taps for a short while after it has come (App/TapLock.swift), and nothing
    // on it tells when that ends.
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.3))
    var swipes = 0
    while !button.isHittable && swipes < 30 {
      // Slowly, so that the page does not run on. A button that has been passed is above the
      // screen, or under its top bar.
      if button.frame.midY < frame.height / 8 {
        swipeDown(velocity: .slow)
      } else {
        swipeUp(velocity: .slow)
      }
      swipes += 1
    }
    XCTAssertTrue(button.isHittable, "\(identifier) cannot be tapped", file: file, line: line)
    return button
  }
}
