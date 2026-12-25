import SwiftUI

/// One choice in a list, or one place to go (design-system 6.6).
struct OptionRow: View {
  enum State {
    case unselected
    case selected
    /// The language in use. It looks selected, and VoiceOver says that it is the current one.
    case current
    /// Opens something: a chevron instead of a mark.
    case navigates
  }

  private let title: String
  private let languageTag: String?
  private let state: State
  private let action: () -> Void

  /// `languageTag` is the language the title is in, as "nb", when that is not the app's.
  /// VoiceOver then speaks the title in it.
  init(_ title: String, languageTag: String?, state: State, action: @escaping () -> Void) {
    self.title = title
    self.languageTag = languageTag
    self.state = state
    self.action = action
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(LocalizationController.self) private var localization

  var body: some View {
    let isStacked = dynamicTypeSize.stacksSymbols
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(spacing: Space.s2))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.s3))
    Button(action: action) {
      layout {
        Text(spokenTitle)
          .typeStyle(.headline)
          .foregroundStyle(Color(.textPrimary))
          .multilineTextAlignment(.leading)
          .neverCut()
          .frame(maxWidth: .infinity, alignment: .leading)
        mark.frame(maxWidth: isStacked ? .infinity : nil, alignment: .trailing)
      }
    }
    .buttonStyle(OptionRowStyle(isMarked: state == .selected || state == .current))
    .accessibilityAddTraits(state == .selected ? .isSelected : [])
    .accessibilityValue(
      Text(verbatim: state == .current ? localization.text(.langA11yCurrent) : ""))
  }

  private var spokenTitle: AttributedString {
    var spoken = AttributedString(title)
    spoken.languageIdentifier = languageTag
    return spoken
  }

  @ViewBuilder private var mark: some View {
    switch state {
    case .unselected: EmptyView()
    case .selected, .current:
      SymbolImage(symbol: .checkmark, style: .headline).foregroundStyle(Color(.primary))
    case .navigates:
      SymbolImage(symbol: .chevronForward, style: .headline)
        .foregroundStyle(Color(.textSecondary))
    }
  }
}

private struct OptionRowStyle: ButtonStyle {
  let isMarked: Bool

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(Space.s4)
      .frame(minHeight: Size.row)
      .controlSurface(
        fill: isMarked || configuration.isPressed ? .primaryTint : .surface,
        edge: isMarked ? .primary : .borderStrong, edgeWidth: isMarked ? Size.ring : Size.edge)
  }
}
