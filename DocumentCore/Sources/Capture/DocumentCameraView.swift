import SwiftUI
import VisionKit

/// Wraps `VNDocumentCameraViewController`. Page images go to `onFinish` as in-memory
/// `CGImage`s and are never written anywhere.
public struct DocumentCameraView: UIViewControllerRepresentable {
  private let onFinish: ([CapturedPage]) -> Void
  private let onCancel: () -> Void
  private let onFailure: () -> Void

  public init(
    onFinish: @escaping ([CapturedPage]) -> Void,
    onCancel: @escaping () -> Void,
    onFailure: @escaping () -> Void
  ) {
    self.onFinish = onFinish
    self.onCancel = onCancel
    self.onFailure = onFailure
  }

  public static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

  public func makeCoordinator() -> Coordinator {
    Coordinator(onFinish: onFinish, onCancel: onCancel, onFailure: onFailure)
  }

  public func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
    let controller = VNDocumentCameraViewController()
    controller.delegate = context.coordinator
    return controller
  }

  public func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context)
  {}

  @MainActor
  public final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
    let onFinish: ([CapturedPage]) -> Void
    let onCancel: () -> Void
    let onFailure: () -> Void

    init(
      onFinish: @escaping ([CapturedPage]) -> Void, onCancel: @escaping () -> Void,
      onFailure: @escaping () -> Void
    ) {
      self.onFinish = onFinish
      self.onCancel = onCancel
      self.onFailure = onFailure
    }

    public func documentCameraViewController(
      _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
    ) {
      var pages: [CapturedPage] = []
      for index in 0..<scan.pageCount {
        guard let cgImage = scan.imageOfPage(at: index).cgImage else {
          onFailure()
          return
        }
        pages.append(CapturedPage(number: index + 1, image: cgImage))
      }
      onFinish(pages)
    }

    public func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController)
    {
      onCancel()
    }

    public func documentCameraViewController(
      _ controller: VNDocumentCameraViewController, didFailWithError error: Error
    ) {
      onFailure()
    }
  }
}
