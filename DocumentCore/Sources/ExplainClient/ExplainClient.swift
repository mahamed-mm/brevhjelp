import DiagnosticLog
import Foundation
import Schema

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

/// Refuses every redirect so a 307/308 can never re-send the POST body to another host.
final class RedirectRefuser: NSObject, URLSessionTaskDelegate, Sendable {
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
  private let endpoint: URL
  private let userAgent: String
  private let session: URLSession
  private let log = Log(category: "explain")

  public convenience init(endpoint: URL, userAgent: String) {
    self.init(endpoint: endpoint, userAgent: userAgent, protocolClasses: nil)
  }

  init(endpoint: URL, userAgent: String, protocolClasses: [AnyClass]?) {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.urlCache = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.urlCredentialStorage = nil
    configuration.waitsForConnectivity = false
    configuration.timeoutIntervalForRequest = 15
    configuration.timeoutIntervalForResource = 60
    if let protocolClasses {
      configuration.protocolClasses = protocolClasses
    }
    self.endpoint = endpoint
    self.userAgent = userAgent
    self.session = URLSession(
      configuration: configuration, delegate: RedirectRefuser(), delegateQueue: nil)
  }

  deinit {
    session.invalidateAndCancel()
  }

  var sessionConfiguration: URLSessionConfiguration { session.configuration }

  public func send<P: ValidatedPayload>(
    _ request: ExplainRequest, expecting: P.Type
  ) async throws(ExplainFailure) -> ExplainResponse<P> {
    if Task.isCancelled { throw .cancelled }

    var urlRequest = URLRequest(url: endpoint)
    urlRequest.httpMethod = "POST"
    urlRequest.httpBody = request.body
    urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
    urlRequest.setValue("*", forHTTPHeaderField: "Accept-Language")
    urlRequest.setValue(userAgent, forHTTPHeaderField: "User-Agent")

    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: urlRequest)
    } catch {
      if Task.isCancelled || (error as? URLError)?.code == .cancelled {
        log.event("explain cancelled")
        throw .cancelled
      }
      log.failure("explain transport failure")
      throw .service
    }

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
