import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import LetterSchema
import Network
import Testing
import os

@testable import Brevhjelp

@Suite(.timeLimit(.minutes(1)))
struct LiveExplainerTests {
  private func letter() throws -> PreparedLetter {
    let lines = RunningExample.letterWithoutID.split(separator: "\n").map {
      TextLine(string: String($0), boundingBox: .zero, confidence: 1)
    }
    return LetterPipeline.prepare(
      try RecognizedDocument(pages: [RecognizedPage(number: 1, lines: lines)]))
  }

  /// No endpoint (Release), and one that the client refuses because it is not encrypted.
  @Test(arguments: [nil, URL(string: "http://example.com/v1/explain")])
  func nilEndpointIsAServiceFailure(endpoint: URL?) async throws {
    let bodySent = OSAllocatedUnfairLock(initialState: false)
    let letter = try letter()
    await #expect(throws: ExplainFailure.service) {
      try await LiveExplainer(endpoint: endpoint).explain(letter) {
        bodySent.withLock { $0 = true }
      }
    }
    #expect(!bodySent.withLock { $0 })
  }

  @Test func theAnswerIsCheckedAgainstTheLetterThatWasSent() async throws {
    let answer = RunningExample.with {
      $0.deadlineSourceQuote = "Klagefristen er 3 uker fra datoen på dette brevet."
    }
    let server = try await LoopbackServer(answer: JSONEncoder().encode(answer))
    let letter = try letter()
    let bodySent = await Signal()
    let result = try await LiveExplainer(endpoint: server.url).explain(letter) {
      Task { @MainActor in bodySent.fire() }
    }
    #expect(server.received == [letter.request.body])
    // It may come just after the answer.
    try await bodySent.wait()
    // The letter does not have that sentence, so there is no deadline.
    #expect(result.explanation?.deadline == nil)
    #expect(result.explanation?.sender == "NAV")
    #expect(result.variant == .lowConfidenceB)
  }

  @Test func anAnswerOutsideTheSchemaIsNotSure() async throws {
    let server = try await LoopbackServer(answer: Data("{}".utf8))
    let result = try await LiveExplainer(endpoint: server.url).explain(try letter()) {}
    #expect(server.received.count == 1)
    #expect(result == LetterResult(alreadyGuarded: nil))
    #expect(result.variant == .lowConfidenceA)
  }
}

/// Gives every request the same answer, on this machine only, and keeps the bodies it got.
private final class LoopbackServer: Sendable {
  let url: URL
  private let listener: NWListener
  private let bodies: OSAllocatedUnfairLock<[Data]>

  var received: [Data] { bodies.withLock { $0 } }

  init(answer: Data) async throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
    let listener = try NWListener(using: parameters)
    let bodies = OSAllocatedUnfairLock<[Data]>(initialState: [])
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      Self.receive(on: connection, after: Data()) { body in
        bodies.withLock { $0.append(body) }
        let head =
          "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
          + "Content-Length: \(answer.count)\r\nConnection: close\r\n\r\n"
        connection.send(
          content: Data(head.utf8) + answer, contentContext: .finalMessage,
          completion: .contentProcessed { _ in })
      }
    }
    let port = await withCheckedContinuation { continuation in
      listener.stateUpdateHandler = { state in
        switch state {
        case .ready: continuation.resume(returning: listener.port)
        case .failed: continuation.resume(returning: nil)
        default: return
        }
        listener.stateUpdateHandler = nil
      }
      listener.start(queue: .global())
    }
    self.listener = listener
    self.bodies = bodies
    let number = try #require(port).rawValue
    url = try #require(URL(string: "http://127.0.0.1:\(number)/v1/explain"))
  }

  deinit { listener.cancel() }

  /// Reads until the body is as long as its header says.
  private static func receive(
    on connection: NWConnection, after start: Data, body done: @escaping @Sendable (Data) -> Void
  ) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, error in
      guard let data, error == nil else { return connection.cancel() }
      let all = start + data
      if let end = all.firstRange(of: Data("\r\n\r\n".utf8)) {
        let head = String(decoding: all[..<end.lowerBound], as: UTF8.self)
        let length = head.firstMatch(of: /(?i)content-length: ([0-9]+)/).flatMap { Int($0.1) }
        let body = Data(all[end.upperBound...])
        if body.count >= length ?? 0 { return done(body) }
      }
      receive(on: connection, after: all, body: done)
    }
  }
}
