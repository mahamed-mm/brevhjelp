#if DEBUG
  import Capture
  import CoreGraphics
  import SwiftUI

  /// Stands in for the system's camera, which a simulator does not have. Each button is one way a
  /// scan can end. The photos are blank: a letter is never drawn.
  struct DebugScannerView: View {
    /// How many pages the letter has.
    let pageCount: Int
    let calls: ScannerCalls

    var body: some View {
      VStack(spacing: 24) {
        button("Take all pages", "debug.scanner.all") { calls.onFinish(photos(pageCount)) }
        button("Take one page", "debug.scanner.one") { calls.onFinish(photos(1)) }
        button("Cancel", "debug.scanner.cancel", action: calls.onCancel)
        button("Fail", "debug.scanner.fail", action: calls.onFailure)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.black)
    }

    private func button(
      _ title: String, _ identifier: String, action: @escaping () -> Void
    ) -> some View {
      Button(action: action) {
        Text(verbatim: title).foregroundStyle(.white).frame(minHeight: 56)
      }
      .accessibilityIdentifier(identifier)
    }

    private func photos(_ count: Int) -> [CapturedPage] {
      (0..<count).compactMap { index in
        Self.blank.map { CapturedPage(number: index + 1, image: $0) }
      }
    }

    /// White paper in the shape of an A4 page.
    private static let blank: CGImage? = {
      let context = CGContext(
        data: nil, width: 595, height: 842, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
      context?.setFillColor(gray: 1, alpha: 1)
      context?.fill(CGRect(x: 0, y: 0, width: 595, height: 842))
      return context?.makeImage()
    }()
  }

  extension View {
    /// The stand-in, when the app was started with a letter.
    func scanner(of launch: DebugLaunch) -> some View {
      transformEnvironment(\.documentScanner) { scanner in
        guard let count = launch.letter?.pages.count else { return }
        scanner = { AnyView(DebugScannerView(pageCount: count, calls: $0)) }
      }
    }
  }
#endif
