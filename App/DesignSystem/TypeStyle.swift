import SwiftUI

/// The text styles of design-system 3.1. All scale with Dynamic Type, and none is smaller
/// than Body.
enum TypeStyle: CaseIterable {
  /// The Deadline Banner date only.
  case deadlineDate
  case title1
  case title2
  case title3
  case headline
  case body
  /// Body text that runs three lines or more (3.2).
  case paragraph

  var font: Font {
    switch self {
    case .deadlineDate: .largeTitle.bold()
    case .title1: .title.weight(.semibold)
    case .title2: .title2.bold()
    case .title3: .title3.weight(.semibold)
    case .headline: .headline
    case .body, .paragraph: .body
    }
  }
}

private struct TypeStyleModifier: ViewModifier {
  let style: TypeStyle
  /// 3 pt more between a paragraph's lines, growing with the text (3.2).
  @ScaledMetric(relativeTo: .body) private var extraLineSpacing: CGFloat = 3

  func body(content: Content) -> some View {
    content
      // Dates and phone numbers line up with the same digits in the quote (3.2).
      .font(style.font.monospacedDigit())
      .lineSpacing(style == .paragraph ? extraLineSpacing : 0)
  }
}

extension View {
  func typeStyle(_ style: TypeStyle) -> some View {
    modifier(TypeStyleModifier(style: style))
  }
}
