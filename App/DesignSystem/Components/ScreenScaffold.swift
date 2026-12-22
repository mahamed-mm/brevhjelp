import SwiftUI

/// The frame of every screen: the top bar, the content that scrolls, and the buttons
/// (design-system 3.1, 4). The buttons stay in sight below the content; at accessibility sizes
/// they stand at the end of the scroll, where they hide nothing.
///
/// `back` is what the Back button and VoiceOver's two-finger scrub do. The swipe from the edge
/// goes back without calling it, so a screen must not do its cleaning up there. Where `back` is
/// nil there is no way back: no button, no swipe. Such a screen can give the scrub a meaning of
/// its own with `.accessibilityAction(.escape)` on the scaffold.
struct ScreenScaffold<Content: View, Buttons: View>: View {
  private let title: String?
  private let back: (() -> Void)?
  private let content: Content
  private let buttons: Buttons

  /// With neither a `title` nor `back` there is no top bar.
  init(
    title: String?, back: (() -> Void)?, @ViewBuilder content: () -> Content,
    @ViewBuilder buttons: () -> Buttons
  ) {
    self.title = title
    self.back = back
    self.content = content()
    self.buttons = buttons()
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(LocalizationController.self) private var localization

  var body: some View {
    page
      .background(Color(.bg))
      .background(BackSwipe(isAllowed: back != nil).accessibilityHidden(true))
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
            Button(action: back) { SymbolImage(symbol: .chevronBackward, style: .headline) }
              .accessibilityLabel(Text(verbatim: localization.text(.navBack)))
              .accessibilityAction(.escape, back)
          }
        }
      }
  }

  @ViewBuilder private var page: some View {
    // One element around everything, or the scrub does not reach the action from inside it.
    let page = scroll.accessibilityElement(children: .contain)
    if let back {
      page.accessibilityAction(.escape, back)
    } else {
      page
    }
  }

  private var scroll: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Space.blockGap) {
        content
        if hasButtons && !pinsButtons { buttonStack }
      }
      .frame(maxWidth: Size.paragraphMax, alignment: .leading)
      .padding(.horizontal, Space.screenMargin)
      .padding(.vertical, Space.topInset)
      .frame(maxWidth: .infinity)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if hasButtons && pinsButtons {
        buttonStack
          .frame(maxWidth: Size.paragraphMax)
          .padding(.horizontal, Space.screenMargin)
          .padding(.top, Space.s3)
          .padding(.bottom, Space.s4)
          .frame(maxWidth: .infinity)
          .background(Color(.bg))
      }
    }
  }

  private var buttonStack: some View {
    VStack(spacing: Space.buttonGap) { buttons }
  }

  private var hasButtons: Bool { Buttons.self != EmptyView.self }

  private var pinsButtons: Bool { !dynamicTypeSize.isAccessibilitySize }
}
