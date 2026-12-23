import SwiftUI
import Testing

@testable import Brevhjelp

@MainActor
struct ProcessingSnapshots {
  /// `isSlow`: the wait line is there, as Figma draws it.
  private struct Sending: View {
    let isBodySent: Bool
    let removedCount: Int

    var body: some View {
      NavigationStack {
        ScreenScaffold(title: nil, back: nil) {
          SendingPart(isBodySent: isBodySent, removedCount: removedCount, isSlow: true) {}
        } buttons: {
        }
      }
    }
  }

  @Test func sendingSome() throws {
    try snapshot("sending.some", .matrix) { _ in Sending(isBodySent: false, removedCount: 1) }
  }

  @Test func sendingNone() throws {
    try snapshot("sending.none", .somali) { _ in Sending(isBodySent: false, removedCount: 0) }
  }

  @Test func sentSome() throws {
    try snapshot("sent.some", .somali) { _ in Sending(isBodySent: true, removedCount: 1) }
  }

  @Test func sentNone() throws {
    try snapshot("sent.none", .somali) { _ in Sending(isBodySent: true, removedCount: 0) }
  }

  /// The card in the page, or from AX1, where it is a sheet, that sheet. A picture cannot present
  /// one.
  private struct Failure<Content: View, Buttons: View>: View {
    let card: ErrorCard<Content, Buttons>
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
      if dynamicTypeSize.isAccessibilitySize {
        SheetPage { card.parts }.background(Color(.surfaceElevated))
      } else {
        NavigationStack {
          ScreenScaffold(title: nil, back: nil) {
            card
          } buttons: {
          }
        }
      }
    }
  }

  @Test func failure() throws {
    try snapshot("sending.error", .somali) { l10n in
      Failure(
        card: ProcessingView.failureCard(
          in: l10n, lock: 0, onRetry: {}, onBack: {}, onSwipeAway: {}))
    }
  }
}
