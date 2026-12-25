import SwiftUI

extension DynamicTypeSize {
  /// AX3 and above: no symbol shares a line with text (design-system 5.4).
  var stacksSymbols: Bool { self >= .accessibility3 }

  /// Between paragraphs. The space between lines grows with the text, so a gap that does not would
  /// be lost among them (P221).
  var paragraphGap: CGFloat { isAccessibilitySize ? Space.s6 : Space.s3 }
}

/// A symbol. VoiceOver skips it: the words beside it say what it means.
struct SymbolImage: View {
  let symbol: Symbol
  let style: TypeStyle
  /// As large as the space it is given, not as the text of `style`.
  var fillsSpace = false

  var body: some View {
    image
      .typeStyle(style)
      .symbolRenderingMode(.monochrome)
      .flipsForRightToLeftLayoutDirection(symbol.needsMirroring)
      .accessibilityHidden(true)
  }

  @ViewBuilder private var image: some View {
    if fillsSpace {
      Image(systemName: symbol.name).resizable().scaledToFit()
    } else {
      Image(systemName: symbol.name)
    }
  }
}

/// A symbol and its words on one line; from AX3 the symbol stands above them (5.4).
struct SymbolLabel: View {
  let text: String
  let symbol: Symbol?
  let style: TypeStyle
  /// The symbol's own colour. Without one it has the colour of the text.
  var symbolColor: ColorToken?
  var isCentered = false
  var gap = Space.s2

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let layout =
      dynamicTypeSize.stacksSymbols
      ? AnyLayout(VStackLayout(alignment: isCentered ? .center : .leading, spacing: gap))
      : AnyLayout(HStackLayout(alignment: isCentered ? .center : .firstTextBaseline, spacing: gap))
    layout {
      if let symbol {
        if let symbolColor {
          SymbolImage(symbol: symbol, style: style).foregroundStyle(Color(symbolColor))
        } else {
          SymbolImage(symbol: symbol, style: style)
        }
      }
      Text(verbatim: text)
        .typeStyle(style)
        .multilineTextAlignment(isCentered ? .center : .leading)
    }
  }
}
