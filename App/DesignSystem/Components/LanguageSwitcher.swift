import SwiftUI

/// Changes the language of the explanation (design-system 6.12): three segments, or a row that
/// opens a sheet from AX1 and wherever a segment has no room for the longest name.
///
/// `selection` is the language of the summary and of the texts under "What the letter says". It is
/// not the app's language, and changes neither the app nor a quote nor the letter. The result
/// screen starts it at the app's language for each letter and never saves it.
struct LanguageSwitcher: View {
  @Binding var selection: AppLanguage

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var isSheetShown = false

  var body: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        row
      } else {
        ViewThatFits(in: .horizontal) {
          segments
          row
        }
      }
    }
    .neverCut()
    .sheet(isPresented: $isSheetShown) {
      LanguageSheet(selection: selection, onSelect: select) { isSheetShown = false }
    }
  }

  private var label: String { localization.text(.resultLangHeader) }

  private func select(_ language: AppLanguage) {
    guard language != selection else { return }
    selection = language
    AccessibilityNotification.Announcement(Self.announcement(of: language, in: localization))
      .post()
  }

  /// "Language of the explanation, Norsk". An announcement is not on the screen and gets no
  /// language from it, so each part has its own.
  static func announcement(
    of language: AppLanguage, in localization: LocalizationController
  ) -> NSAttributedString {
    func part(_ words: String, _ language: AppLanguage) -> NSAttributedString {
      NSAttributedString(
        string: words,
        attributes: [
          .accessibilitySpeechLanguage: language.rawValue,
          // The sheet that closes would otherwise interrupt it.
          .accessibilitySpeechAnnouncementPriority: UIAccessibilityPriority.high,
        ])
    }
    let words = NSMutableAttributedString()
    words.append(part(localization.text(.resultLangHeader) + ", ", localization.language))
    words.append(part(localization.text(language.nameInSwitcher), language))
    return words
  }

  private func name(_ language: AppLanguage) -> String {
    localization.text(language.nameInSwitcher)
  }

  private func spokenName(_ language: AppLanguage) -> Text {
    var spoken = AttributedString(name(language))
    spoken.languageIdentifier = language.rawValue
    return Text(spoken)
  }

  // MARK: Segments

  private var segments: some View {
    let shape = RoundedRectangle(cornerRadius: Radius.control)
    return VStack(alignment: .leading, spacing: Space.s2) {
      Text(verbatim: label)
        .typeStyle(.body)
        .foregroundStyle(Color(.textSecondary))
        // The names decide the form, not how long this is: it can wrap.
        .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
        .identified(by: .resultLangHeader)
      EqualColumns(spacing: 0) {
        ForEach(AppLanguage.allCases, id: \.self) { segment($0) }
      }
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.borderStrong), lineWidth: Size.edge) }
      .accessibilityElement(children: .contain)
      .accessibilityLabel(Text(verbatim: label))
    }
  }

  private func segment(_ language: AppLanguage) -> some View {
    let isSelected = language == selection
    let marked = SymbolLabel(
      text: name(language), symbol: .checkmark, style: .headline, isCentered: true, gap: Space.s1)
    return Button {
      select(language)
    } label: {
      if isSelected {
        marked
      } else {
        // With room for the mark, so that the form is the same whatever is selected.
        marked.hidden().overlay { Text(verbatim: name(language)).typeStyle(.headline) }
      }
    }
    .buttonStyle(SegmentStyle(isSelected: isSelected))
    .accessibilityLabel(spokenName(language))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .identified(by: language.nameInSwitcher)
  }

  // MARK: Row

  private var row: some View {
    SettingsGroup {
      SettingsRow(
        label, value: name(selection), line: nil, symbol: .characterBubble, style: .normal
      ) {
        isSheetShown = true
      }
      .accessibilityValue(spokenName(selection))
      .identified(by: .resultLangHeader)
    }
  }
}

/// The three languages, each in itself. A choice closes it.
struct LanguageSheet: View {
  let selection: AppLanguage
  let onSelect: (AppLanguage) -> Void
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    let label = localization.text(.resultLangHeader)
    ScrollView {
      VStack(alignment: .leading, spacing: Space.blockGap) {
        SheetHeader(label, closeTitle: localization.text(.sheetClose), onClose: onClose)
        VStack(spacing: Space.s3) {
          ForEach(AppLanguage.allCases, id: \.self) { language in
            OptionRow(
              localization.text(language.nameInSwitcher), languageTag: language.rawValue,
              state: language == selection ? .selected : .unselected
            ) {
              onSelect(language)
              onClose()
            }
            .identified(by: language.nameInSwitcher)
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: label))
      }
      .padding(.horizontal, Space.screenMargin)
      .padding(.vertical, Space.s6)
    }
    .presentationBackground(Color(.surfaceElevated))
    .presentationDragIndicator(.visible)
  }
}

extension AppLanguage {
  /// Its name in itself, as a choice for the explanation.
  fileprivate var nameInSwitcher: L10nKey {
    switch self {
    case .so: .resultLangSo
    case .nb: .resultLangNb
    case .en: .resultLangEn
    }
  }
}

private struct SegmentStyle: ButtonStyle {
  let isSelected: Bool

  func makeBody(configuration: Configuration) -> some View {
    let fill: ColorToken = configuration.isPressed ? .primaryTint : .surface
    configuration.label
      .foregroundStyle(Color(isSelected ? .onPrimary : .primary))
      .padding(.vertical, Space.s2)
      .padding(.horizontal, Space.s1)
      .frame(maxWidth: .infinity, minHeight: Size.segment)
      .controlSurface(Rectangle(), fill: isSelected ? .primary : fill, isInGroup: true)
      // Between two segments. The first one's is under the edge of the group.
      .overlay(alignment: .leading) { Color(.borderStrong).frame(width: Size.edge) }
  }
}
