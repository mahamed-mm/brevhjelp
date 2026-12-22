import LetterSchema
import PrivacyUI
import SwiftUI

/// Opens the sender's official website (design-system 6.17). It takes a key of the shipped
/// allowlist, never an address. A sender without one has no row, not a disabled one.
struct LinkRow: View {
  private let domain: DomainKey
  private let isPrimary: Bool

  /// `isPrimary`: the row is the screen's one filled button (Result Low Confidence without a
  /// phone number).
  init(domain: DomainKey, isPrimary: Bool) {
    self.domain = domain
    self.isPrimary = isPrimary
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.officialPage) private var officialPage
  @State private var isOpen = false

  var body: some View {
    let note = localization.text(.linkNote)
    VStack(alignment: .leading, spacing: Space.s1) {
      link
        .accessibilityLabel(Text(verbatim: localization.text(.linkRow, domain.rawValue)))
        .accessibilityHint(Text(verbatim: note))
        .accessibilityRemoveTraits(.isButton)
        .accessibilityAddTraits(.isLink)
      Text(verbatim: note)
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityHidden(true)
    }
    .neverCut()
    .fullScreenCover(isPresented: $isOpen) { officialPage(domain) }
  }

  @ViewBuilder private var link: some View {
    // The name runs from left to right in every language, and breaks after its dot.
    let name = domain.rawValue.replacing(".", with: "." + String(LineBreaks.opportunity))
    let title = localization.text(.linkRow, "\u{2066}" + name + "\u{2069}")
    if isPrimary {
      PrimaryButton(title, symbol: .arrowUpForwardSquare) { isOpen = true }
    } else {
      Button {
        isOpen = true
      } label: {
        SymbolLabel(text: title, symbol: .arrowUpForwardSquare, style: .headline)
      }
      .buttonStyle(LinkRowStyle())
    }
  }
}

private struct LinkRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(Color(.primary))
      .padding(Space.s4)
      .frame(maxWidth: .infinity, minHeight: Size.row, alignment: .leading)
      .controlSurface(fill: configuration.isPressed ? .primaryTint : .surface, edge: .border)
  }
}
