import SwiftUI

/// The letter's text in a sheet of full height, one page at a time (screens.md 2.6, design-system
/// 6.14). Below the text of a letter in work stands the photo of the same page.
///
/// The photo and the text on Text Review can show an ID number. They are only drawn, never kept
/// here or written, and the app's privacy cover is above every sheet.
struct FullTextView: View {
  /// nil when the letter has ended: the sheet is blank at once, and closes.
  let text: FullText?
  let onClose: () -> Void

  @State private var number = 1

  var body: some View {
    if let text {
      SheetPage { FullTextPage(text: text, number: $number, onClose: onClose) }
    } else {
      // Closing it only when this is on the screen keeps the text from sliding out with the sheet.
      Color(.surfaceElevated).ignoresSafeArea().onAppear(perform: onClose)
    }
  }
}

/// What scrolls in the sheet.
struct FullTextPage: View {
  let text: FullText
  @Binding var number: Int
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    let pages = text.pages
    let number = min(number, pages.count)
    VStack(alignment: .leading, spacing: Space.blockGap) {
      SheetHeader(
        localization.text(.fulltextHeading, String(number), String(pages.count)),
        titleKey: .fulltextHeading, closeTitle: localization.text(.fulltextClose),
        closeKey: .fulltextClose, onClose: onClose)
      if pages.count > 1 { switcher(current: number, total: pages.count) }
      LetterText(
        text: pages[number - 1], chipLabel: localization.text(.redactChip),
        pageLabel: { marker($0) })
      if let image = text.photo(ofPage: number) { photo(image, ofPage: number) }
    }
  }

  private func marker(_ page: Int) -> String { localization.text(.pageMarker, String(page)) }

  /// VoiceOver stays on the row that was tapped, and hears that it is selected.
  private func switcher(current: Int, total: Int) -> some View {
    VStack(spacing: Space.s3) {
      ForEach(1...total, id: \.self) { page in
        OptionRow(
          marker(page), languageTag: nil, state: page == current ? .selected : .unselected
        ) {
          number = page
        }
        .identified(by: .pageMarker)
      }
    }
    .accessibilityElement(children: .contain)
  }

  /// VoiceOver gets the number of the page and no description of what is on it.
  private func photo(_ image: CGImage, ofPage page: Int) -> some View {
    let shape = RoundedRectangle(cornerRadius: Radius.card)
    let label = localization.text(.fulltextPhotoA11y, String(page))
    return Image(image, scale: 1, label: Text(verbatim: label))
      .resizable()
      .interpolation(.high)
      .scaledToFit()
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.borderStrong), lineWidth: Size.edge) }
      .accessibilityIgnoresInvertColors()
  }
}

extension View {
  /// Opens the letter's text over this view. Put it on a view that stays when the letter ends,
  /// not inside an `if let` of the letter: the sheet can only become blank while its owner is there.
  func fullTextSheet(isShown: Binding<Bool>, text: FullText?) -> some View {
    sheet(isPresented: isShown) {
      FullTextView(text: text) { isShown.wrappedValue = false }
    }
  }
}
