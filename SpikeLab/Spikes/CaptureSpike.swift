import SwiftUI
import VisionKit

/// S1: V-A (no per-capture callback; all pages at once) and V-B (nothing written to the container).
@MainActor
@Observable
final class CaptureModel {
  var isPresented = false
  var events: [String] = []
  var callbackCount = 0
  var pageCount: Int?
  var durationText: String?
  var before: ContainerSnapshot?
  var diffImmediate: [String]?
  var diffDelayed: [String]?
  /// In memory only, never written to disk. When on, every page image is read as the production
  /// OCR flow would read it (`imageOfPage(at:)`, then `.cgImage`), so V-B covers that code path.
  var images: [UIImage] = []
  var retainImages: Bool
  var variant = ""

  init(retainImages: Bool = false) { self.retainImages = retainImages }

  private var presentedAt: ContinuousClock.Instant?
  private let clock = ContinuousClock()

  var supported: Bool { VNDocumentCameraViewController.isSupported }

  func start() {
    // A new scan never reuses images from an earlier one (a cancel must not re-run OCR on stale pages).
    images = []
    events = []
    callbackCount = 0
    pageCount = nil
    durationText = nil
    diffImmediate = nil
    diffDelayed = nil
    before = ContainerSnapshot.take()
    presentedAt = clock.now
    isPresented = true
  }

  private func record(_ name: String) {
    callbackCount += 1
    let elapsed = presentedAt.map { clock.now - $0 }
    events.append("\(name) at \(elapsed.map { "\($0)" } ?? "?") after presentation")
    durationText = elapsed.map { "\($0)" }
  }

  func finished(pages: Int, images: [UIImage] = []) {
    self.images = images
    // Force the bitmap to materialise, exactly as OCR will (`compactMap(\.cgImage)`).
    for image in images { _ = image.cgImage }
    record("didFinishWith (\(pages) pages together)")
    pageCount = pages
    isPresented = false
  }

  func cancelled() {
    record("didCancel")
    isPresented = false
  }

  func failed(_ description: String) {
    record("didFailWithError: \(description)")
    isPresented = false
  }

  /// Called from the cover's onDismiss, after VisionKit has torn down; a second
  /// snapshot follows ~2 s later in case temp cleanup lands late.
  func dismissed() async {
    guard let before else { return }
    diffImmediate = before.diff(ContainerSnapshot.take())
    try? await Task.sleep(for: .seconds(2))
    diffDelayed = before.diff(ContainerSnapshot.take())
    if variant.hasPrefix("images read") { images = [] }
  }
}

struct CaptureSpike: View {
  @State private var model = CaptureModel()

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text("V-A: expect exactly one callback (didFinishWith) carrying all pages.")
        Text("V-B: expect an empty container diff after a 2-page scan.")
        if model.supported {
          Button("Scan, read every page image, then snapshot (decisive for V-B)") {
            model.retainImages = true
            model.variant = "images read (imageOfPage + cgImage)"
            model.start()
          }
          .buttonStyle(.borderedProminent)
          Button("Scan only, images not read (secondary)") {
            model.retainImages = false
            model.variant = "images not read"
            model.start()
          }
          .buttonStyle(.bordered)
        } else {
          Text(
            "NOT SUPPORTED: VNDocumentCameraViewController.isSupported is false on this device (simulator). Run on a real iPhone."
          )
          .foregroundStyle(.red)
        }
        Text("Variant: \(model.variant.isEmpty ? "none yet" : model.variant)")
        Text("Device: \(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)")
        Text("isSupported: \(model.supported ? "true" : "false")")
        Text("Total callbacks: \(model.callbackCount)")
        Text("Presentation to callback: \(model.durationText ?? "n/a")")
        Text("Pages received: \(model.pageCount.map(String.init) ?? "none yet")")
        Text("Events:")
        ForEach(Array(model.events.enumerated()), id: \.offset) { _, event in
          Text("• \(event)")
        }
        diffView("Container diff right after dismissal", model.diffImmediate)
        diffView("Container diff ~2 s later", model.diffDelayed)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding()
    }
    .navigationTitle("S1 Capture")
    .fullScreenCover(
      isPresented: $model.isPresented,
      onDismiss: { Task { await model.dismissed() } },
      content: { DocumentScanner(model: model).ignoresSafeArea() }
    )
  }
}

extension CaptureSpike {
  @ViewBuilder
  fileprivate func diffView(_ title: String, _ lines: [String]?) -> some View {
    if let lines {
      Text("\(title) (\(lines.count)):")
      if lines.isEmpty { Text("(empty)") }
      ForEach(lines, id: \.self) { line in
        Text(line).font(.caption.monospaced())
      }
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
      let images =
        model.retainImages ? (0..<scan.pageCount).map { scan.imageOfPage(at: $0) } : []
      model.finished(pages: scan.pageCount, images: images)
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
