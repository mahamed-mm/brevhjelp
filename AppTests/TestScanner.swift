import SwiftUI

@testable import Brevhjelp

/// Stands in for the camera, which a simulator does not have. It stays open until the test ends the
/// scan.
@MainActor final class TestScanner {
  /// The label of what is shown.
  static let label = "Test scanner"
  static let color = UIColor(red: 1, green: 0, blue: 0, alpha: 1)

  /// How the scan on the screen can end. nil while no scanner is open.
  private(set) var calls: ScannerCalls?
  private(set) var openings = 0

  /// For `\.documentScanner`.
  func view(_ calls: ScannerCalls) -> AnyView {
    AnyView(
      Color(uiColor: Self.color)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: Self.label))
        .onAppear {
          self.calls = calls
          self.openings += 1
        }
        .onDisappear { self.calls = nil })
  }
}
