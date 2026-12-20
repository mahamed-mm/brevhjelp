import SwiftUI
import VisionKit

/// S1: V-A (no per-capture callback; all pages at once) and V-B (nothing written to the container).
@MainActor
@Observable
final class CaptureModel {
  var isPresented = false
  var events: [String] = []
  var callbacksBeforeFinish = 0
  var pageCount: Int?
  var before: ContainerSnapshot?
  var diffLines: [String]?

  var supported: Bool { VNDocumentCameraViewController.isSupported }

  func start() {
    events = []
    callbacksBeforeFinish = 0
    pageCount = nil
    diffLines = nil
    before = ContainerSnapshot.take()
    isPresented = true
  }

  func record(_ event: String) {
    events.append(event)
  }

  func finished(pages: Int) {
    // Any callback other than the final one counts against V-A.
    callbacksBeforeFinish = events.count
    record("didFinishWith: \(pages) page(s)")
    pageCount = pages
    isPresented = false
    snapshotAfter()
  }

  func cancelled() {
    record("didCancel")
    isPresented = false
    snapshotAfter()
  }

  func failed(_ description: String) {
    record("didFailWithError: \(description)")
    isPresented = false
    snapshotAfter()
  }

  private func snapshotAfter() {
    if let before { diffLines = before.diff(ContainerSnapshot.take()) }
  }
}

struct CaptureSpike: View {
  @State private var model = CaptureModel()

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("V-A: expect no callback before Save, only didFinishWith.")
        Text("V-B: expect an empty container diff after a 2-page scan.")
        if model.supported {
          Button("Scan (use 2 pages, then Save)") { model.start() }
            .buttonStyle(.borderedProminent)
        } else {
          Text(
            "NOT SUPPORTED: VNDocumentCameraViewController.isSupported is false on this device (simulator). Run on a real iPhone."
          )
          .foregroundStyle(.red)
        }
        Text("isSupported: \(model.supported ? "true" : "false")")
        Text("Callbacks before didFinishWith: \(model.callbacksBeforeFinish)")
        Text("Pages received: \(model.pageCount.map(String.init) ?? "none yet")")
        Text("Events:")
        ForEach(Array(model.events.enumerated()), id: \.offset) { _, event in
          Text("• \(event)")
        }
        if let lines = model.diffLines {
          Text("Container diff (\(lines.count)):")
          if lines.isEmpty {
            Text("(empty)")
          }
          ForEach(lines, id: \.self) { line in
            Text(line).font(.caption.monospaced())
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding()
    }
    .navigationTitle("S1 Capture")
    .fullScreenCover(isPresented: $model.isPresented) {
      DocumentScanner(model: model).ignoresSafeArea()
    }
  }
}

struct DocumentScanner: UIViewControllerRepresentable {
  let model: CaptureModel

  func makeCoordinator() -> Coordinator { Coordinator(model: model) }

  func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
    let controller = VNDocumentCameraViewController()
    controller.delegate = context.coordinator
    return controller
  }

  func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

  @MainActor
  final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
    let model: CaptureModel

    init(model: CaptureModel) { self.model = model }

    func documentCameraViewController(
      _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
    ) {
      model.finished(pages: scan.pageCount)
    }

    func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
      model.cancelled()
    }

    func documentCameraViewController(
      _ controller: VNDocumentCameraViewController, didFailWithError error: Error
    ) {
      model.failed(String(describing: type(of: error)))
    }
  }
}
