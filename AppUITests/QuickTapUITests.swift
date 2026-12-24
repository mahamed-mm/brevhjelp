import Network
import XCTest
import os

/// Quick taps of a real finger on the screens of a letter: nothing is sent without a press on Send
/// (P127). The letters have no ID number, because XCTest may keep a picture when a test fails.
///
/// Needs no mock proxy: the letter goes to a server of this test, on this machine only.
final class QuickTapUITests: XCTestCase {
  private static let letter = """
    NAV
    Vi har behandlet søknaden din om dagpenger. Du kan ringe oss hvis du har spørsmål om dette vedtaket.
    """

  override func setUp() {
    continueAfterFailure = false
  }

  /// With the smallest text, Send comes to where "Yes, this is right" was.
  @MainActor func testQuickTapsOnYesSendNothing() throws {
    let server = try CountingServer()
    let app = try launch(server, textSize: "UICTContentSizeCategoryXS")
    for taps in [2, 3, 5] {
      let yes = app.buttons["review.yes"]
      XCTAssertTrue(yes.waitForExistence(timeout: 10))
      rest()
      let place = yes.frame
      yes.tap(withNumberOfTaps: taps, numberOfTouches: 1)
      let send = app.buttons["redact.cta"]
      XCTAssertTrue(send.waitForExistence(timeout: 10))
      rest()
      XCTAssertTrue(send.exists)
      XCTAssertTrue(send.frame.contains(CGPoint(x: place.midX, y: place.midY)))
      XCTAssertEqual(server.requests, 0, "\(taps) taps")
      app.buttons["redact.back"].tap()
    }
  }

  /// With the largest text, Send is where Stop was. The letter was sent once, by the press.
  @MainActor func testQuickTapsOnStopDoNotSendAgain() throws {
    let server = try CountingServer()
    let app = try launch(server, textSize: "UICTContentSizeCategoryAccessibilityXXXL")
    let yes = app.buttons["review.yes"]
    XCTAssertTrue(yes.waitForExistence(timeout: 10))
    rest()
    while !yes.isHittable { app.swipeUp() }
    yes.tap()
    let send = app.buttons["redact.cta"]
    XCTAssertTrue(app.buttons["redact.jump"].waitForExistence(timeout: 10))
    rest()
    app.buttons["redact.jump"].tap()
    for (number, taps) in [2, 3, 5].enumerated() {
      XCTAssertTrue(send.waitForExistence(timeout: 10))
      rest()
      send.tap()
      let stop = app.buttons["processing.stop"]
      XCTAssertTrue(stop.waitForExistence(timeout: 10))
      rest()
      XCTAssertEqual(server.requests, number + 1)
      let place = stop.frame
      stop.tap(withNumberOfTaps: taps, numberOfTouches: 1)
      XCTAssertTrue(send.waitForExistence(timeout: 10))
      rest()
      XCTAssertTrue(send.exists)
      XCTAssertTrue(send.frame.contains(CGPoint(x: place.midX, y: place.midY)))
      XCTAssertEqual(server.requests, number + 1, "\(taps) taps")
    }
  }

  /// At Text Review.
  @MainActor private func launch(
    _ server: CountingServer, textSize: String
  ) throws -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment = [
      "BH_RESET": "1", "BH_SCAN": "1", "BH_LETTER": Self.letter, "BH_ENDPOINT": server.address,
    ]
    app.launchArguments = ["-UIPreferredContentSizeCategoryName", textSize]
    app.launch()
    let photos = app.buttons["debug.scanner.all"]
    XCTAssertTrue(photos.waitForExistence(timeout: 20))
    photos.tap()
    let done = app.buttons["multipage.done"]
    XCTAssertTrue(done.waitForExistence(timeout: 10))
    rest()
    while !done.isHittable { app.swipeUp() }
    done.tap()
    return app
  }

  /// Until nothing slides and every tap counts, and what was sent has arrived.
  @MainActor private func rest() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.5))
  }
}

/// Counts the letters it gets and never answers.
private final class CountingServer: Sendable {
  let address: String
  private let listener: NWListener
  private let count: OSAllocatedUnfairLock<Int>

  var requests: Int { count.withLock { $0 } }

  init() throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
    let listener = try NWListener(using: parameters)
    let count = OSAllocatedUnfairLock(initialState: 0)
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      connection.receive(minimumIncompleteLength: 5, maximumLength: 65_536) { data, _, _, _ in
        if data?.starts(with: Data("POST ".utf8)) == true { count.withLock { $0 += 1 } }
        // Held, so that the app goes on waiting.
        connection.stateUpdateHandler = { _ in _ = connection }
      }
    }
    let isReady = DispatchSemaphore(value: 0)
    listener.stateUpdateHandler = { if $0 == .ready { isReady.signal() } }
    listener.start(queue: .global())
    guard isReady.wait(timeout: .now() + 5) == .success, let port = listener.port else {
      throw URLError(.cannotConnectToHost)
    }
    (self.listener, self.count) = (listener, count)
    address = "http://127.0.0.1:\(port.rawValue)/v1/explain"
  }

  deinit { listener.cancel() }
}
