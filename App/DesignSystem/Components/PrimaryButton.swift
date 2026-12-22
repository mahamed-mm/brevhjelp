import SwiftUI

/// The one filled button of a screen (design-system 6.1).
struct PrimaryButton: View {
  private let title: String
  private let symbol: Symbol
  private let isEnabled: Bool
  private let action: () -> Void

  init(_ title: String, symbol: Symbol, isEnabled: Bool = true, action: @escaping () -> Void) {
    self.title = title
    self.symbol = symbol
    self.isEnabled = isEnabled
    self.action = action
  }

  var body: some View {
    Button(action: action) {
      SymbolLabel(text: title, symbol: symbol, style: .headline, isCentered: true)
    }
    .buttonStyle(PrimaryButtonStyle())
    .disabled(!isEnabled)
  }
}

private struct PrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    let fill: ColorToken = configuration.isPressed ? .primaryPressed : .primary
    configuration.label
      .foregroundStyle(Color(isEnabled ? .onPrimary : .disabledText))
      .buttonSize()
      .controlSurface(fill: isEnabled ? fill : .disabledBg)
  }
}
