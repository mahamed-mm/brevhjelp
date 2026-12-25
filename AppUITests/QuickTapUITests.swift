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
    let app = launch(server, textSize: "UICTContentSizeCategoryXS")
    for taps in [2, 3, 5] {
      let yes = app.readyButton("review.yes")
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
    let app = launch(server, textSize: "UICTContentSizeCategoryAccessibilityXXXL")
    app.readyButton("review.yes").tap()
    let send = app.buttons["redact.cta"]
    app.readyButton("redact.jump").tap()
    for (number, taps) in [2, 3, 5].enumerated() {
      app.readyButton("redact.cta").tap()
      let stop = app.readyButton("processing.stop")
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

  /// "Scan a letter" stands below "Not now", with its links under it.
  @MainActor func testQuickTapsOnNotNowPressNothingOnThePrimer() {
    let app = XCUIApplication.brevhjelp(camera: "denied")
    app.readyButton("lang.continue").tap()
    app.readyButton("privacy.cta").tap()
    for taps in [2, 3, 5] {
      app.readyButton("primer.cta").tap()
      app.readyButton("denied.not_now").tap(withNumberOfTaps: taps, numberOfTouches: 1)
      XCTAssertTrue(app.buttons["primer.cta"].waitForExistence(timeout: 10), "\(taps) taps")
      rest()
      XCTAssertTrue(app.buttons["primer.cta"].isHittable, "\(taps) taps")
      XCTAssertFalse(app.buttons["denied.not_now"].exists, "\(taps) taps")
    }
  }

  /// Each "Try again" sends once, and nothing was sent before the press on Send.
  @MainActor func testQuickTapsOnTryAgainSendOnce() throws {
    let server = try CountingServer(isFailing: true)
    let app = launch(server, textSize: "UICTContentSizeCategoryL")
    app.readyButton("review.yes").tap()
    rest()
    XCTAssertEqual(server.requests, 0, "sent before the press on Send")
    app.readyButton("redact.cta").tap()
    _ = app.readyButton("processing.error.retry")
    XCTAssertEqual(server.requests, 1)
    for (number, taps) in [2, 3, 5].enumerated() {
      app.readyButton("processing.error.retry")
        .tap(withNumberOfTaps: taps, numberOfTouches: 1)
      rest()
      XCTAssertTrue(app.buttons["processing.error.retry"].waitForExistence(timeout: 10))
      XCTAssertEqual(server.requests, number + 2, "\(taps) taps")
    }
  }

  /// What the user meets, not a proof of the page's lock: the website's row never comes to where
  /// NAV was, at any of the five text sizes that were tried.
  @MainActor func testDoubleTapOnASenderOpensNoPage() throws {
    let app = try unreadable()
    app.readyButton("multipage.done").tap()
    app.readyButton("unread.cant").tap()
    app.readyButton("picker.nav").doubleTap()
    XCTAssertFalse(
      app.otherElements["TopBrowserBar"].waitForExistence(timeout: 5), "a page opened")
    XCTAssertTrue(app.buttons["picker.back"].exists, "the sender's page is gone")
    XCTAssertTrue(app.links["link.row"].exists, "the sender's page is gone")
  }

  /// The card "we couldn't read it" comes while the finger is still tapping on Done. Also green
  /// without the card's lock: XCTest's taps are over before the card takes any.
  @MainActor func testQuickTapsOnDonePressNothingOnTheCard() throws {
    for taps in [2, 5] {
      let app = try unreadable()
      app.readyButton("multipage.done").tap(withNumberOfTaps: taps, numberOfTouches: 1)
      let retry = app.buttons["unread.retry"]
      XCTAssertTrue(retry.waitForExistence(timeout: 10), "\(taps) taps: no card")
      rest()
      XCTAssertTrue(retry.isHittable, "\(taps) taps: the card does not stand")
      XCTAssertTrue(app.anyElement("unread.heading").exists, "\(taps) taps: the letter has ended")
      XCTAssertFalse(app.buttons["debug.scanner.all"].exists, "\(taps) taps: the scanner is open")
      XCTAssertFalse(app.buttons["picker.nav"].exists, "\(taps) taps: the picker is open")
      app.terminate()
    }
  }

  /// At the page prompt, with photos in which no text is found.
  @MainActor private func unreadable() throws -> XCUIApplication {
    let app = XCUIApplication.brevhjelp(
      letter: Self.letter, scansAtOnce: true, isReadable: false)
    app.readyButton("debug.scanner.all").tap()
    return app
  }

  /// At Text Review.
  @MainActor private func launch(
    _ server: CountingServer, textSize: String
  ) -> XCUIApplication {
    let app = XCUIApplication.brevhjelp(
      letter: Self.letter, endpoint: server.address, scansAtOnce: true, textSize: textSize)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    return app
  }

  /// Until nothing slides and every tap counts, and what was sent has arrived.
  @MainActor private func rest() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.5))
  }
}

/// Counts the letters it gets. It never answers, or fails each one when `isFailing`.
private final class CountingServer: Sendable {
  let address: String
  private let listener: NWListener
  private let count: OSAllocatedUnfairLock<Int>

  var requests: Int { count.withLock { $0 } }

  init(isFailing: Bool = false) throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
    let listener = try NWListener(using: parameters)
    let count = OSAllocatedUnfairLock(initialState: 0)
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      connection.receive(minimumIncompleteLength: 5, maximumLength: 65_536) { data, _, _, _ in
        if data?.starts(with: Data("POST ".utf8)) == true { count.withLock { $0 += 1 } }
        guard isFailing else {
          // Held, so that the app goes on waiting.
          connection.stateUpdateHandler = { _ in _ = connection }
          return
        }
        let answer = "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 0\r\n"
        connection.send(
          content: Data("\(answer)Connection: close\r\n\r\n".utf8),
          completion: .contentProcessed { _ in connection.cancel() })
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
