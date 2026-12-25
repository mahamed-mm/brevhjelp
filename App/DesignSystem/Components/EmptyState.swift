import SwiftUI

/// What a list says when it is empty (design-system 6.22).
struct EmptyState: View {
  let symbol: Symbol
  let text: String

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(spacing: Space.s4) {
      if !dynamicTypeSize.stacksSymbols {
        SymbolImage(symbol: symbol, style: .title1).foregroundStyle(Color(.textSecondary))
      }
      Text(verbatim: text)
        .typeStyle(.title2)
        .foregroundStyle(Color(.textPrimary))
        .multilineTextAlignment(.center)
        .frame(maxWidth: Size.emptyStateMax)
    }
    .frame(maxWidth: .infinity)
  }
}
