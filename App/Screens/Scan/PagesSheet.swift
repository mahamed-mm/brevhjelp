import Capture
import DocumentText
import LetterPipeline
import SwiftUI

/// "Does the letter have more pages?" with the photos so far (screens.md 2.5), and the wait for
/// their text. It has no way out but its buttons: swiped away, it would leave an empty screen.
struct PagesSheet: View {
  let prompt: PagesPrompt

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.tellVoiceOver) private var tellVoiceOver

  var body: some View {
    FittedSheet { prompt }
      .interactiveDismissDisabled()
      // VoiceOver's two-finger scrub. On iOS 27 the line above stops it as well; no older system
      // was there to try.
      .accessibilityAction(.escape) {}
      .onChange(of: prompt.isReading) {
        guard prompt.isReading else { return }
        tellVoiceOver(.announcement(Self.readingWords(in: l10n)))
      }
  }

  /// The button that was tapped can no longer be used, and nothing else would tell why.
  /// An announcement is not on the screen and gets no language from it.
  static func readingWords(in l10n: LocalizationController) -> NSAttributedString {
    NSAttributedString(
      string: l10n.text(.ocrReading),
      attributes: [.accessibilitySpeechLanguage: l10n.language.rawValue])
  }
}

/// What the sheet shows.
///
/// A photo can show an ID number. It is only drawn here, and always read from `ScanSession`: the
/// sheet slides for up to half a second after the letter has ended, and no photo may be on it then.
/// The number of pages it keeps, or it would count none while it slides.
struct PagesPrompt: View {
  private let model: AppModel
  private let session: ScanSession
  private let count: Int
  let isReading: Bool
  private let onAdd: () -> Void

  init(model: AppModel, session: ScanSession, onAdd: @escaping () -> Void) {
    self.model = model
    self.session = session
    self.onAdd = onAdd
    count = session.pages.count
    isReading = session.step != .pages
  }

  @Environment(LocalizationController.self) private var l10n
  /// The number of the page that was tapped.
  @State private var chosenPage: Int?
  @State private var photosHeight: CGFloat = 0

  var body: some View {
    VStack(alignment: .leading, spacing: Space.blockGap) {
      // Cancel stays, and works, while the pages are read.
      SheetHeader(
        l10n.text(.multipageQuestion), titleKey: .multipageQuestion,
        closeTitle: l10n.text(.pageactionsCancel), closeKey: .pageactionsCancel,
        onClose: model.endSession)
      line(.multipageCount, l10n.text(.multipageCount, count), .textPrimary)
      photos
        .disabled(isReading)
        .modifier(PageActions(page: $chosenPage, onRetake: retake, onRemove: session.remove))
      line(.multipageInstruction, l10n.text(.multipageInstruction), .textSecondary)
      if count > PageLimits.softCap {
        line(.multipageSoftcap, l10n.text(.multipageSoftcap), .textPrimary)
      }
      if isReading { ReadingProgress() }
      buttons.disabled(isReading)
    }
  }

  /// Gone at once when the letter is, whatever else is animated. Their room stays, so that nothing
  /// jumps on the sheet while it slides.
  private var photos: some View {
    let pages = session.pages
    return VStack(spacing: 0) {
      if !pages.isEmpty {
        ThumbnailStrip(pages: pages) { chosenPage = $0 }
          .onGeometryChange(for: CGFloat.self) {
            $0.size.height
          } action: {
            photosHeight = $0
          }
      }
    }
    .frame(minHeight: pages.isEmpty ? photosHeight : nil)
    .transaction(value: pages.isEmpty) { $0.animation = nil }
  }

  private func line(_ key: L10nKey, _ text: String, _ color: ColorToken) -> some View {
    Text(verbatim: text)
      .typeStyle(.paragraph)
      .foregroundStyle(Color(color))
      .frame(maxWidth: .infinity, alignment: .leading)
      .neverCut()
      .identified(by: key)
  }

  private var buttons: some View {
    VStack(spacing: Space.buttonGap) {
      PrimaryButton(l10n.text(.multipageDone), symbol: .checkmarkCircle, isEnabled: !isReading) {
        Task { await session.read() }
      }
      .identified(by: .multipageDone)
      SecondaryButton(l10n.text(.multipageAdd), symbol: .docBadgePlus, action: onAdd)
        .identified(by: .multipageAdd)
      // One page is taken again in its place. More of them start from nothing.
      if count > 1 {
        SecondaryButton(
          l10n.text(.multipageStartOver), symbol: .arrowCounterclockwise, action: session.startOver
        )
        .identified(by: .multipageStartOver)
      } else {
        SecondaryButton(l10n.text(.multipageRetake), symbol: .arrowCounterclockwise) { retake(1) }
          .identified(by: .multipageRetake)
      }
    }
  }

  private func retake(_ page: Int) { model.retake(page: page) }
}

/// The system's dialog for one page. Its Cancel closes the dialog and nothing else.
private struct PageActions: ViewModifier {
  @Binding var page: Int?
  let onRetake: (Int) -> Void
  let onRemove: (Int) -> Void

  @Environment(LocalizationController.self) private var l10n

  func body(content: Content) -> some View {
    content.confirmationDialog(
      Text(verbatim: page.map { l10n.text(.pageMarker, String($0)) } ?? ""),
      isPresented: Binding {
        page != nil
      } set: {
        if !$0 { page = nil }
      },
      titleVisibility: .visible, presenting: page
    ) { page in
      Button(role: nil) {
        onRetake(page)
      } label: {
        Text(verbatim: l10n.text(.pageactionsRetake))
      }
      .identified(by: .pageactionsRetake)
      Button(role: .destructive) {
        onRemove(page)
      } label: {
        Text(verbatim: l10n.text(.pageactionsRemove))
      }
      .identified(by: .pageactionsRemove)
      Button(role: .cancel) {
      } label: {
        Text(verbatim: l10n.text(.pageactionsCancel))
      }
    }
  }
}
