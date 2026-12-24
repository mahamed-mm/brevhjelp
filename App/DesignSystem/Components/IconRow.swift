import SwiftUI

/// One or two sentences beside a round symbol (design-system 6.5). Rows stand directly under each
/// other: each has 16 pt above and below it, 8 on Privacy Promise (P184).
///
/// VoiceOver reads the row as one element, the number and then the text. For other words, such
/// as "Step 1 of 3", put `.accessibilityLabel` on the row: it replaces the row's own.
struct IconRow: View {
  /// Without a symbol the number stands in the circle.
  let symbol: Symbol?
  var number: Int?
  let text: String
  /// Above and below the row.
  var verticalPadding = Space.s4

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @ScaledMetric(relativeTo: .headline) private var scaledCircle = Size.iconCircle

  var body: some View {
    Group {
      if dynamicTypeSize.stacksSymbols {
        VStack(alignment: .leading, spacing: Space.s2) {
          HStack(spacing: Space.iconText) {
            numberBesideCircle
            circle
          }
          sentence
        }
      } else {
        // The circle is level with the first lines of the text, a step's with the middle.
        HStack(alignment: number == nil ? .top : .center, spacing: Space.iconText) {
          circle
          numberBesideCircle
          sentence.frame(minHeight: circleSize)
        }
      }
    }
    .padding(.vertical, verticalPadding)
    .accessibilityElement(children: .combine)
  }

  /// Grows with the text up to 56 pt, and what is in it with the circle.
  private var circleSize: CGFloat { min(scaledCircle, Size.iconCircleMax) }

  private var sentence: some View {
    Text(verbatim: text)
      .typeStyle(.paragraph)
      .foregroundStyle(Color(.textPrimary))
      .neverCut()
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var circle: some View {
    Group {
      if let symbol {
        SymbolImage(symbol: symbol, style: .headline, fillsSpace: true)
          .foregroundStyle(Color(.primary))
          .padding(Space.s3)
      } else if let number {
        numeral(number)
      }
    }
    .frame(width: circleSize, height: circleSize)
    .controlSurface(Circle(), fill: .primaryTint)
  }

  @ViewBuilder private var numberBesideCircle: some View {
    if symbol != nil, let number { numeral(number) }
  }

  private func numeral(_ number: Int) -> some View {
    Text(number, format: .number)
      .typeStyle(.headline)
      .foregroundStyle(Color(.textSecondary))
  }
}
