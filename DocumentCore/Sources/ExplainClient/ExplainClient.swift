import DiagnosticLog
import Foundation
import Schema
import os

public enum ExplainClientModule {
  public static let name = "ExplainClient"
}

/// Under the Gate 7 V-G fallback there is no offline class: every failure is `.service`.
public enum ExplainFailure: Error, Sendable, Equatable {
  case service
  case cancelled
}

public enum ExplainResponse<P: ValidatedPayload>: Sendable {
  case valid(P)
  case schemaInvalid
}

/// The endpoint is neither HTTPS nor plain HTTP to this device.
public enum EndpointFailure: Error, Sendable, Equatable {
  case insecure
}

/// One per send. Refuses every redirect so a 307/308 can never re-send the POST body to another
/// host, and reports "body sent" once. Both live here because a per-task delegate replaces the
/// session's, so a separate progress delegate would silently drop the redirect rule.
final class ExplainTaskDelegate: NSObject, URLSessionTaskDelegate, Sendable {
  private let pending: OSAllocatedUnfairLock<(@Sendable () -> Void)?>

  init(onBodySent: (@Sendable () -> Void)?) {
    pending = OSAllocatedUnfairLock(initialState: onBodySent)
  }

  /// Runs the callback if nothing has run or discarded it yet.
  func reportBodySent() {
    take()?()
  }

  /// After this the callback can no longer run.
  func discardBodySent() {
    _ = take()
  }

  private func take() -> (@Sendable () -> Void)? {
    pending.withLock { callback in
      defer { callback = nil }
      return callback
    }
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
    totalBytesSent: Int64, totalBytesExpectedToSend: Int64
  ) {
    if totalBytesSent == totalBytesExpectedToSend { reportBodySent() }
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

/// The only code that sends letter-derived text off the device.
public final class ExplainClient: Sendable {
  /// Pinned so the header carries no app build, OS or device detail.
  private static let userAgent = "Brevhjelp/1"
  private static let loopbackHosts: Set<String> = ["127.0.0.1", "localhost", "::1"]

  private let endpoint: URL
  private let session: URLSession
  private let log = Log(category: "explain")

  /// `endpoint` must be HTTPS; plain HTTP is accepted only for a loopback host.
  public convenience init(endpoint: URL) throws(EndpointFailure) {
    try self.init(endpoint: endpoint, protocolClasses: nil)
  }

  init(endpoint: URL, protocolClasses: [AnyClass]?) throws(EndpointFailure) {
    guard Self.isAllowed(endpoint) else { throw .insecure }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.urlCredentialStorage = nil
    configuration.waitsForConnectivity = false
    configuration.timeoutIntervalForRequest = 58
    configuration.timeoutIntervalForResource = 60
    if let protocolClasses {
      configuration.protocolClasses = protocolClasses
    }
    self.endpoint = endpoint
    self.session = URLSession(configuration: configuration)
  }

  private static func isAllowed(_ endpoint: URL) -> Bool {
    switch endpoint.scheme?.lowercased() {
    case "https": true
    case "http": loopbackHosts.contains(endpoint.host?.lowercased() ?? "")
    default: false
    }
  }

  deinit {
    session.invalidateAndCancel()
  }

  var sessionConfiguration: URLSessionConfiguration { session.configuration }

  /// `onBodySent` runs at most once, off the caller's actor: when the whole body has been
  /// handed over, or at the latest when the response arrives, before this returns. It does not
  /// run if the transport fails or the task is cancelled before either.
  public func send<P: ValidatedPayload>(
    _ request: ExplainRequest, expecting: P.Type, onBodySent: (@Sendable () -> Void)? = nil
  ) async throws(ExplainFailure) -> ExplainResponse<P> {
    if Task.isCancelled { throw .cancelled }

    var urlRequest = URLRequest(url: endpoint)
    urlRequest.httpMethod = "POST"
    urlRequest.httpBody = request.body
    urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
    urlRequest.setValue("*", forHTTPHeaderField: "Accept-Language")
    urlRequest.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

    let delegate = ExplainTaskDelegate(onBodySent: onBodySent)
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: urlRequest, delegate: delegate)
    } catch {
      delegate.discardBodySent()
      if Task.isCancelled || (error as? URLError)?.code == .cancelled {
        log.event("explain cancelled")
        throw .cancelled
      }
      log.failure("explain transport failure")
      throw .service
    }
    delegate.reportBodySent()

    guard let http = response as? HTTPURLResponse else {
      log.failure("explain non-http response")
      throw .service
    }
    guard (200...299).contains(http.statusCode) else {
      log.failure("explain http status", http.statusCode)
      throw .service
    }

    do {
      let payload = try SchemaDecoding.decode(P.self, from: data)
      return .valid(payload)
    } catch {
      log.failure("explain schema invalid")
      return .schemaInvalid
    }
  }
}
