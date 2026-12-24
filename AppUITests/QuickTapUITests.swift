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

  /// The second tap is put where the official page's row comes, if that is on NAV's row, and on
  /// the middle of NAV's row if not. Only at a size of the first kind can the page's lock be seen,
  /// so there has to be one.
  @MainActor func testDoubleTapOnASenderOpensNoPage() throws {
    var tried = 0
    for size in ["L", "XXXL", "AccessibilityM", "AccessibilityXXXL"] {
      let app = try unreadable(textSize: "UICTContentSizeCategory\(size)")
      app.readyButton("multipage.done").tap()
      app.readyButton("unread.cant").tap()
      let row = app.readyButton("picker.nav")
      let was = row.frame
      row.tap()
      let back = app.readyButton("picker.back")
      let link = app.links["link.row"]
      XCTAssertTrue(link.waitForExistence(timeout: 10))
      let comes = link.frame
      back.tap()
      let again = app.readyButton("picker.nav").frame
      let shared = again.intersection(comes)
      print("picker \(size): NAV \(again), the page's row \(comes), shared \(shared)")
      let isShared = !shared.isNull && shared.height >= 8
      if isShared { tried += 1 }
      point(isShared ? shared : again, in: app).doubleTap()
      let safari = app.otherElements["TopBrowserBar"]
      XCTAssertFalse(safari.waitForExistence(timeout: 5), "\(size): a page opened")
      XCTAssertTrue(back.exists, "\(size): the sender's page is gone")
      XCTAssertTrue(link.exists, "\(size): the sender's page is gone")
      app.terminate()
    }
    XCTAssertGreaterThan(tried, 0, "at no size does the page's row come to where NAV's was")
  }

  /// The card "we couldn't read it" comes while the finger is still tapping on Done. Where one of
  /// its buttons comes to Done's place, the second tap is put there.
  @MainActor func testQuickTapsOnDonePressNothingOnTheCard() throws {
    for size in ["XS", "L", "XXXL"] {
      let first = try unreadable(textSize: "UICTContentSizeCategory\(size)")
      let done = first.readyButton("multipage.done")
      let was = done.frame
      done.tap()
      _ = first.readyButton("unread.retry")
      var place = was
      for name in ["unread.retry", "unread.cant", "unread.close"] {
        let frame = first.buttons[name].frame
        let shared = was.intersection(frame)
        print("card \(size): Done \(was), \(name) \(frame), shared \(shared)")
        if !shared.isNull && shared.height >= 8 { place = shared }
      }
      first.terminate()

      for taps in [2, 5] {
        let app = try unreadable(textSize: "UICTContentSizeCategory\(size)")
        let button = app.readyButton("multipage.done")
        if taps == 2 {
          point(place, in: app).doubleTap()
        } else {
          button.tap(withNumberOfTaps: taps, numberOfTouches: 1)
        }
        let which = "\(size), \(taps) taps"
        let retry = app.buttons["unread.retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10), "\(which): no card")
        rest()
        XCTAssertTrue(retry.isHittable, "\(which): the card does not stand")
        XCTAssertTrue(app.anyElement("unread.heading").exists, "\(which): the letter has ended")
        XCTAssertFalse(app.buttons["debug.scanner.all"].exists, "\(which): the scanner is open")
        XCTAssertFalse(app.buttons["picker.nav"].exists, "\(which): the picker is open")
        app.terminate()
      }
    }
  }

  /// At the page prompt, with photos in which no text is found.
  @MainActor private func unreadable(textSize: String) throws -> XCUIApplication {
    let app = XCUIApplication.brevhjelp(
      letter: Self.letter, scansAtOnce: true, textSize: textSize, isReadable: false)
    app.readyButton("debug.scanner.all").tap()
    return app
  }

  @MainActor private func point(_ frame: CGRect, in app: XCUIApplication) -> XCUICoordinate {
    app.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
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
