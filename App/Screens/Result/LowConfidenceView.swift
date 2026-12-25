import LetterPipeline
import LetterSchema
import PrivacyUI
import SwiftUI

/// The result of a letter in work that the app is not sure of (screens.md 2.10). What it shows is
/// `LowConfidencePage`; this is what it reads from the model and tells it.
struct LowConfidenceView: View {
  let model: AppModel

  /// Another language than the app's, for the explanation of this letter only.
  @State private var language: AppLanguage?
  @State private var isTextShown = false
  @State private var deleteQuestion = DeletionQuestion()

  var body: some View {
    // Around the page, so that it is still there to go blank when the letter ends.
    page.fullTextSheet(isShown: $isTextShown, of: model.session)
      .deletesResult(of: model, deleteQuestion)
  }

  @ViewBuilder private var page: some View {
    // The letter is gone before the screen is: it still slides out.
    if let session = model.session, let result = session.result, result.variant != .result,
      let letter = session.letter
    {
      LowConfidencePage(
        content: .make(
          result, explanationLanguage: language ?? model.l10n.language, l10n: model.l10n),
        letterText: letter.text.value, savedOn: model.savedRow?.savedAt,
        isNothingSaved: !model.history.isOn && model.savedID == nil,
        language: Binding(
          get: { language ?? model.l10n.language },
          set: {
            language = $0
            model.explanationSwitched(to: $0)
          }),
        isAISheetDue: !model.settings.aiSheetSeen,
        onAISheetClosed: { model.settings.aiSheetSeen = true },
        onLetterText: {
          model.letterTextOpened()
          isTextShown = true
        },
        onContact: model.contactTapped,
        onScanAgain: {
          // Pressed together with "Delete this": the scanner cannot come while the alert does.
          if !deleteQuestion.isAsked { leave(session, by: model.scanAgain) }
        },
        onDone: { leave(session, by: model.endSession) },
        onDelete: model.savedID.map { id in { deleteQuestion.ask(aboutResult: id, of: model) } })
    } else {
      Color(.bg)
    }
  }

  /// Two fingers can press both buttons at once. The second must not end the scan that the first
  /// has begun.
  private func leave(_ session: ScanSession, by way: () -> Void) {
    if model.session === session { way() }
  }
}

/// A result the app is not sure of, of the letter in work or of a saved one, from the disclosure
/// to the letter's text.
struct LowConfidencePage: View {
  let content: LowConfidenceContent
  /// Without ID numbers.
  let letterText: String
  /// While the letter is saved.
  var savedOn: Date?
  /// History is off and this letter is not saved, so Done ends it for good.
  var isNothingSaved = false
  /// Of the explanation, not of the app. Variant A has none.
  @Binding var language: AppLanguage
  let isAISheetDue: Bool
  let onAISheetClosed: () -> Void
  let onLetterText: () -> Void
  /// For each tap on the number or a website, also in the sender picker.
  let onContact: () -> Void
  /// nil for a saved letter: it is not scanned again, and there is no such button.
  let onScanAgain: (() -> Void)?
  let onDone: () -> Void
  /// "Delete this". nil while the letter is not saved: then there is no such button.
  var onDelete: (() -> Void)?
  /// For a saved letter. nil for the letter in work: no way back but its buttons, as on a sure
  /// result.
  var onBack: (() -> Void)?

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  @State private var isAISheetShown = false

  /// Then the heading stands before the way to the letter's text, and the deadline before the
  /// explanation: they would begin one screen and several screens further down (P191, P220).
  private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }

  var body: some View {
    ScreenScaffold(title: nil, back: onBack) {
      ResultTop(
        savedOn: savedOn, isAISheetShown: $isAISheetShown, isAISheetDue: isAISheetDue,
        onAISheetClosed: onAISheetClosed)
      if isLarge { heading }
      LetterTextPill(action: onLetterText).readEarly(.letterPill)
      switch content {
      case .unsure(let content): unsure(content)
      case .partial(let content, let letterType): partial(content, letterType)
      }
      buttons
      // All of the letter, open. Last, so that nobody has to pass it to get to Done (P206).
      LetterText(
        text: letterText, chipLabel: localization.text(.redactChip),
        pageLabel: { localization.text(.pageMarker, String($0)) })
    } buttons: {
    }
    .tapLock(on: isAISheetShown)
  }

  @ViewBuilder private func unsure(_ content: UnsureContent) -> some View {
    if !isLarge { heading }
    SensitiveText(content.subline)
      .typeStyle(.body)
      .foregroundStyle(Color(.textPrimary))
      .readEarly(.known)
    if content.sender != nil || content.letterDate != nil {
      Card(
        header: localization.text(.lowUnderstoodLabel), headerKey: .lowUnderstoodLabel,
        symbol: nil
      ) {
        if let sender = content.sender { FactLine(fact: sender, symbol: nil) }
        if let date = content.letterDate { FactLine(fact: date, symbol: .calendar) }
      }
      .readEarly(.known)
    }
    waysToSender
  }

  @ViewBuilder private func partial(
    _ content: ResultContent, _ letterType: LetterType
  ) -> some View {
    LanguageSwitcher(selection: $language).readEarly(.language)
    if !isLarge { heading }
    Group {
      SenderLineView(line: content.senderLine, letterType: letterType)
      if isLarge { DeadlineBanner(content.banner) }
      SummaryCard(paragraphs: content.paragraphs, language: language)
      if !isLarge { DeadlineBanner(content.banner) }
    }
    .readEarly(.known)
    waysToSender
    LetterItemsCard(items: content.items, language: language)
  }

  private var heading: some View {
    let key: L10nKey =
      switch content {
      case .unsure: .lowHeadingA
      case .partial: .lowHeadingB
      }
    return SentenceHeading(localization.text(key)).identified(by: key).readEarly(.heading)
  }

  private var waysToSender: some View {
    WaysToSenderView(ways: content.ways, onContact: onContact).readEarly(.known)
  }

  private var buttons: some View {
    let isDonePrimary = content.ways.primary == .done
    return VStack(spacing: Space.buttonGap) {
      if isNothingSaved { NothingSavedLine() }
      // The filled button stands above the others (design-system 6.2).
      if isDonePrimary {
        PrimaryButton(localization.text(.resultDone), symbol: .checkmarkCircle, action: onDone)
          .identified(by: .resultDone)
      }
      if case .unsure = content, let onScanAgain {
        SecondaryButton(
          localization.text(.lowScanAgain), symbol: .docViewfinder, action: onScanAgain
        )
        .identified(by: .lowScanAgain)
      }
      if !isDonePrimary {
        SecondaryButton(localization.text(.resultDone), symbol: .checkmarkCircle, action: onDone)
          .identified(by: .resultDone)
      }
      if let onDelete {
        SecondaryButton(
          localization.text(.resultDelete), symbol: .trash, role: .destructive, action: onDelete
        )
        .identified(by: .resultDelete)
      }
    }
  }
}

/// One thing that the letter proves, in a sentence of ours. VoiceOver reads it as one element.
private struct FactLine: View {
  let fact: UnsureContent.Fact
  let symbol: Symbol?

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(alignment: .leading, spacing: Space.s1) {
      if let symbol {
        SymbolLabel(text: fact.sentence, symbol: symbol, style: .body)
      } else {
        SensitiveText(fact.sentence).typeStyle(.body)
      }
      if fact.isUncertain { ConfidenceBadge(.checkThis) }
    }
    .foregroundStyle(Color(.textPrimary))
    .neverCut()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(spoken))
  }

  private var spoken: AttributedString {
    var spoken = SpokenLabel()
    spoken.app(fact.sentence)
    if fact.isUncertain { spoken.app(localization.text(ConfidenceBadge.Kind.checkThis.key)) }
    return spoken.text
  }
}

/// The number, the website, or the question who sent the letter. The first there is stands out.
private struct WaysToSenderView: View {
  let ways: WaysToSender
  let onContact: () -> Void

  @Environment(LocalizationController.self) private var localization
  @State private var picker = SheetOpening()

  var body: some View {
    switch ways.primary {
    case .call, .link:
      ContactBlock(ways.contact, isPrimary: true, onCall: onContact)
      if let link = ways.link {
        LinkRow(domain: link, isPrimary: ways.primary == .link, onOpen: onContact)
      }
    case .done:
      Text(verbatim: localization.text(.lowNoContact))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textPrimary))
        .neverCut()
        .identified(by: .lowNoContact)
      SecondaryButton(localization.text(.lowPickSender), symbol: .buildingColumns) {
        picker.open()
      }
      .identified(by: .lowPickSender)
      .sheet(isPresented: $picker.isOpen, onDismiss: pickerHasGone) {
        SenderPickerView(onContact: onContact) { picker.close() }
          .onAppear { picker.hasCome = true }
      }
    }
  }

  private func pickerHasGone() { picker.hasGone() }
}

/// Whether a sheet is open, for a button that is pressed again while the sheet slides away.
///
/// After a swipe or a scrub SwiftUI tells that the sheet has closed when it is gone from the screen,
/// about half a second later. A finger reaches the button before that, and setting `isOpen` once
/// more would change nothing.
struct SheetOpening {
  var isOpen = false
  /// It covers the button now, so a tap on the button means that it is on its way out.
  var hasCome = false
  private var isAwaited = false

  mutating func open() {
    if isOpen { isAwaited = hasCome } else { isOpen = true }
  }

  /// For the sheet's own button. A tap from while the sheet was up is forgotten.
  mutating func close() {
    isOpen = false
    isAwaited = false
  }

  mutating func hasGone() {
    if isAwaited { isOpen = true }
    isAwaited = false
    hasCome = false
  }
}

/// What VoiceOver reads before the rest of the screen, from the last to the first. Below the
/// accessibility sizes the heading stands under the pill and the switcher, but it says how far the
/// rest can be trusted, so it is heard right after the disclosure (ruling P130).
enum ReadEarly: Int {
  case letterPill, known, language, heading, disclosure
}

extension View {
  func readEarly(_ part: ReadEarly) -> some View {
    accessibilitySortPriority(Double(part.rawValue + 1))
  }
}
