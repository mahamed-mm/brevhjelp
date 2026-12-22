import SwiftUI

/// Says that one thing is unsure (design-system 6.10). It is a word on a small paper, not a
/// button.
///
/// VoiceOver never stops at it: the row or block that holds it says `kind.key`, in the place 6.10
/// gives. Never on the Deadline Banner, and never two under one sentence.
struct ConfidenceBadge: View {
  enum Kind {
    /// Amber: a field that may have been read wrong.
    case checkThis
    /// Neutral: a saved letter that was not understood well.
    case notSure

    var key: L10nKey {
      switch self {
      case .checkThis: .badgeCheckThis
      case .notSure: .badgeNotSure
      }
    }
  }

  private let kind: Kind

  init(_ kind: Kind) {
    self.kind = kind
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let isAmber = kind == .checkThis
    SymbolLabel(
      text: localization.text(kind.key),
      symbol: isAmber ? .exclamationmarkCircle : .questionmarkCircle, style: .headline,
      symbolColor: isAmber ? .uncertainAccent : .chipText, gap: Space.s1
    )
    .foregroundStyle(Color(isAmber ? .uncertainText : .chipText))
    .chipPaper(
      fill: isAmber ? .uncertainBg : .chipBg,
      // The fill is hard to see on white, and nothing else gives it an edge (2.6.7).
      edge: contrast == .increased ? (isAmber ? .uncertainAccent : .chipBorder) : nil
    )
    .accessibilityHidden(true)
  }
}

extension View {
  /// The small paper of a Confidence Badge and a Redaction Chip (6.10, 6.13).
  func chipPaper(fill: ColorToken, edge: ColorToken?) -> some View {
    padding(.vertical, Space.s1)
      .padding(.horizontal, Space.s2)
      .controlSurface(RoundedRectangle(cornerRadius: Radius.chip), fill: fill, edge: edge)
  }
}
