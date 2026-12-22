import SwiftUI

/// An outlined button, stacked 12 pt below the primary one (design-system 6.2).
struct SecondaryButton: View {
  enum Role {
    case normal
    /// Deletes something. It always shows the trash, because red alone does not say it (5.2);
    /// giving it another symbol is a mistake, and that symbol is not shown.
    case destructive
  }

  private let title: String
  private let symbol: Symbol?
  private let role: Role
  private let action: () -> Void

  /// Only the answers of the Understanding Prompt have no symbol (6.24).
  init(_ title: String, symbol: Symbol?, role: Role = .normal, action: @escaping () -> Void) {
    self.title = title
    self.symbol = role == .destructive ? .trash : symbol
    self.role = role
    self.action = action
  }

  var body: some View {
    Button(role: role == .destructive ? .destructive : nil, action: action) {
      SymbolLabel(text: title, symbol: symbol, style: .headline, isCentered: true)
    }
    .buttonStyle(SecondaryButtonStyle(role: role))
  }
}

private struct SecondaryButtonStyle: ButtonStyle {
  let role: SecondaryButton.Role

  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    let isDestructive = role == .destructive
    let label: ColorToken = isDestructive ? .destructive : .primary
    let outline: ColorToken = isDestructive ? .destructive : .borderStrong
    let fill: ColorToken = configuration.isPressed ? .primaryTint : .surface
    configuration.label
      .foregroundStyle(Color(isEnabled ? label : .disabledText))
      .buttonSize()
      .controlSurface(
        fill: isEnabled ? fill : .disabledBg, edge: isEnabled ? outline : .border,
        edgeWidth: Size.outline)
  }
}
