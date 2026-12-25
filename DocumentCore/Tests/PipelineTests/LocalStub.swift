import Foundation
import Network

/// A real HTTP/1.1 server on 127.0.0.1 standing in for the proxy. `ExplainClient`'s
/// public init has no stub hook and a globally registered `URLProtocol` does not reach its
/// ephemeral session, so the tests go through the real network stack to a local socket.
final class LocalStub: @unchecked Sendable {
  enum Mode {
    case respond(status: Int, body: Data, headers: [String: String] = [:])
    /// Reads the request and answers only when `release()` is called.
    case hold(status: Int, body: Data)
    /// Reads the request, never answers (for cancelling mid-flight).
    case hang
  }

  private let lock = NSLock()
  private let listener: NWListener
  private let queue = DispatchQueue(label: "PipelineTests.LocalStub")
  private var _mode: Mode
  private var _bodies: [Data] = []
  private var connections: [NWConnection] = []
  private var stopped = false
  private var held: [(NWConnection, Data)] = []

  private(set) var endpoint = URL(string: "http://127.0.0.1:1/")!

  init(mode: Mode) async throws {
    _mode = mode
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    listener = try NWListener(using: parameters)
    listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
    let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
      let once = Once()
      listener.stateUpdateHandler = { [listener] state in
        switch state {
        case .ready:
          once.run { continuation.resume(returning: listener.port?.rawValue ?? 0) }
        case .failed(let error), .waiting(let error):
          once.run { continuation.resume(throwing: error) }
        case .cancelled:
          once.run { continuation.resume(throwing: Failure.notListening) }
        default:
          break
        }
      }
      listener.start(queue: queue)
      // A listener that reports no final state must fail the test, not hang it.
      queue.asyncAfter(deadline: .now() + 10) {
        once.run { continuation.resume(throwing: Failure.notListening) }
      }
    }
    endpoint = URL(string: "http://127.0.0.1:\(port)/v1/explain")!
  }

  deinit { stop() }

  /// Sends the answers that `.hold` has been keeping back.
  func release() {
    let waiting = lock.withLock {
      defer { held = [] }
      return held
    }
    for (connection, response) in waiting { send(response, on: connection) }
  }

  /// Request bodies received so far, in order.
  var bodies: [Data] { lock.withLock { _bodies } }

  /// Closes the listener and every open connection. Idempotent.
  func stop() {
    let open: [NWConnection]? = lock.withLock {
      guard !stopped else { return nil }
      stopped = true
      defer { connections = [] }
      return connections
    }
    guard let open else { return }
    listener.cancel()
    for connection in open { connection.cancel() }
  }

  /// Cancels `connection` once: whoever removes it from the open list cancels it.
  private func close(_ connection: NWConnection) {
    let wasOpen = lock.withLock {
      guard let index = connections.firstIndex(where: { $0 === connection }) else { return false }
      connections.remove(at: index)
      return true
    }
    if wasOpen { connection.cancel() }
  }

  private func accept(_ connection: NWConnection) {
    lock.withLock { connections.append(connection) }
    connection.start(queue: queue)
    receive(on: connection, buffer: Data())
  }

  private func receive(on connection: NWConnection, buffer: Data) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) {
      [weak self] data, _, isComplete, error in
      guard let self else { return }
      var buffer = buffer
      if let data { buffer.append(data) }
      if let body = Self.completeBody(in: buffer) {
        self.answer(connection, body: body)
      } else if isComplete || error != nil {
        self.close(connection)
      } else {
        self.receive(on: connection, buffer: buffer)
      }
    }
  }

  private func answer(_ connection: NWConnection, body: Data) {
    let mode = lock.withLock {
      _bodies.append(body)
      // Under the same lock, so whoever sees the body in `bodies` can already release it.
      if case .hold(let status, let payload) = _mode {
        held.append((connection, Self.response(status, payload, [:])))
      }
      return _mode
    }
    switch mode {
    case .respond(let status, let payload, let headers):
      send(Self.response(status, payload, headers), on: connection)
    case .hold, .hang:
      break
    }
  }

  private func send(_ response: Data, on connection: NWConnection) {
    connection.send(
      content: response,
      completion: .contentProcessed { [weak self] _ in self?.close(connection) })
  }

  private static func response(_ status: Int, _ body: Data, _ headers: [String: String]) -> Data {
    var head = "HTTP/1.1 \(status) Stub\r\n"
    head += "Content-Type: application/json; charset=utf-8\r\n"
    for (name, value) in headers { head += "\(name): \(value)\r\n" }
    head += "Content-Length: \(body.count)\r\nConnection: close\r\n\r\n"
    return Data(head.utf8) + body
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

private enum Failure: Error {
  case notListening
}

private final class Once: @unchecked Sendable {
  private let lock = NSLock()
  private var done = false
  func run(_ body: () -> Void) {
    let first = lock.withLock {
      defer { done = true }
      return !done
    }
    if first { body() }
  }
}
