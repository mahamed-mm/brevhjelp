import SwiftUI

/// The title of a sheet and its Close (design-system 3.1, 4.3). At accessibility sizes Close has
/// a line of its own above the title; VoiceOver reads the title first at every size.
struct SheetHeader: View {
  private let title: String
  private let languageTag: String?
  private let titleKey: L10nKey
  private let closeTitle: String
  private let closeKey: L10nKey
  private let onClose: () -> Void

  /// `languageTag` is the language the title is in, as "nb", when that is not the app's.
  /// `titleKey` and `closeKey` are the copy keys of the two texts, by which UI tests find them.
  init(
    _ title: String, languageTag: String? = nil, titleKey: L10nKey, closeTitle: String,
    closeKey: L10nKey, onClose: @escaping () -> Void
  ) {
    self.title = title
    self.languageTag = languageTag
    self.titleKey = titleKey
    self.closeTitle = closeTitle
    self.closeKey = closeKey
    self.onClose = onClose
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .trailing, spacing: Space.s2) {
          close
          heading
        }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
          heading
          close
        }
      }
    }
    .accessibilityElement(children: .contain)
  }

  private var heading: some View {
    Text(spokenTitle)
      .typeStyle(.title2)
      .foregroundStyle(Color(.textPrimary))
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityAddTraits(.isHeader)
      .identified(by: titleKey)
      .accessibilitySortPriority(1)
  }

  private var spokenTitle: AttributedString {
    var spoken = AttributedString(title)
    spoken.languageIdentifier = languageTag
    return spoken
  }

  private var close: some View {
    Button(action: onClose) {
      SymbolLabel(text: closeTitle, symbol: .xmark, style: .headline, gap: Space.s1)
    }
    .buttonStyle(QuietButtonStyle(minSide: Size.closeControlLaidOut))
    .identified(by: closeKey)
  }
}
