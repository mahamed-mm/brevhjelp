import SwiftUI

/// White paper for what the app says (design-system 6.7). The card is not one element for
/// VoiceOver: its header is a heading, and everything in it is reached on its own.
struct Card<Content: View>: View {
  private let header: String?
  private let headerKey: L10nKey?
  private let symbol: Symbol?
  private let content: Content

  /// `headerKey` is the copy key of `header`, by which UI tests find it.
  init(
    header: String?, headerKey: L10nKey? = nil, symbol: Symbol?,
    @ViewBuilder content: () -> Content
  ) {
    self.header = header
    self.headerKey = headerKey
    self.symbol = symbol
    self.content = content()
  }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Radius.card)
    VStack(alignment: .leading, spacing: Space.s3) {
      if let header {
        SymbolLabel(
          text: header, symbol: symbol, style: .title3, symbolColor: .textSecondary
        )
        .foregroundStyle(Color(.textPrimary))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(headerKey?.rawValue ?? "")
      }
      content
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(Space.cardPadding)
    .background(Color(.surface), in: shape)
    .overlay { shape.strokeBorder(Color(.border), lineWidth: Size.edge) }
  }
}
