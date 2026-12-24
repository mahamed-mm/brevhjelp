import SwiftUI

/// The frame of every screen: the top bar, the content that scrolls, and the buttons
/// (design-system 3.1, 4). The buttons stay in sight below the content; at accessibility sizes
/// they stand at the end of the scroll, where they hide nothing. The top bar and the ways back need
/// a `NavigationStack` around it.
///
/// `back` is what the Back button and VoiceOver's two-finger scrub do. The swipe from the edge
/// goes back without calling it, so a screen must not do its cleaning up there. Where `back` is
/// nil there is no way back: no button, no swipe.
///
/// `escape` gives the scrub a meaning of its own, as Stop on Processing (6.18). It wins over `back`,
/// and brings no button and no swipe.
///
/// The first page of a sheet has nothing to go back to. Dragging the sheet down closes it without
/// calling either, and where both are nil the scrub closes it too.
struct ScreenScaffold<Content: View, Buttons: View>: View {
  private let title: String?
  private let back: (() -> Void)?
  private let escape: (() -> Void)?
  private let content: Content
  private let buttons: Buttons

  /// With neither a `title` nor `back` there is no top bar.
  init(
    title: String?, back: (() -> Void)?, escape: (() -> Void)? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder buttons: () -> Buttons
  ) {
    self.title = title
    self.back = back
    self.escape = escape
    self.content = content()
    self.buttons = buttons()
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(LocalizationController.self) private var localization
  @Environment(\.flashesScrollIndicators) private var flashesScrollIndicators

  var body: some View {
    scroll
      .background(Color(.bg))
      .background(
        BackGestures(allowsSwipe: back != nil, escape: escape ?? back).accessibilityHidden(true)
      )
      .navigationTitle(Text(verbatim: title ?? ""))
      .toolbarTitleDisplayMode(.inline)
      // The title stands beside the back button, not in the middle.
      .toolbarRole(.editor)
      .toolbar(title == nil && back == nil ? .hidden : .automatic, for: .navigationBar)
      // The system's button speaks the phone's language, not the app's.
      .navigationBarBackButtonHidden()
      .toolbar {
        if let back {
          ToolbarItem(placement: .topBarLeading) {
            Button(action: back) {
              SymbolImage(symbol: .chevronBackward, style: .headline)
                .frame(minWidth: Size.backControl, minHeight: Size.backControl)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(verbatim: localization.text(.navBack)))
          }
        }
      }
  }

  private var scroll: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: Space.blockGap) { content }
        if !pinsButtons { ButtonStack(top: Space.blockGap, bottom: 0) { buttons } }
      }
      .frame(maxWidth: Size.paragraphMax, alignment: .leading)
      .padding(.horizontal, Space.screenMargin)
      .padding(.vertical, Space.topInset)
      .frame(maxWidth: .infinity)
    }
    // P184: someone new to apps may not know that a page goes on.
    .scrollIndicatorsFlash(onAppear: flashesScrollIndicators)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if pinsButtons {
        ButtonStack(top: Space.s3, bottom: Space.s4) { buttons }
          .frame(maxWidth: Size.paragraphMax)
          .padding(.horizontal, Space.screenMargin)
          .frame(maxWidth: .infinity)
          .background {
            // Down to the edge of the screen, but not when there is no button above it.
            GeometryReader { strip in
              if strip.size.height > 0 { Color(.bg).ignoresSafeArea() }
            }
          }
      }
    }
  }

  private var pinsButtons: Bool { !dynamicTypeSize.isAccessibilitySize }
}

extension EnvironmentValues {
  /// Off in the recorded pictures, where a bar in the middle of its flash would differ from run
  /// to run.
  @Entry var flashesScrollIndicators = true
}

/// The buttons under each other with room above and below them, or nothing at all when there are
/// none, as with an `if` that shows nothing.
private struct ButtonStack: Layout {
  let top: CGFloat
  let bottom: CGFloat

  private let stack = AnyLayout(VStackLayout(spacing: Space.buttonGap))

  func makeCache(subviews: Subviews) -> AnyLayout.Cache {
    stack.makeCache(subviews: subviews)
  }

  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout AnyLayout.Cache
  ) -> CGSize {
    guard !subviews.isEmpty else { return .zero }
    var size = stack.sizeThatFits(
      proposal: ProposedViewSize(width: proposal.width, height: nil), subviews: subviews,
      cache: &cache)
    size.height += top + bottom
    return size
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
    cache: inout AnyLayout.Cache
  ) {
    let inner = CGRect(
      x: bounds.minX, y: bounds.minY + top, width: bounds.width,
      height: bounds.height - top - bottom)
    stack.placeSubviews(
      in: inner, proposal: ProposedViewSize(inner.size), subviews: subviews, cache: &cache)
  }
}
