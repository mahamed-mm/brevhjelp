import SwiftUI

/// What a control or a tinted shape is drawn on: its fill, its edge and the focus ring.
private struct ControlSurface<Outline: InsettableShape>: ViewModifier {
  let shape: Outline
  let fill: ColorToken?
  let edge: ColorToken?
  let edgeWidth: CGFloat
  let ringOffset: CGFloat

  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.isFocused) private var isFocused

  func body(content: Content) -> some View {
    content
      .background { if let fill { shape.fill(Color(fill)) } }
      .overlay {
        if let edge {
          shape.strokeBorder(Color(edge), lineWidth: edgeWidth)
        } else if fill == .primaryTint && contrast == .increased {
          // 2.6.7: a tint is hard to see, so with Increase Contrast it gets an edge.
          shape.strokeBorder(Color(.primary), lineWidth: Size.edge)
        }
      }
      .overlay {
        if isFocused {
          shape.inset(by: -ringOffset).strokeBorder(Color(.focusRing), lineWidth: Size.ring)
        }
      }
      .contentShape(shape)
  }
}

extension View {
  /// `isInGroup`: the control fills a clipped group, so its focus ring is drawn inside it.
  func controlSurface(
    _ shape: some InsettableShape = RoundedRectangle(cornerRadius: Radius.control),
    fill: ColorToken?, edge: ColorToken? = nil, edgeWidth: CGFloat = Size.edge,
    isInGroup: Bool = false
  ) -> some View {
    modifier(
      ControlSurface(
        shape: shape, fill: fill, edge: edge, edgeWidth: edgeWidth,
        ringOffset: isInGroup ? 0 : Size.ringGap + Size.ring))
  }

  /// The size of a Primary and a Secondary Button (6.1, 6.2).
  func buttonSize() -> some View {
    padding(.vertical, Space.s4)
      .padding(.horizontal, Space.s5)
      .frame(maxWidth: .infinity, minHeight: Size.button)
  }
}

/// Words that are a button without looking like one: Quiet Link and the Close of a sheet.
struct QuietButtonStyle: ButtonStyle {
  /// At least this wide and this high.
  var minSide = Size.quietLink

  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityShowBorders) private var showsBorders

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(Color(configuration.isPressed ? .primaryPressed : .primary))
      .padding(Space.s2)
      .frame(minWidth: minSide, minHeight: minSide)
      .controlSurface(
        RoundedRectangle(cornerRadius: Radius.chip), fill: nil,
        edge: contrast == .increased || showsBorders ? .primary : nil)
  }
}
