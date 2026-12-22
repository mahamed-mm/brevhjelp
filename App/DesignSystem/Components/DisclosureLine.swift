import SwiftUI

/// Says that an AI wrote the explanation and that it can be wrong, and opens the sheet about it
/// (design-system 6.11). It has no close and no shorter form, and is the same whatever the
/// confidence.
struct DisclosureLine: View {
  private let onTap: () -> Void

  init(onTap: @escaping () -> Void) {
    self.onTap = onTap
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let isStacked = dynamicTypeSize.stacksSymbols
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s2))
      : AnyLayout(HStackLayout(spacing: Space.iconText))
    Button(action: onTap) {
      layout {
        SymbolImage(symbol: .sparkles, style: .body)
          .foregroundStyle(Color(.primary))
        Text(verbatim: localization.text(.resultDisclosure))
          .typeStyle(.paragraph)
          .foregroundStyle(Color(.textPrimary))
          .multilineTextAlignment(.leading)
          .frame(maxWidth: .infinity, alignment: .leading)
        SymbolImage(symbol: .chevronForward, style: .body)
          .foregroundStyle(Color(.primary))
          .frame(maxWidth: isStacked ? .infinity : nil, alignment: .trailing)
      }
    }
    .buttonStyle(DisclosureLineStyle())
    .neverCut()
    .accessibilityHint(Text(verbatim: localization.text(.a11yHintDisclosure)))
    .identified(by: .resultDisclosure)
  }
}

private struct DisclosureLineStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(Space.s3)
      .frame(minHeight: Size.row)
      .controlSurface(fill: .primaryTint, edge: configuration.isPressed ? .primary : nil)
  }
}
