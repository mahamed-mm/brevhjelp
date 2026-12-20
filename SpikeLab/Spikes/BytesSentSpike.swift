import SwiftUI

/// What one request reported at completion. Plain values so it can cross actors.
struct BytesSentOutcome: Sendable, Identifiable {
  let id = UUID()
  let label: String
  let bytesSent: Int64
  let expectedToSend: Int64
  let errorDomain: String
  let errorCode: Int
}

/// Delegate that reports the task counters when a task completes.
final class BytesSentDelegate: NSObject, URLSessionTaskDelegate, Sendable {
  private let label: String
  private let report: @Sendable (BytesSentOutcome) -> Void

  init(label: String, report: @escaping @Sendable (BytesSentOutcome) -> Void) {
    self.label = label
    self.report = report
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    let nsError = error as NSError?
    report(
      BytesSentOutcome(
        label: label,
        bytesSent: task.countOfBytesSent,
        expectedToSend: task.countOfBytesExpectedToSend,
        errorDomain: nsError?.domain ?? "none",
        errorCode: nsError?.code ?? 0))
  }
}

@MainActor
@Observable
final class BytesSentModel {
  var serverURL = "http://<mac-ip>:8765"
  var outcomes: [BytesSentOutcome] = []
  var running = false
  private var activeTask: URLSessionUploadTask?

  /// Fixed dummy body: 1 KB of "x". Never letter text.
  private let body = Data(repeating: UInt8(ascii: "x"), count: 1024)

  func run(label: String, urlString: String) {
    guard !running else {
      outcomes.append(
        BytesSentOutcome(
          label: "\(label): already running", bytesSent: -1, expectedToSend: -1, errorDomain: "-",
          errorCode: 0))
      return
    }
    guard let url = URL(string: urlString) else {
      outcomes.append(
        BytesSentOutcome(
          label: "\(label): bad URL", bytesSent: -1, expectedToSend: -1, errorDomain: "-",
          errorCode: 0))
      return
    }
    running = true
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.waitsForConnectivity = false
    config.timeoutIntervalForRequest = 10
    config.timeoutIntervalForResource = 20
    let delegate = BytesSentDelegate(label: label) { [weak self] outcome in
      Task { @MainActor in
        self?.outcomes.append(outcome)
        self?.running = false
        self?.activeTask = nil
      }
    }
    let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    let task = session.uploadTask(with: request, from: body)
    activeTask = task
    task.resume()
    session.finishTasksAndInvalidate()
  }

  func cancel() { activeTask?.cancel() }
}

/// S5: V-G. Does `countOfBytesSent` separate "nothing sent" from "something may have been sent"?
struct BytesSentSpike: View {
  @State private var model = BytesSentModel()

  var body: some View {
    Form {
      Section("Mac address (LAN)") {
        TextField("http://<mac-ip>:8765", text: $model.serverURL)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
      }
      Section("Cases (sends a fixed 1 KB dummy body, never letter text)") {
        Button("(a) Airplane mode: turn it on first, then run") {
          model.run(label: "a: airplane mode", urlString: model.serverURL)
        }
        Button("(b) Refusing host (127.0.0.1:1)") {
          model.run(label: "b: refusing host", urlString: "http://127.0.0.1:1")
        }
        Button("(c) spike_server.py --mode close-after-headers") {
          model.run(label: "c: close-after-headers", urlString: model.serverURL)
        }
        Button("Cancel running request", role: .cancel) { model.cancel() }
      }
      Section("Results") {
        if model.running { ProgressView() }
        ForEach(model.outcomes) { outcome in
          VStack(alignment: .leading) {
            Text(outcome.label).bold()
            Text("countOfBytesSent = \(outcome.bytesSent)")
            Text("countOfBytesExpectedToSend = \(outcome.expectedToSend)")
            Text("error = \(outcome.errorDomain) \(outcome.errorCode)")
          }
          .font(.system(.footnote, design: .monospaced))
        }
      }
    }
    .navigationTitle("S5 Bytes sent")
  }
}
