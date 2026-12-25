import LetterSchema
import PrivacyUI
import SwiftUI

/// Opens the sender's official website (design-system 6.17). It takes a key of the shipped
/// allowlist, never an address. A sender without one has no row, not a disabled one.
struct LinkRow: View {
  private let domain: DomainKey
  private let isPrimary: Bool
  private let onOpen: () -> Void

  /// `isPrimary`: the row is the screen's one filled button (Result Low Confidence without a
  /// phone number). `onOpen` is called for each tap, before the page opens.
  init(domain: DomainKey, isPrimary: Bool, onOpen: @escaping () -> Void = {}) {
    self.domain = domain
    self.isPrimary = isPrimary
    self.onOpen = onOpen
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.officialPage) private var officialPage
  @State private var isOpen = false

  var body: some View {
    let note = localization.text(.linkNote)
    VStack(alignment: .leading, spacing: Space.s1) {
      // The name breaks after its dot when it has no room on a line, and never with a hyphen.
      ButtonKeepingWhole(
        forms: [
          (title([domain.rawValue]), [domain.rawValue]),
          (title(LineBreaks.parts(of: domain.rawValue)), LineBreaks.parts(of: domain.rawValue)),
        ],
        lastTitle: title(LineBreaks.drawnParts(of: domain.rawValue))
      ) { title in
        link(title)
          .accessibilityLabel(Text(verbatim: localization.text(.linkRow, domain.rawValue)))
          .accessibilityHint(Text(verbatim: note))
          .accessibilityRemoveTraits(.isButton)
          .accessibilityAddTraits(.isLink)
          .identified(by: .linkRow)
      }
      Text(verbatim: note)
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityHidden(true)
    }
    .neverCut()
    .fullScreenCover(isPresented: $isOpen) { officialPage(domain) }
  }

  /// The name runs from left to right in every language, and may break between `parts`.
  private func title(_ parts: [String]) -> String {
    let name = parts.joined(separator: String(LineBreaks.opportunity))
    return localization.text(.linkRow, "\u{2066}" + name + "\u{2069}")
  }

  private func open() {
    onOpen()
    isOpen = true
  }

  @ViewBuilder private func link(_ title: String) -> some View {
    if isPrimary {
      PrimaryButton(title, symbol: .arrowUpForwardSquare, action: open)
    } else {
      Button(action: open) {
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
