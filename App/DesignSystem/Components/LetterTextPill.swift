import SwiftUI

/// Opens the letter's text, one tap away on every result (design-system 6.14).
struct LetterTextPill: View {
  private let action: () -> Void

  init(action: @escaping () -> Void) {
    self.action = action
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let isStacked = dynamicTypeSize.stacksSymbols
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(spacing: Space.s2))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.s2))
    Button(action: action) {
      layout {
        SymbolLabel(text: localization.text(.originalPill), symbol: .docText, style: .headline)
          .frame(maxWidth: .infinity, alignment: .leading)
        SymbolImage(symbol: .chevronForward, style: .headline)
          .frame(maxWidth: isStacked ? .infinity : nil, alignment: .trailing)
      }
    }
    .buttonStyle(LetterTextPillStyle())
    .neverCut()
    .accessibilityHint(Text(verbatim: localization.text(.a11yHintOriginalPill)))
    .identified(by: .originalPill)
  }
}

private struct LetterTextPillStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(Color(.primary))
      .padding(Space.s4)
      .frame(minHeight: Size.button)
      .controlSurface(
        fill: configuration.isPressed ? .primaryTint : .surface, edge: .borderStrong,
        edgeWidth: Size.outline)
  }
}
