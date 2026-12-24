import SwiftUI

/// A small action in plum text (design-system 6.3). It is as wide as its text plus 8 pt on both
/// sides and never narrower than 44 pt, and is never disabled: a link that cannot be used is left out.
struct QuietLink: View {
  private let title: String
  private let symbol: Symbol?
  private let action: () -> Void

  init(_ title: String, symbol: Symbol? = nil, action: @escaping () -> Void) {
    self.title = title
    self.symbol = symbol
    self.action = action
  }

  var body: some View {
    Button(action: action) {
      SymbolLabel(text: title, symbol: symbol, style: .body, gap: Space.s1)
    }
    .buttonStyle(QuietButtonStyle())
  }
}
