import Network
import XCTest

/// Flow 3 of docs/user-flows.md: a result that the app is not sure of. The letters have no ID
/// number, because XCTest may keep a picture when a test fails.
///
/// Variant A needs the mock proxy of tools/app-tests.sh on 8787.
final class Flow3LowConfidenceUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  /// L20, an advertisement: nobody is named, and the letter has no number.
  @MainActor func testUnsureResultHasNoSummaryAndAsksWhoSentIt() throws {
    let app = result(of: try LetterFixtures.load("L20").text, endpoint: nil)

    XCTAssertTrue(app.anyElement("low.heading.a").waitForExistence(timeout: 10))
    XCTAssertFalse(app.anyElement("result.summary_label").exists)
    XCTAssertFalse(app.anyElement("deadline.label").exists)
    XCTAssertTrue(app.anyElement("low.no_contact").exists)
    XCTAssertTrue(app.buttons["low.pick_sender"].exists)
    XCTAssertFalse(app.buttons["contact.call"].exists)
    XCTAssertFalse(app.anyElement("link.row").exists)
    XCTAssertTrue(app.buttons["low.scan_again"].exists)
    XCTAssertTrue(app.buttons["result.done"].exists)
  }

  /// L01, a decision whose deadline has no start.
  ///
  /// The letter goes without its ID number line, so that no number is made up for it. The mock
  /// proxy knows the letter only with the line, so a server of this test gives L01's answer.
  @MainActor func testPartialResultWarnsAboutTheDeadlineAndGivesNoDate() throws {
    let letter = try LetterFixtures.load("L01")
    let text = letter.text.split(separator: "\n", omittingEmptySubsequences: false)
      .filter { !$0.contains("[ID number removed]") }
      .joined(separator: "\n")
    let server = try AnsweringServer(body: letter.json)
    let app = result(of: text, endpoint: server.address)

    XCTAssertTrue(app.anyElement("low.heading.b").waitForExistence(timeout: 10))
    XCTAssertTrue(app.anyElement("result.summary_label").exists)
    XCTAssertTrue(app.buttons["contact.call"].exists)
    // The banner is one element, and all it says is read from it.
    let banner = app.anyElement("deadline.label")
    XCTAssertTrue(banner.exists)
    XCTAssertFalse(banner.label.isEmpty)
    XCTAssertNil(banner.label.rangeOfCharacter(from: .decimalDigits), banner.label)
  }

  /// At the result, with the AI sheet closed.
  @MainActor private func result(of letter: String, endpoint: String?) -> XCUIApplication {
    let app = XCUIApplication.brevhjelp(letter: letter, endpoint: endpoint, scansAtOnce: true)
    app.readyButton("debug.scanner.all").tap()
    app.readyButton("multipage.done").tap()
    app.readyButton("review.yes").tap()
    app.readyButton("redact.cta").tap()
    app.readyButton("aisheet.cta").tap()
    return app
  }
}

/// Answers every letter with the same body.
private final class AnsweringServer: Sendable {
  let address: String
  private let listener: NWListener

  init(body: Data) throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
    let listener = try NWListener(using: parameters)
    let head = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\n"
    let response =
      Data("\(head)Content-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8) + body
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      Self.answer(connection, after: Data(), with: response)
    }
    let isReady = DispatchSemaphore(value: 0)
    listener.stateUpdateHandler = { if $0 == .ready { isReady.signal() } }
    listener.start(queue: .global())
    guard isReady.wait(timeout: .now() + 5) == .success, let port = listener.port else {
      throw URLError(.cannotConnectToHost)
    }
    self.listener = listener
    address = "http://127.0.0.1:\(port.rawValue)/v1/explain"
  }

  deinit { listener.cancel() }

  /// Once all of the request is here: closing before that would fail the send.
  private static func answer(_ connection: NWConnection, after read: Data, with response: Data) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isEnd, error in
      let request = read + (data ?? Data())
      if isWhole(request) {
        connection.send(
          content: response,
          completion: .contentProcessed { _ in
            connection.cancel()
          })
      } else if isEnd || error != nil {
        connection.cancel()
      } else {
        answer(connection, after: request, with: response)
      }
    }
  }

  private static func isWhole(_ request: Data) -> Bool {
    guard let end = request.range(of: Data("\r\n\r\n".utf8)) else { return false }
    let head = String(decoding: request[..<end.lowerBound], as: UTF8.self).lowercased()
    let length = head.split(separator: "\r\n")
      .first { $0.hasPrefix("content-length:") }
      .flatMap { Int($0.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) }
    return request[end.upperBound...].count >= length ?? 0
  }
}
