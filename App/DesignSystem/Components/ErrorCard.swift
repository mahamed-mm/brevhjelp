import SwiftUI

/// What went wrong, and at least two ways on (design-system 6.19). Never red, and never blaming
/// the reader.
///
/// It chooses its own form. In a page that scrolls it is a card in its place. Over a screen, with
/// `errorCard(isShown:card:)`, the card floats while all of it fits. Where it does not, and always
/// from AX1, it is a sheet of full height that scrolls. The form follows the text size while the
/// card is shown.
struct ErrorCard<Content: View, Buttons: View>: View {
  /// What both forms show, without their paper. Tests and pictures use it, because neither can
  /// draw a sheet that is presented.
  let parts: ErrorCardParts<Content, Buttons>
  private let lock: Int?
  private let onSwipeAway: () -> Void
  fileprivate var isOverAScreen = false

  /// `title` is one sentence, and `titleKey` its copy key, by which UI tests find it. Each string
  /// of `message` is a paragraph under it. `content` stands between them and the buttons.
  ///
  /// With a `lock` the sheet takes no taps in its first half second, nor after `lock` has changed
  /// (`tapLock`). The lock of the screen under it does not reach it. A card in a page has the lock
  /// of that screen. A cover has none, so who shows a card there locks that form too
  /// (`UnreadableView`).
  ///
  /// `onSwipeAway` is called once when the reader swipes the sheet away. It must lead to the same
  /// place as the card's own way back, because the card is gone then. No button calls it.
  init(
    title: String, titleKey: L10nKey, symbol: Symbol, message: [String], lock: Int? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder buttons: () -> Buttons,
    onSwipeAway: @escaping () -> Void
  ) {
    parts = ErrorCardParts(
      title: title, titleKey: titleKey, symbol: symbol, message: message, content: content(),
      buttons: buttons())
    self.lock = lock
    self.onSwipeAway = onSwipeAway
  }

  @Environment(\.self) private var environment

  var body: some View {
    if isOverAScreen {
      GeometryReader { room in
        if fits(in: room.size) {
          card
            .padding(Space.screenMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Color(.scrim).ignoresSafeArea() }
        } else {
          sheet
        }
      }
    } else if canBeCard {
      card
    } else {
      sheet
    }
  }

  private var canBeCard: Bool { !environment.dynamicTypeSize.isAccessibilitySize }

  /// Whether the card and the margin around it fit. The card that is measured is on no screen: it
  /// does not appear, draws nothing and is never read. `ViewThatFits` would keep the card it has
  /// passed over, and VoiceOver would read it; `ImageRenderer` would let it appear.
  private func fits(in room: CGSize) -> Bool {
    guard canBeCard else { return false }
    let measured = UIHostingController(
      rootView: card.padding(Space.screenMargin).environment(\.self, environment))
    let endless = CGSize(width: room.width, height: .greatestFiniteMagnitude)
    return measured.sizeThatFits(in: endless).height <= room.height
  }

  private var card: some View {
    parts
      .padding(Space.s5)
      .background {
        RoundedRectangle(cornerRadius: Radius.card)
          .fill(Color(.surfaceElevated))
          .shadow(
            color: Color(.textPrimary)
              .opacity(environment.colorScheme == .light ? Elevation.opacity : 0),
            radius: Elevation.radius, y: Elevation.offset)
      }
  }

  private var sheet: some View {
    SheetHolder(lock: lock, onSwipeAway: onSwipeAway) { parts }
  }
}

extension View {
  /// Shows an Error Card over this screen. Nothing on the screen can be touched, or read by
  /// VoiceOver, until `isShown` is false again.
  ///
  /// The card has the room that this view is given, so a screen that goes under the system's bars
  /// ignores the safe area itself, before this modifier.
  func errorCard<Content: View, Buttons: View>(
    isShown: Bool, card: () -> ErrorCard<Content, Buttons>
  ) -> some View {
    ZStack {
      allowsHitTesting(!isShown).accessibilityHidden(isShown)
      if isShown { card().overAScreen }
    }
  }
}

extension ErrorCard {
  fileprivate var overAScreen: Self {
    var card = self
    card.isOverAScreen = true
    return card
  }
}

/// The heading, what happened, `content`, and the buttons. VoiceOver goes to the heading, because
/// this comes in place of what it was reading.
struct ErrorCardParts<Content: View, Buttons: View>: View {
  let title: String
  let titleKey: L10nKey
  let symbol: Symbol
  let message: [String]
  let content: Content
  let buttons: Buttons

  @AccessibilityFocusState private var isHeadingFocused: Bool

  var body: some View {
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
    .neverCut()
    .onAppear { isHeadingFocused = true }
  }
}

/// Takes no room and holds up a sheet for as long as it is there itself.
private struct SheetHolder<Page: View>: View {
  let lock: Int?
  let onSwipeAway: () -> Void
  @ViewBuilder let page: Page

  /// Only the system sets it to false, when the reader swipes the sheet away. A sheet whose holder
  /// goes away closes without that.
  @State private var isPresented = true

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .sheet(isPresented: $isPresented) {
        SheetPage { page }.tapLock(on: lock, lockedAtFirst: lock != nil)
      }
      .onChange(of: isPresented) { onSwipeAway() }
  }
}
