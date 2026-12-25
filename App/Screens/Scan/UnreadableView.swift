import SwiftUI

/// Error Unreadable (screens.md 2.11): what helps to take a better photo, and a way to the sender
/// for someone who cannot. Make a new one each time the step comes, so that each is left once.
struct UnreadableView: View {
  let model: AppModel
  let session: ScanSession

  @Environment(LocalizationController.self) private var l10n
  @State private var picker = SheetOpening()
  @State private var wayOut = WayOut()

  var body: some View {
    // The card comes by itself, under a finger that may be tapping what it waited for. The lock of
    // the screen does not reach a cover, and this one does not reach the card as a sheet.
    Color(.overlayInk).ignoresSafeArea().errorCard(isShown: true) { card(l10n) }
      .tapLock(on: true, lockedAtFirst: true)
  }

  /// Not private: a picture shows its parts, because it cannot show a sheet that is presented.
  func card(_ l10n: LocalizationController) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: l10n.text(.unreadHeading), titleKey: .unreadHeading, symbol: .docTextMagnifyingglass,
      message: unreadablePages.map { l10n.text(.pageMarker, String($0)) }, lock: 0
    ) {
      VStack(spacing: 0) {
        IconRow(symbol: .sunMax, text: l10n.text(.unreadTip1))
        IconRow(symbol: .handRaised, text: l10n.text(.unreadTip2))
        IconRow(symbol: .rectangleDashed, text: l10n.text(.unreadTip3))
        if session.failedReads > 1 {
          IconRow(symbol: .person2, text: l10n.text(.unreadTip4)).identified(by: .unreadTip4)
        }
      }
    } buttons: {
      PrimaryButton(l10n.text(.unreadRetry), symbol: .docViewfinder) {
        wayOut.take(model.retryUnreadable)
      }
      .identified(by: .unreadRetry)
      SecondaryButton(l10n.text(.unreadCant), symbol: .buildingColumns) { picker.open() }
        .identified(by: .unreadCant)
        .sheet(isPresented: $picker.isOpen, onDismiss: { picker.hasGone() }) {
          SenderPickerView(onContact: model.contactTapped) { picker.close() }
            .onAppear { picker.hasCome = true }
        }
      QuietLink(l10n.text(.unreadClose)) { wayOut.take(model.endSession) }
        .identified(by: .unreadClose)
    } onSwipeAway: { [wayOut] in
      wayOut.swipedAway(from: session, in: model)
    }
  }

  /// Only where there are others that could be meant.
  private var unreadablePages: [Int] { session.pages.count > 1 ? session.unreadablePages : [] }
}

/// How one card was left.
@MainActor final class WayOut {
  private var isTaken = false

  /// By a button.
  func take(_ way: () -> Void) {
    isTaken = true
    way()
  }

  /// By a swipe, which does what Close does. The system can tell of it again, half a second after
  /// the sheet has closed. The letter may be on this step once more by then, or there is another.
  func swipedAway(from session: ScanSession, in model: AppModel) {
    guard !isTaken, model.session === session, session.step == .unreadable else { return }
    take(model.endSession)
  }
}
