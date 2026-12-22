// DocumentText arrives transitively through Redaction (tests only, ruling R4).
import DocumentText
import Foundation
import Redaction
import Schema
import Testing
import os

@testable import ExplainClient

struct TestPayload: ValidatedPayload, Equatable {
  static let knownSchemaVersions: Set<String> = ["1.0"]
  let schemaVersion: String
  let value: String

  enum CodingKeys: String, CodingKey {
    case schemaVersion = "schema_version"
    case value
  }

  func isSemanticallyValid() -> Bool { !value.isEmpty }
}

struct Captured: Sendable {
  var method: String?
  var headers: [String: String]
  var body: Data
}

final class StubState: @unchecked Sendable {
  private let lock = NSLock()
  private var _handler: (@Sendable (URLRequest) -> Result<(Int, Data), Error>)?
  private var _captured: [Captured] = []
  private var _hangs = false
  private var _redirect: Int?

  var handler: (@Sendable (URLRequest) -> Result<(Int, Data), Error>)? {
    get { lock.withLock { _handler } }
    set { lock.withLock { _handler = newValue } }
  }
  var captured: [Captured] { lock.withLock { _captured } }
  var hangs: Bool {
    get { lock.withLock { _hangs } }
    set { lock.withLock { _hangs = newValue } }
  }
  var redirectStatus: Int? {
    get { lock.withLock { _redirect } }
    set { lock.withLock { _redirect = newValue } }
  }
  func record(_ c: Captured) { lock.withLock { _captured.append(c) } }
  func reset() {
    lock.withLock {
      _handler = nil
      _captured = []
      _hangs = false
      _redirect = nil
    }
  }
}

final class StubProtocol: URLProtocol, @unchecked Sendable {
  static let state = StubState()

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    var body = request.httpBody ?? Data()
    if let stream = request.httpBodyStream {
      stream.open()
      var buffer = [UInt8](repeating: 0, count: 4096)
      while stream.hasBytesAvailable {
        let n = stream.read(&buffer, maxLength: buffer.count)
        if n <= 0 { break }
        body.append(buffer, count: n)
      }
      stream.close()
    }
    Self.state.record(
      Captured(
        method: request.httpMethod, headers: request.allHTTPHeaderFields ?? [:], body: body))
    if Self.state.hangs { return }
    if let status = Self.state.redirectStatus {
      let response = HTTPURLResponse(
        url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
        headerFields: ["Location": "https://other.example.test/collect"])!
      var next = URLRequest(url: URL(string: "https://other.example.test/collect")!)
      next.httpMethod = "POST"
      client?.urlProtocol(self, wasRedirectedTo: next, redirectResponse: response)
      // A refused redirect delivers the 3xx response itself as the final response.
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: validJSON)
      client?.urlProtocolDidFinishLoading(self)
      return
    }
    guard let handler = Self.state.handler else {
      client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
      return
    }
    switch handler(request) {
    case .success(let (status, data)):
      let response = HTTPURLResponse(
        url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: data)
      client?.urlProtocolDidFinishLoading(self)
    case .failure(let error):
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}
}

private func makeClient() throws -> ExplainClient {
  try ExplainClient(
    endpoint: URL(string: "https://proxy.example.test/v1/explain")!,
    protocolClasses: [StubProtocol.self])
}

/// Counts `onBodySent` calls, which arrive on the session's delegate queue.
final class CallCount: Sendable {
  private let count = OSAllocatedUnfairLock(initialState: 0)
  var value: Int { count.withLock { $0 } }
  func increment() { count.withLock { $0 += 1 } }
}

private func waitUntil(_ what: Comment, _ condition: () -> Bool) async throws {
  let deadline = ContinuousClock.now + .seconds(30)
  while !condition() {
    try #require(ContinuousClock.now < deadline, what)
    try await Task.sleep(for: .milliseconds(10))
  }
}

private func redacted(_ text: String) throws -> RedactedText {
  let page = RecognizedPage(
    number: 1,
    lines: [TextLine(string: text, boundingBox: .zero, confidence: 1)])
  let document = try RecognizedDocument(pages: [page])
  return RedactionEngine(rules: []).redact(document).text
}

private func makeRequest(_ text: String = "Hei, dette er en test.", pages: Int = 2) throws
  -> ExplainRequest
{
  ExplainRequest.make(
    text: try redacted(text), meta: DocumentMeta(pageCount: pages), schemaVersion: "1.0")
}

private let validJSON = Data(#"{"schema_version":"1.0","value":"ok"}"#.utf8)

@Suite(.serialized)
struct ExplainClientTests {
  init() { StubProtocol.state.reset() }

  @Test func bodyHasExactlyThreeKeys() async throws {
    StubProtocol.state.handler = { _ in .success((200, validJSON)) }
    let request = try makeRequest("Hei verden", pages: 3)
    _ = try await makeClient().send(request, expecting: TestPayload.self)
    let body = try #require(StubProtocol.state.captured.first?.body)
    let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    #expect(Set(object.keys) == ["schema_version", "text", "page_count"])
    #expect(object["schema_version"] as? String == "1.0")
    #expect(object["page_count"] as? Int == 3)
    #expect((object["text"] as? String)?.contains("Hei verden") == true)
  }

  @Test func textIsNFCBytes() throws {
    let decomposed = "Ole\u{0301} og a\u{030A}"
    let request = try makeRequest(decomposed)
    let object = try #require(
      try JSONSerialization.jsonObject(with: request.body) as? [String: Any])
    let text = try #require(object["text"] as? String)
    #expect(Array(text.utf8) == Array(text.precomposedStringWithCanonicalMapping.utf8))
    #expect(!text.unicodeScalars.contains { $0.value == 0x0301 || $0.value == 0x030A })
  }

  @Test func headersExact() async throws {
    StubProtocol.state.handler = { _ in .success((200, validJSON)) }
    _ = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    let captured = try #require(StubProtocol.state.captured.first)
    #expect(captured.method == "POST")
    let headers = Dictionary(
      captured.headers.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
    let required: [String: String] = [
      "content-type": "application/json; charset=utf-8",
      "accept": "application/json",
      "accept-language": "*",
      "user-agent": "Brevhjelp/1",
    ]
    for (name, value) in required { #expect(headers[name] == value) }
    let allowed = Set(required.keys).union([
      "accept-encoding", "content-length", "host", "connection",
    ])
    #expect(Set(headers.keys).isSubset(of: allowed))
  }

  @Test func clientSourceNeverReadsLocale() throws {
    let directory = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/ExplainClient")
    let files = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "swift" }
    #expect(!files.isEmpty)
    for file in files {
      let source = try String(contentsOf: file, encoding: .utf8)
      #expect(!source.contains("Locale"))
      #expect(!source.contains("preferredLanguages"))
    }
  }

  @Test func redirectIsService() async throws { try await redirect(status: 307) }
  @Test func redirect308IsService() async throws { try await redirect(status: 308) }

  private func redirect(status: Int) async throws {
    StubProtocol.state.redirectStatus = status
    await #expect(throws: ExplainFailure.service) {
      _ = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    }
    #expect(StubProtocol.state.captured.count == 1)
  }

  @Test func sessionConfiguration() throws {
    let configuration = try makeClient().sessionConfiguration
    #expect(configuration.urlCache == nil)
    #expect(configuration.httpCookieStorage == nil)
    #expect(configuration.httpShouldSetCookies == false)
    #expect(configuration.urlCredentialStorage == nil)
    #expect(configuration.waitsForConnectivity == false)
    #expect(configuration.identifier == nil)  // not a background session
  }

  @Test func timeouts() throws {
    let configuration = try makeClient().sessionConfiguration
    #expect(configuration.timeoutIntervalForRequest == 58)
    #expect(configuration.timeoutIntervalForResource == 60)
  }

  @Test(arguments: [
    "https://example.test/", "HTTPS://example.test/", "http://127.0.0.1:8787/",
    "http://localhost:8787/", "http://[::1]:8787/",
  ])
  func httpsRequiredExceptLoopbackAccepts(endpoint: String) throws {
    let url = try #require(URL(string: endpoint))
    #expect(throws: Never.self) { _ = try ExplainClient(endpoint: url) }
  }

  @Test(arguments: [
    "http://example.test/", "http://127.0.0.1.example.test/", "http://localhost.example.test/",
    "http://127.0.0.1@example.test/", "http://127.0.0.2:8787/", "ftp://127.0.0.1/",
    "file:///tmp/explain", "example.test/v1/explain",
  ])
  func httpsRequiredExceptLoopbackRefuses(endpoint: String) throws {
    let url = try #require(URL(string: endpoint))
    #expect(throws: EndpointFailure.insecure) { _ = try ExplainClient(endpoint: url) }
  }

  @Test(arguments: [200, 500])
  func bodySentFiresOnce(status: Int) async throws {
    StubProtocol.state.handler = { _ in .success((status, validJSON)) }
    let sent = CallCount()
    // The stub reports no upload progress, so this is the "response has arrived" route.
    _ = try? await makeClient().send(
      try makeRequest(), expecting: TestPayload.self, onBodySent: { sent.increment() })
    #expect(sent.value == 1)
  }

  @Test func bodySentDoesNotFireOnTransportFailure() async throws {
    StubProtocol.state.handler = { _ in .failure(URLError(.notConnectedToInternet)) }
    let sent = CallCount()
    await #expect(throws: ExplainFailure.service) {
      _ = try await makeClient().send(
        try makeRequest(), expecting: TestPayload.self, onBodySent: { sent.increment() })
    }
    #expect(sent.value == 0)
  }

  @Test func bodySentDoesNotFireWhenCancelledFirst() async throws {
    StubProtocol.state.hangs = true
    let request = try makeRequest()
    let client = try makeClient()
    let sent = CallCount()
    let task = Task {
      _ = try await client.send(
        request, expecting: TestPayload.self, onBodySent: { sent.increment() })
    }
    try await waitUntil("stub never received the request") {
      !StubProtocol.state.captured.isEmpty
    }
    task.cancel()
    await #expect(throws: ExplainFailure.cancelled) { try await task.value }
    #expect(sent.value == 0)
  }

  @Test func redirectStillRefusedWithBodySent() async throws {
    StubProtocol.state.redirectStatus = 307
    let sent = CallCount()
    await #expect(throws: ExplainFailure.service) {
      _ = try await makeClient().send(
        try makeRequest(), expecting: TestPayload.self, onBodySent: { sent.increment() })
    }
    #expect(StubProtocol.state.captured.count == 1)
    #expect(sent.value == 1)
  }

  /// The delegate route, over a real socket: the server withholds its response, so only
  /// the upload progress callback can have fired `onBodySent`.
  @Test func bodySentFiresBeforeAnyResponse() async throws {
    let server = try await HeldServer(status: 200, body: validJSON)
    defer { server.stop() }
    let client = try ExplainClient(endpoint: server.endpoint)
    let request = try makeRequest()
    let sent = CallCount()
    let task = Task {
      _ = try await client.send(
        request, expecting: TestPayload.self, onBodySent: { sent.increment() })
    }
    defer { task.cancel() }
    try await waitUntil("onBodySent did not fire while the response was held") {
      sent.value > 0
    }
    try await waitUntil("server never received the body") { server.receivedBody != nil }
    #expect(server.receivedBody == request.body)
    server.release()
    try await task.value
    #expect(sent.value == 1)
  }

  @Test func bodySentWaitsForTheWholeBodyAndFiresOnce() {
    let sent = CallCount()
    let delegate = ExplainTaskDelegate { sent.increment() }
    let session = URLSession(configuration: .ephemeral)
    defer { session.invalidateAndCancel() }
    // Never resumed: the delegate method only needs a task to be handed.
    let task = session.dataTask(with: URL(string: "http://127.0.0.1:1/")!)
    func report(_ total: Int64) {
      delegate.urlSession(
        session, task: task, didSendBodyData: 1, totalBytesSent: total,
        totalBytesExpectedToSend: 10)
    }
    report(9)
    #expect(sent.value == 0)
    DispatchQueue.concurrentPerform(iterations: 200) { _ in delegate.reportBodySent() }
    report(10)
    #expect(sent.value == 1)
  }

  @Test func retrySendsIdenticalBytes() async throws {
    StubProtocol.state.handler = { _ in .success((200, validJSON)) }
    let request = try makeRequest()
    let client = try makeClient()
    _ = try await client.send(request, expecting: TestPayload.self)
    _ = try await client.send(request, expecting: TestPayload.self)
    let captured = StubProtocol.state.captured
    #expect(captured.count == 2)
    #expect(captured[0].body == captured[1].body)
    #expect(captured[0].body == request.body)
  }

  @Test func http500IsService() async throws {
    StubProtocol.state.handler = { _ in .success((500, validJSON)) }
    await #expect(throws: ExplainFailure.service) {
      _ = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    }
  }

  @Test func offlineIsService() async throws {
    StubProtocol.state.handler = { _ in .failure(URLError(.notConnectedToInternet)) }
    await #expect(throws: ExplainFailure.service) {
      _ = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    }
  }

  @Test func cancelIsCancelled() async throws {
    StubProtocol.state.hangs = true
    let request = try makeRequest()
    let client = try makeClient()
    let task = Task { () async -> ExplainFailure? in
      do {
        _ = try await client.send(request, expecting: TestPayload.self)
        return nil
      } catch let failure as ExplainFailure {
        return failure
      } catch {
        return nil
      }
    }
    let deadline = ContinuousClock.now + .seconds(30)
    while StubProtocol.state.captured.isEmpty {
      try #require(ContinuousClock.now < deadline, "stub never received the request")
      try await Task.sleep(for: .milliseconds(10))
    }
    task.cancel()
    let failure = await task.value
    #expect(failure == .cancelled)
  }

  @Test func invalidJSONIsSchemaInvalid() async throws {
    StubProtocol.state.handler = { _ in .success((200, Data("not json".utf8))) }
    let response = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    guard case .schemaInvalid = response else {
      Issue.record("expected schemaInvalid")
      return
    }
  }

  @Test func oversizeIsSchemaInvalid() async throws {
    StubProtocol.state.handler = { _ in .success((200, Data(count: 65_537))) }
    let response = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    guard case .schemaInvalid = response else {
      Issue.record("expected schemaInvalid")
      return
    }
  }

  @Test func validPayloadIsValid() async throws {
    StubProtocol.state.handler = { _ in .success((200, validJSON)) }
    let response = try await makeClient().send(try makeRequest(), expecting: TestPayload.self)
    guard case .valid(let payload) = response else {
      Issue.record("expected valid")
      return
    }
    #expect(payload == TestPayload(schemaVersion: "1.0", value: "ok"))
  }

  @Test func requestDescriptionHasNoText() throws {
    let request = try makeRequest("Hemmelig tekst her")
    #expect(request.description == "ExplainRequest(bytes: \(request.body.count))")
    #expect(!"\(request)".contains("Hemmelig"))
    #expect(!request.debugDescription.contains("Hemmelig"))
  }
}
