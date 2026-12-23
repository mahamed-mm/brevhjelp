import SwiftUI

/// The one sentence at the top of a screen (design-system 6.4). VoiceOver speaks it in the
/// language of the `locale` in the environment, so a heading in several languages is several of
/// these, each with its own `.environment(\.locale, …)`.
struct SentenceHeading: View {
  private let text: String
  private let symbol: Symbol?

  /// `symbol` stands above the sentence and only decorates it; it hides from AX3.
  init(_ text: String, symbol: Symbol? = nil) {
    self.text = text
    self.symbol = symbol
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(spacing: Space.s3) {
      if let symbol, !dynamicTypeSize.stacksSymbols {
        SymbolImage(symbol: symbol, style: .title1).foregroundStyle(Color(.textSecondary))
      }
      Text(verbatim: text)
        .typeStyle(.title1)
        .foregroundStyle(Color(.textPrimary))
        .neverCut()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
  }
}
