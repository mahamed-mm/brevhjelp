import SwiftUI

/// What went wrong, and at least two ways on (design-system 6.19). Never red, and never blaming
/// the reader.
///
/// Below AX1 it is a floating card. From AX1 it is only the content of one: the screen presents
/// it in a full-height sheet that scrolls, and gives it margins. Nothing scrolls inside it.
struct ErrorCard<Content: View, Buttons: View>: View {
  private let title: String
  private let titleKey: L10nKey
  private let symbol: Symbol
  private let message: [String]
  private let content: Content
  private let buttons: Buttons

  /// `title` is one sentence, and `titleKey` its copy key, by which UI tests find it. Each string
  /// of `message` is a paragraph under it. `content` stands between them and the buttons.
  init(
    title: String, titleKey: L10nKey, symbol: Symbol, message: [String],
    @ViewBuilder content: () -> Content, @ViewBuilder buttons: () -> Buttons
  ) {
    self.title = title
    self.titleKey = titleKey
    self.symbol = symbol
    self.message = message
    self.content = content()
    self.buttons = buttons()
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.colorScheme) private var colorScheme
  @AccessibilityFocusState private var isHeadingFocused: Bool

  var body: some View {
    let isCard = !dynamicTypeSize.isAccessibilitySize
    VStack(alignment: .leading, spacing: Space.s3) {
      SymbolLabel(text: title, symbol: symbol, style: .title2)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($isHeadingFocused)
        .identified(by: titleKey)
      ForEach(Array(message.enumerated()), id: \.offset) { _, line in
        Text(verbatim: line)
          .typeStyle(.paragraph)
          .foregroundStyle(Color(.textPrimary))
      }
      content
      VStack(alignment: .leading, spacing: Space.buttonGap) { buttons }
        .padding(.top, Space.s2)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(isCard ? Space.s5 : 0)
    .background { if isCard { paper } }
    .neverCut()
    // It comes in place of what VoiceOver was reading.
    .onAppear { isHeadingFocused = true }
  }

  private var paper: some View {
    RoundedRectangle(cornerRadius: Radius.card)
      .fill(Color(.surfaceElevated))
      .shadow(
        color: Color(.textPrimary).opacity(colorScheme == .light ? Elevation.opacity : 0),
        radius: Elevation.radius, y: Elevation.offset)
  }
}
