import Foundation
import Network
import os

/// One-request HTTP/1.1 server on 127.0.0.1 that answers only when `release()` is called.
final class HeldServer: Sendable {
  private struct State {
    var body: Data?
    var connection: NWConnection?
  }

  private let listener: NWListener
  private let queue = DispatchQueue(label: "ExplainClientTests.HeldServer")
  private let state = OSAllocatedUnfairLock(initialState: State())
  private let response: Data
  let endpoint: URL

  /// The request body, once all of it has arrived.
  var receivedBody: Data? { state.withLock { $0.body } }

  init(status: Int, body: Data) async throws {
    var head = "HTTP/1.1 \(status) Stub\r\n"
    head += "Content-Length: \(body.count)\r\nConnection: close\r\n\r\n"
    response = Data(head.utf8) + body
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    let listener = try NWListener(using: parameters)
    self.listener = listener
    let (states, continuation) = AsyncStream.makeStream(of: NWListener.State.self)
    listener.stateUpdateHandler = { continuation.yield($0) }
    // The listener refuses to start without a connection handler.
    listener.newConnectionHandler = { [state, queue] connection in
      state.withLock { $0.connection = connection }
      connection.start(queue: queue)
      Self.receive(on: connection, buffer: Data(), into: state)
    }
    listener.start(queue: queue)
    var port: UInt16?
    for await next in states {
      if case .ready = next { port = listener.port?.rawValue }
      if case .failed(let error) = next { throw error }
      if port != nil { break }
    }
    endpoint = URL(string: "http://127.0.0.1:\(port ?? 0)/v1/explain")!
  }

  func release() {
    let connection = state.withLock { $0.connection }
    connection?.send(
      content: response, completion: .contentProcessed { _ in connection?.cancel() })
  }

  func stop() {
    listener.cancel()
    state.withLock { $0.connection }?.cancel()
  }

  private static func receive(
    on connection: NWConnection, buffer: Data, into state: OSAllocatedUnfairLock<State>
  ) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) {
      data, _, isComplete, error in
      var buffer = buffer
      if let data { buffer.append(data) }
      if let body = completeBody(in: buffer) {
        state.withLock { $0.body = body }
      } else if !isComplete, error == nil {
        receive(on: connection, buffer: buffer, into: state)
      }
    }
  }

  /// The body once the headers and `Content-Length` bytes have arrived, else nil.
  private static func completeBody(in buffer: Data) -> Data? {
    guard let split = buffer.range(of: Data("\r\n\r\n".utf8)) else { return nil }
    let head = String(decoding: buffer[..<split.lowerBound], as: UTF8.self)
    let length =
      head.split(separator: "\r\n")
      .first { $0.lowercased().hasPrefix("content-length:") }
      .flatMap { Int($0.split(separator: ":")[1].trimmingCharacters(in: .whitespaces)) } ?? 0
    let body = buffer[split.upperBound...]
    return body.count >= length ? Data(body.prefix(length)) : nil
  }
}
