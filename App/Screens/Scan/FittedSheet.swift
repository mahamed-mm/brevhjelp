import SwiftUI

/// A sheet that is as high as what is in it. Where that is more than the screen has room for, it is
/// a sheet of full height that scrolls.
struct FittedSheet<Content: View>: View {
  @ViewBuilder let content: Content

  @State private var height: CGFloat = 0

  var body: some View {
    SheetPage {
      content.onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        height = $0
      }
    }
    // The space that `SheetPage` has above and below the content.
    .presentationDetents([.height(height + Space.s6 + Space.s6)])
  }
}
