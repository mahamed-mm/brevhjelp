import Capture
import SwiftUI

/// From the camera to the text of the letter (screens.md 2.5, 2.11), in the scan cover. The step of
/// the letter says what is shown: the scanner, the page prompt, or Error Unreadable. The last two
/// stand on dark paper, because the camera is off by then.
struct ScanFlowView: View {
  let model: AppModel

  var body: some View {
    ZStack {
      Color(.overlayInk).ignoresSafeArea()
      // There is no letter any more while the cover slides out.
      if let session = model.session {
        ScanStepView(model: model, session: session).id(ObjectIdentifier(session))
      }
    }
  }
}

private struct ScanStepView: View {
  let model: AppModel
  let session: ScanSession

  @Environment(\.documentScanner) private var documentScanner
  /// "Add page" has opened the scanner. The letter stays at its pages meanwhile.
  @State private var isAdding = false

  private var isScannerOpen: Bool {
    session.step == .scanning || session.step == .pages && isAdding
  }

  /// Until the cover is closed, also when the text is there: they go together.
  private var showsPages: Bool { !isScannerOpen && session.step != .unreadable }

  var body: some View {
    let prompt = PagesPrompt(model: model, session: session) { isAdding = true }
    ZStack {
      Color.clear
      if isScannerOpen {
        documentScanner(calls).ignoresSafeArea()
      } else if session.step == .unreadable {
        UnreadableView(model: model, session: session)
      }
    }
    .sheet(isPresented: .constant(showsPages)) {
      PagesSheet(prompt: prompt)
    }
  }

  private var calls: ScannerCalls {
    ScannerCalls(
      onFinish: { pages in
        close { pages.isEmpty ? model.scannerCancelled() : session.scanned(pages) }
      },
      onCancel: { close(then: model.scannerCancelled) },
      onFailure: { close(then: session.scannerFailed) })
  }

  /// What the scanner reports counts once, and only for the letter it was opened for.
  private func close(then report: () -> Void) {
    guard model.session === session, isScannerOpen else { return }
    isAdding = false
    report()
  }
}

/// How a scan ends. The scanner calls one of them.
struct ScannerCalls {
  /// With the photos, in the order they were taken.
  let onFinish: ([CapturedPage]) -> Void
  let onCancel: () -> Void
  let onFailure: () -> Void
}

/// The system's scanner. Where there is none, the camera has failed.
private struct SystemScanner: View {
  let calls: ScannerCalls

  var body: some View {
    if DocumentCameraView.isSupported {
      DocumentCameraView(
        onFinish: calls.onFinish, onCancel: calls.onCancel, onFailure: calls.onFailure)
    } else {
      Color.clear.onAppear(perform: calls.onFailure)
    }
  }
}

private struct DocumentScannerKey: EnvironmentKey {
  static let defaultValue: @MainActor @Sendable (ScannerCalls) -> AnyView = {
    AnyView(SystemScanner(calls: $0))
  }
}

extension EnvironmentValues {
  /// Test seam: a simulator has no document camera, so tests and `App/Debug` put a stand-in here.
  /// The app itself never sets it.
  var documentScanner: @MainActor @Sendable (ScannerCalls) -> AnyView {
    get { self[DocumentScannerKey.self] }
    set { self[DocumentScannerKey.self] = newValue }
  }
}
