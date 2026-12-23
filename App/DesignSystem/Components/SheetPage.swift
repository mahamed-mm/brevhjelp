import SwiftUI

/// What a sheet of full height shows: one page that scrolls as a whole, with the margins of a
/// screen, on the sheet's own paper, under the system's grabber (design-system 6.19).
struct SheetPage<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      content
        .padding(.horizontal, Space.screenMargin)
        .padding(.vertical, Space.s6)
    }
    .presentationBackground(Color(.surfaceElevated))
    .presentationDragIndicator(.visible)
  }
}
