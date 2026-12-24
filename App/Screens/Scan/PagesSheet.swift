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
    spoken(l10n.text(.ocrReading), in: l10n)
  }

  static func spoken(_ words: String, in l10n: LocalizationController) -> NSAttributedString {
    NSAttributedString(
      string: words, attributes: [.accessibilitySpeechLanguage: l10n.language.rawValue])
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

  /// `choice` is for tests, which tap a page and a button in one turn.
  init(
    model: AppModel, session: ScanSession, choice: PageChoice = PageChoice(),
    onAdd: @escaping () -> Void
  ) {
    _choice = State(initialValue: choice)
    self.model = model
    self.session = session
    self.onAdd = onAdd
    count = session.pages.count
    isReading = session.step != .pages
  }

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.tellVoiceOver) private var tellVoiceOver
  @State private var choice: PageChoice
  @State private var photosHeight: CGFloat = 0

  var body: some View {
    VStack(alignment: .leading, spacing: Space.blockGap) {
      // Cancel stays, and works, while the pages are read.
      SheetHeader(
        l10n.text(.multipageQuestion), titleKey: .multipageQuestion,
        closeTitle: l10n.text(.pageactionsCancel), closeKey: .pageactionsCancel,
        onClose: { leave(by: model.endSession) })
      line(.multipageCount, l10n.text(.multipageCount, count), .textPrimary)
      photos
        .disabled(isReading)
        .modifier(PageActions(choice: choice, onRetake: retake, onRemove: remove))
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
        ThumbnailStrip(pages: pages) { choice.open($0) }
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
    PagePromptButtons(
      pages: count, isReading: isReading,
      onDone: { leave { Task { await session.read() } } },
      onAdd: { leave(by: onAdd) },
      onStartOver: { leave(by: session.startOver) },
      onRetake: { leave { retake(1) } })
  }

  /// Every button of the sheet leads away from the pages, and no dialog may open after that.
  private func leave(by way: () -> Void) {
    choice.end()
    way()
  }

  private func retake(_ page: Int) { model.retake(page: page) }

  /// The count on the screen changes and nothing else tells of it. With no page left the scanner
  /// opens instead.
  private func remove(_ page: Int) {
    session.remove(page: page)
    let left = session.pages.count
    guard left > 0 else { return }
    let words = PagesSheet.spoken(l10n.text(.multipageCount, left), in: l10n)
    tellVoiceOver(.announcement(words))
  }
}

/// The buttons under the pages. They take no tap at first: they come under the finger that saved
/// the photos, and "Start over" asks nothing (ruling P198). Cancel is not one of them and works at
/// any time.
struct PagePromptButtons: View {
  let pages: Int
  let isReading: Bool
  let onDone: () -> Void
  let onAdd: () -> Void
  let onStartOver: () -> Void
  let onRetake: () -> Void

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    VStack(spacing: Space.buttonGap) {
      PrimaryButton(
        l10n.text(.multipageDone), symbol: .checkmarkCircle, isEnabled: !isReading, action: onDone
      )
      .identified(by: .multipageDone)
      SecondaryButton(l10n.text(.multipageAdd), symbol: .docBadgePlus, action: onAdd)
        .identified(by: .multipageAdd)
      // One page is taken again in its place. More of them start from nothing.
      if pages > 1 {
        SecondaryButton(
          l10n.text(.multipageStartOver), symbol: .arrowCounterclockwise, action: onStartOver
        )
        .identified(by: .multipageStartOver)
      } else {
        SecondaryButton(
          l10n.text(.multipageRetake), symbol: .arrowCounterclockwise, action: onRetake
        )
        .identified(by: .multipageRetake)
      }
    }
    .tapLock(on: true, lockedAtFirst: true)
  }
}

/// The page whose dialog is open.
///
/// There are two dialogs, which take turns. SwiftUI tells that a dialog has closed when it is gone
/// from the screen already, and once more later. If one dialog had to open again in between, that
/// late word would close it, or SwiftUI would not see that it had been closed, and it would never
/// open again.
///
/// It is not final because a test listens to `close`.
@MainActor @Observable class PageChoice {
  private(set) var page: Int?
  /// 0 or 1: the dialog that is open, or was the last to be.
  private(set) var dialog = 1
  /// The page that was tapped while a dialog was still going away.
  @ObservationIgnored private var waiting: Int?
  /// When the open dialog was opened.
  @ObservationIgnored private var opened = ContinuousClock.now

  /// The wait before the same dialog opens once more.
  @ObservationIgnored private var again: Task<Void, Never>?

  /// The finger that opened the dialog may still be tapping.
  var hasJustOpened: Bool { opened.duration(to: .now) < .seconds(1) }

  /// The dialog of this page once more, when the one that is going has had half a second, as with
  /// `DeletionQuestion`: the system can drop a dialog that is opened while another still goes.
  func askAgain(_ page: Int) {
    again = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(500))
      if !Task.isCancelled { self?.open(page) }
    }
  }

  func open(_ page: Int) {
    again?.cancel()
    if self.page == nil {
      dialog = 1 - dialog
      self.page = page
      opened = .now
    } else {
      waiting = page
    }
  }

  func close(_ dialog: Int) {
    guard dialog == self.dialog else { return }
    page = nil
    if let next = waiting {
      waiting = nil
      open(next)
    }
  }

  /// Something is done to a page. What was tapped before that may have another number now.
  func forgetWaiting() {
    again?.cancel()
    waiting = nil
  }

  /// The pages are left: nothing is open, and nothing will be.
  func end() {
    again?.cancel()
    waiting = nil
    page = nil
  }
}

/// What can be done to one page of the strip.
struct PageActions: ViewModifier {
  let choice: PageChoice
  let onRetake: (Int) -> Void
  let onRemove: (Int) -> Void

  func body(content: Content) -> some View {
    content
      .modifier(PageDialog(number: 0, actions: self))
      .modifier(PageDialog(number: 1, actions: self))
  }
}

/// The system's dialog for one page. Its Cancel closes the dialog and nothing else.
private struct PageDialog: ViewModifier {
  let number: Int
  let actions: PageActions

  @Environment(LocalizationController.self) private var l10n

  private var page: Int? {
    actions.choice.dialog == number ? actions.choice.page : nil
  }

  func body(content: Content) -> some View {
    let choice = actions.choice
    let page = page
    content.confirmationDialog(
      Text(verbatim: page.map { l10n.text(.pageMarker, String($0)) } ?? ""),
      isPresented: Binding {
        self.page != nil
      } set: {
        if !$0 { choice.close(number) }
      },
      titleVisibility: .visible, presenting: page
    ) { page in
      Button(role: nil) {
        choice.forgetWaiting()
        actions.onRetake(page)
      } label: {
        Text(verbatim: l10n.text(.pageactionsRetake))
      }
      .identified(by: .pageactionsRetake)
      Button(role: .destructive) {
        choice.forgetWaiting()
        // It removes without asking, so an early press asks again (P198).
        if choice.hasJustOpened { choice.askAgain(page) } else { actions.onRemove(page) }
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
