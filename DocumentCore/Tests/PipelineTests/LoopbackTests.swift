import DocumentText
import ExplainClient
import Foundation
import LetterSchema
import Redaction
import Testing
import os

/// `ExplainClient` against a real socket, for what a `URLProtocol` stub cannot show.
@Suite(.serialized)
struct LoopbackTests {
  @Test func bodySentFiresBeforeAnyResponse() async throws {
    let server = try await LocalStub(mode: .hold(status: 200, body: L01.response()))
    defer { server.stop() }
    let client = try ExplainClient(endpoint: server.endpoint)
    let request = try Self.request()
    let sent = OSAllocatedUnfairLock(initialState: 0)
    let task = Task {
      _ = try await client.send(
        request, expecting: LetterExplanation.self,
        onBodySent: { sent.withLock { $0 += 1 } })
    }
    defer { task.cancel() }
    // The response is withheld, so only upload progress can have fired `onBodySent`.
    let deadline = ContinuousClock.now + .seconds(30)
    while sent.withLock({ $0 }) == 0 || server.bodies.isEmpty {
      try #require(ContinuousClock.now < deadline, "no body-sent signal while held")
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(server.bodies == [request.body])
    server.release()
    try await task.value
    #expect(sent.withLock { $0 } == 1)
  }

  /// A challenge must not make URLSession send the letter a second time.
  @Test(arguments: [
    (401, "WWW-Authenticate"), (407, "Proxy-Authenticate"),
  ])
  func challengeSendsOnceAndIsService(status: Int, header: String) async throws {
    let server = try await LocalStub(
      mode: .respond(status: status, body: Data(), headers: [header: "Basic realm=\"stub\""]))
    defer { server.stop() }
    let client = try ExplainClient(endpoint: server.endpoint)
    let request = try Self.request()
    await #expect(throws: ExplainFailure.service) {
      _ = try await client.send(request, expecting: LetterExplanation.self)
    }
    #expect(server.bodies.count == 1)
  }

  private static func request() throws -> ExplainRequest {
    let line = TextLine(string: "Hei, dette er en test.", boundingBox: .zero, confidence: 1)
    let document = try RecognizedDocument(pages: [RecognizedPage(number: 1, lines: [line])])
    return ExplainRequest.make(
      text: RedactionEngine(rules: []).redact(document).text,
      meta: DocumentMeta(pageCount: 1), schemaVersion: "1.0")
  }
}
