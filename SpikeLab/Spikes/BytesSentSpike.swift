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
  var serverURL = ""
  var outcomes: [BytesSentOutcome] = []
  var running = false
  private var activeTask: URLSessionUploadTask?

  /// Dummy bodies of "x" only, never letter text: 1 KB for the quick cases, 2 MB for the
  /// mid-upload case (d), so there is time to switch airplane mode on while bytes are leaving.
  static let smallBody = 1024
  static let largeBody = 2 * 1024 * 1024

  /// True when the typed Mac address looks usable; the Mac cases refuse to run otherwise
  /// (an empty or placeholder address would only produce a DNS error that proves nothing).
  var hasMacAddress: Bool {
    let trimmed = serverURL.trimmingCharacters(in: .whitespaces)
    guard let url = URL(string: trimmed), let host = url.host, !host.isEmpty else { return false }
    return url.scheme == "http" && !host.contains("<")
  }

  func runMac(label: String, bodySize: Int = BytesSentModel.smallBody) {
    guard hasMacAddress else {
      outcomes.append(
        BytesSentOutcome(
          label: "\(label): type the Mac address first (http://192.168.x.y:8765)", bytesSent: -1,
          expectedToSend: -1, errorDomain: "-", errorCode: 0))
      return
    }
    run(
      label: label, urlString: serverURL.trimmingCharacters(in: .whitespaces), bodySize: bodySize)
  }

  func run(label: String, urlString: String, bodySize: Int = BytesSentModel.smallBody) {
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
    config.timeoutIntervalForRequest = 30
    config.timeoutIntervalForResource = 120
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
    let body = Data(repeating: UInt8(ascii: "x"), count: bodySize)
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
        TextField("type http://<your Mac's LAN address>:8765", text: $model.serverURL)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
      }
      Section("Cases (dummy body of \"x\" only, never letter text)") {
        Button("(a) Airplane mode before connecting: turn it on first, then run (1 KB)") {
          model.runMac(label: "a: airplane mode before connecting")
        }
        Button("(b) Refusing host (127.0.0.1:1)") {
          model.run(label: "b: refusing host", urlString: "http://127.0.0.1:1")
        }
        Button("(c) spike_server.py --mode close-after-headers (1 KB)") {
          model.runMac(label: "c: close-after-headers")
        }
        Button("(d) 2 MB upload, airplane mode ON mid-upload (server: --mode slow-read)") {
          model.runMac(
            label: "d: 2 MB, airplane mode mid-upload", bodySize: BytesSentModel.largeBody)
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
