import SwiftUI

/// What saving letters means, in four promises, before it is turned on (screens.md 2.13). It turns
/// nothing on and closes nothing itself: who opens it does both.
struct HistorySheetView: View {
  /// "Turn on history".
  let onTurnOn: () -> Void
  /// "Not now" and Close. Nothing is saved.
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var localization

  private static let rows: [(Symbol, L10nKey)] = [
    (.iphone, .hsheetRow1), (.lockShield, .hsheetRow2), (.trash, .hsheetRow3),
    (.icloudSlash, .hsheetRow4),
  ]

  var body: some View {
    FittedSheet {
      VStack(alignment: .leading, spacing: Space.blockGap) {
        SheetHeader(
          localization.text(.hsheetHeading), titleKey: .hsheetHeading,
          closeTitle: localization.text(.sheetClose), closeKey: .sheetClose, onClose: onClose)
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Self.rows, id: \.1) { symbol, key in
            IconRow(symbol: symbol, text: localization.text(key))
          }
        }
        HistorySheetButtons(onTurnOn: onTurnOn, onClose: onClose)
      }
    }
  }
}

/// The two answers of the sheet. They take no tap at first: the second half of a double tap on what
/// has opened the sheet can land here, and nobody has read the promises by then (ruling P165). The
/// lock of the screen does not reach a sheet.
struct HistorySheetButtons: View {
  let onTurnOn: () -> Void
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(spacing: Space.buttonGap) {
      PrimaryButton(localization.text(.hsheetCta), symbol: .checkmarkCircle, action: onTurnOn)
        .identified(by: .hsheetCta)
      SecondaryButton(
        localization.text(.hsheetNotNow), symbol: .chevronBackward, action: onClose
      )
      .identified(by: .hsheetNotNow)
    }
    // The sheet slides for half a second of it. The other half is for reading (ruling P173).
    .tapLock(on: true, lockedAtFirst: true, for: .milliseconds(1_100))
  }
}
