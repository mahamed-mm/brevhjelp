import SwiftUI
import Testing

@testable import Brevhjelp

/// Saved letters (screens.md 2.12 and 2.13).
@MainActor
struct HistorySnapshots {
  @Test func sheet() throws {
    try snapshot("history.sheet", .somali) { _ in
      HistorySheetView(onTurnOn: {}, onClose: {}).background(Color(.surfaceElevated))
    }
  }
}
