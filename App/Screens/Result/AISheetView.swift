import SwiftUI

/// What the explanation is and what it is not, in four sentences (screens.md 1, "AI explanation
/// sheet"). It comes once by itself, with the first result, and is behind the Disclosure Line at
/// any time.
struct AISheetView: View {
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    FittedSheet {
      VStack(alignment: .leading, spacing: Space.blockGap) {
        SheetHeader(
          localization.text(.aisheetHeading), titleKey: .aisheetHeading,
          closeTitle: localization.text(.sheetClose), closeKey: .sheetClose, onClose: onClose)
        AIExplanationRows()
        PrimaryButton(
          localization.text(.aisheetCta), symbol: .checkmarkCircle, action: onClose
        )
        .identified(by: .aisheetCta)
      }
    }
    // It comes by itself and only once, so no quick tap may close it unread: Close is locked too
    // (rulings P10-10 and P173).
    .tapLock(on: true, lockedAtFirst: true, for: .milliseconds(1_100))
  }
}

/// The four sentences, in the sheet and on the page that Settings opens.
struct AIExplanationRows: View {
  @Environment(LocalizationController.self) private var localization

  private static let rows: [L10nKey] = [.aisheetRow1, .aisheetRow2, .aisheetRow3, .aisheetRow4]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(Self.rows.enumerated()), id: \.offset) { index, key in
        IconRow(symbol: nil, number: index + 1, text: localization.text(key))
          .identified(by: key)
      }
    }
  }
}
