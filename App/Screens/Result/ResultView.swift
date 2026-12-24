import LetterSchema
import PrivacyUI
import SwiftUI

/// The result of the letter in work (screens.md 2.9). What it shows is `ResultPage`; this is what
/// it reads from the model and tells it.
struct ResultView: View {
  let model: AppModel

  @Environment(\.tellVoiceOver) private var tellVoiceOver
  /// Another language than the app's, for this letter only.
  @State private var language: AppLanguage?
  /// nil before the screen has come.
  @State private var question: ResultPage.Question?
  @State private var isTextShown = false
  /// What saving means, before it is turned on.
  @State private var historySheet = SheetOpening()
  @State private var deleteQuestion = DeletionQuestion()
  /// The user has asked to keep the letter, and has not been told yet that it is saved.
  @State private var isKeeping = false

  var body: some View {
    // Around the page, so that it is still there to go blank when the letter ends.
    page
      // A finger reaches the page while the sheet still slides away, and Done can lie under
      // "Not now".
      .tapLock(on: historySheet.isOpen)
      .fullTextSheet(isShown: $isTextShown, of: model.session)
      .sheet(isPresented: $historySheet.isOpen, onDismiss: historySheetHasGone) {
        HistorySheetView(onTurnOn: turnOnHistory) { historySheet.close() }
          .onAppear { historySheet.hasCome = true }
      }
      .deletesResult(of: model, deleteQuestion)
      .onChange(of: model.session == nil) { historySheet.close() }
  }

  @ViewBuilder private var page: some View {
    // An answer the app is unsure of has screens of its own and never looks like a sure one. And
    // the letter is gone before the screen is: it still slides out.
    if let session = model.session, let result = session.result, result.variant == .result,
      let explanation = result.explanation, let letter = session.letter
    {
      ResultPage(
        explanation: explanation, letterText: letter.text.value,
        savedOn: model.savedRow?.savedAt,
        language: Binding(
          get: { language ?? model.l10n.language },
          set: {
            language = $0
            model.explanationSwitched(to: $0)
          }),
        question: question ?? .hidden,
        lastButton: lastButton,
        isNothingSaved: !model.history.isOn && model.savedID == nil,
        isAISheetDue: !model.settings.aiSheetSeen,
        onAISheetClosed: { model.settings.aiSheetSeen = true },
        onLetterText: {
          model.letterTextOpened()
          isTextShown = true
        },
        onAnswer: answered,
        onDone: { model.endSession() }
      )
      .onAppear(perform: ask)
    } else {
      Color(.bg)
    }
  }

  /// None while the letter is being written.
  private var lastButton: ResultPage.LastButton? {
    if let id = model.savedID { return .delete { deleteQuestion.ask(aboutResult: id, of: model) } }
    return model.canKeepLetter ? .keep(keep) : nil
  }

  /// With history on, saving has failed: the user has agreed to it before.
  private func keep() {
    // The copy is gone a moment before the result is, and must not be written again.
    guard !deleteQuestion.isDeleting else { return }
    if model.settings.historyEnabled { save() } else { historySheet.open() }
  }

  private func turnOnHistory() {
    // The second half of a double tap, or a tap after "Not now".
    guard historySheet.isOpen else { return }
    historySheet.close()
    save()
  }

  private func save() {
    isKeeping = true
    Task {
      await model.keepLetter()
      tellWhenSaved()
    }
  }

  private func historySheetHasGone() {
    historySheet.hasGone()
    tellWhenSaved()
  }

  /// The button that VoiceOver was on is gone, and the line stands far above it. Not before the
  /// sheet has gone, because its end would cut the words off. An announcement gets no language from
  /// the screen.
  private func tellWhenSaved() {
    guard isKeeping, !historySheet.hasCome, let row = model.savedRow else { return }
    isKeeping = false
    let l10n = model.l10n
    tellVoiceOver(
      .announcement(
        NSAttributedString(
          string: l10n.text(.resultSavedOn, l10n.date(row.savedAt)),
          attributes: [.accessibilitySpeechLanguage: l10n.language.rawValue])))
  }

  /// Once for a result. A screen comes again when a cover over it goes.
  private func ask() {
    guard question == nil else { return }
    if model.counters.shouldAskUnderstanding {
      question = .asked
      model.counters.recordAsked()
    } else {
      question = .hidden
    }
  }

  private func answered(_ answer: UnderstandingPrompt.Answer) {
    model.counters.recordAnswer(answer)
    question = answer == .skip ? .hidden : .thanked
  }
}

/// A result, of the letter in work or of a saved one, from the disclosure to the letter's text.
struct ResultPage: View {
  /// Whether the explanation helped.
  enum Question {
    case hidden, asked, thanked
  }

  enum LastButton {
    /// Nothing is saved.
    case keep(() -> Void)
    /// This letter is, or waits for the phone to be unlocked.
    case delete(() -> Void)
  }

  let explanation: LetterExplanation
  /// Without ID numbers.
  let letterText: String
  /// While the letter is saved.
  var savedOn: Date?
  /// Of the explanation, not of the app.
  @Binding var language: AppLanguage
  let question: Question
  /// nil while nobody can say yet whether the letter is saved.
  let lastButton: LastButton?
  /// History is off and this letter is not saved, so Done ends it for good.
  var isNothingSaved = false
  let isAISheetDue: Bool
  let onAISheetClosed: () -> Void
  let onLetterText: () -> Void
  let onAnswer: (UnderstandingPrompt.Answer) -> Void
  let onDone: () -> Void
  /// For a saved letter. nil for the letter in work, which has no way back but Done: that ends it,
  /// and a swipe is easily made by mistake.
  var onBack: (() -> Void)?

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var isAISheetShown = false

  var body: some View {
    let content = ResultContent.make(
      explanation, variant: .result, explanationLanguage: language, l10n: localization)
    // The explanation alone fills several screens at these sizes (P191).
    let isDeadlineFirst = dynamicTypeSize.isAccessibilitySize
    ScreenScaffold(title: nil, back: onBack) {
      ResultTop(
        savedOn: savedOn, isAISheetShown: $isAISheetShown, isAISheetDue: isAISheetDue,
        onAISheetClosed: onAISheetClosed)
      LetterTextPill(action: onLetterText).readEarly(.letterPill)
      LanguageSwitcher(selection: $language)
      SenderLineView(line: content.senderLine, letterType: explanation.letterType)
      if isDeadlineFirst { DeadlineBanner(content.banner) }
      SummaryCard(paragraphs: content.paragraphs, language: language)
      if !isDeadlineFirst { DeadlineBanner(content.banner) }
      LetterItemsCard(items: content.items, language: language)
      ContactBlock(content.contact, isPrimary: false)
      if let domain = content.link { LinkRow(domain: domain, isPrimary: false) }
      switch question {
      case .hidden: EmptyView()
      case .asked: UnderstandingPrompt(onAnswer: onAnswer)
      case .thanked: ThanksLine()
      }
      LastButtons(
        question: question, isNothingSaved: isNothingSaved, lastButton: lastButton, onDone: onDone)
      // All of the letter, open. Last, so that nobody has to pass it to get to Done (P206).
      LetterText(
        text: letterText, chipLabel: localization.text(.redactChip),
        pageLabel: { localization.text(.pageMarker, String($0)) })
    } buttons: {
    }
    .tapLock(on: isAISheetShown)
  }
}

/// The buttons of a sure result: Done, and what else can be done with the letter.
struct LastButtons: View {
  /// The question above them.
  let question: ResultPage.Question
  let isNothingSaved: Bool
  let lastButton: ResultPage.LastButton?
  let onDone: () -> Void

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    VStack(spacing: Space.buttonGap) {
      if isNothingSaved { NothingSavedLine() }
      PrimaryButton(localization.text(.resultDone), symbol: .checkmarkCircle, action: onDone)
        .identified(by: .resultDone)
      switch lastButton {
      case .keep(let keep):
        SecondaryButton(
          localization.text(.resultKeep), symbol: .clockArrowCirclepath, action: keep
        )
        .identified(by: .resultKeep)
      case .delete(let delete):
        SecondaryButton(
          localization.text(.resultDelete), symbol: .trash, role: .destructive, action: delete
        )
        .identified(by: .resultDelete)
      case nil: EmptyView()
      }
    }
    // An answer takes the question away, and these move up to where the answer was (P197).
    .tapLock(on: question)
  }
}

/// Right above the last buttons, where Done ends the letter for good (P192, P206).
struct NothingSavedLine: View {
  @Environment(LocalizationController.self) private var localization

  var body: some View {
    Text(verbatim: localization.text(.settingsHistoryOffLine))
      .typeStyle(.body)
      .foregroundStyle(Color(.textSecondary))
      .frame(maxWidth: .infinity, alignment: .leading)
      .neverCut()
      .identified(by: .settingsHistoryOffLine)
  }
}

/// What every result begins with, sure or not: that an AI made it, and when it was saved. The
/// sheet about the AI belongs to it.
struct ResultTop: View {
  /// While the letter is saved.
  let savedOn: Date?
  /// For the page, which takes no tap at first when the sheet goes: a finger reaches it while the
  /// sheet still slides away, and Done can lie where "I understand" was.
  @Binding var isAISheetShown: Bool
  /// The AI sheet has never been closed on this phone, so it comes by itself.
  let isAISheetDue: Bool
  let onAISheetClosed: () -> Void

  @Environment(LocalizationController.self) private var localization
  @State private var hasCome = false
  /// VoiceOver begins with the disclosure, not with what the last screen left it on.
  @AccessibilityFocusState private var isDisclosureFocused: Bool

  var body: some View {
    DisclosureLine { isAISheetShown = true }
      .accessibilityFocused($isDisclosureFocused)
      .onAppear(perform: arrive)
      .sheet(isPresented: $isAISheetShown, onDismiss: aiSheetClosed) {
        AISheetView { isAISheetShown = false }
      }
      .readEarly(.disclosure)
    if let savedOn {
      Text(verbatim: localization.text(.resultSavedOn, localization.date(savedOn)))
        .typeStyle(.body)
        .foregroundStyle(Color(.textSecondary))
        .identified(by: .resultSavedOn)
        .readEarly(.disclosure)
    }
  }

  private func arrive() {
    guard !hasCome else { return }
    hasCome = true
    if isAISheetDue { isAISheetShown = true } else { isDisclosureFocused = true }
  }

  private func aiSheetClosed() {
    onAISheetClosed()
    isDisclosureFocused = true
  }
}

/// Who sent the letter and what it is, as one sentence or as rows to check.
struct SenderLineView: View {
  let line: ResultContent.SenderLine
  /// Its Norwegian word is spoken as Norwegian (design-system 3.4).
  let letterType: LetterType

  var body: some View {
    switch line {
    case .sentence(let sentence):
      SensitiveText(sentence)
        .typeStyle(.body)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityLabel(Text(spoken(sentence)))
    case .rows(let rows):
      if !rows.isEmpty {
        Card(header: nil, symbol: nil) {
          ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            ReadBackRow(
              label: row.label, value: row.value, isUncertain: row.isUncertain,
              isLetterText: false, norwegianWord: letterType.rawValue)
          }
        }
      }
    }
  }

  private func spoken(_ sentence: String) -> AttributedString {
    var spoken = SpokenLabel()
    spoken.app(sentence, norwegian: letterType.rawValue)
    return spoken.text
  }
}

/// The explanation, which says in its header that an AI made it. VoiceOver reads one paragraph
/// after the other.
struct SummaryCard: View {
  let paragraphs: [String]
  let language: AppLanguage

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    Card(
      header: localization.text(.resultSummaryLabel), headerKey: .resultSummaryLabel,
      symbol: .sparkles
    ) {
      // Not growing with the text, or the page would get much longer at the largest size (3.2).
      VStack(alignment: .leading, spacing: Space.s6) {
        ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
          SensitiveText(paragraph)
            .typeStyle(.paragraph)
            .foregroundStyle(Color(.textPrimary))
            .accessibilityLabel(Text(AttributedString(paragraph, spokenIn: language)))
        }
      }
    }
    .neverCut()
  }
}

/// What the letter says, each thing with its own sentence of the letter right under it.
struct LetterItemsCard: View {
  let items: [ResultContent.Item]
  let language: AppLanguage

  @Environment(LocalizationController.self) private var localization

  var body: some View {
    Card(header: localization.text(.resultAsksLabel), headerKey: .resultAsksLabel, symbol: nil) {
      if items.isEmpty {
        Text(verbatim: localization.text(.resultAsksNone))
          .typeStyle(.paragraph)
          .foregroundStyle(Color(.textPrimary))
      }
      ForEach(Array(items.enumerated()), id: \.offset) { _, item in
        VStack(alignment: .leading, spacing: Space.s2) {
          SensitiveText(item.text)
            .typeStyle(.paragraph)
            .foregroundStyle(Color(.textPrimary))
          if item.isUncertain { ConfidenceBadge(.checkThis) }
          SourceQuote(item.quote, label: localization.text(.quoteFromLetter), form: .compact)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken(item)))
      }
    }
    .neverCut()
  }

  /// The warning comes right after the claim, before a sentence that the listener may not
  /// follow (design-system 6.10).
  private func spoken(_ item: ResultContent.Item) -> AttributedString {
    var proof = SpokenLabel()
    if item.isUncertain { proof.app(localization.text(ConfidenceBadge.Kind.checkThis.key)) }
    proof.app(localization.text(.quoteFromLetter))
    proof.letter(item.quote)
    let pause = item.text.last.map { ".!?:".contains($0) } == true ? " " : ". "
    return AttributedString(item.text, spokenIn: language) + AttributedString(pause) + proof.text
  }
}

/// In the place of the question, until the screen is left.
private struct ThanksLine: View {
  @Environment(LocalizationController.self) private var localization

  var body: some View {
    let thanks = localization.text(.feedbackThanks)
    // An announcement gets no language from the screen.
    let spoken = NSAttributedString(
      string: thanks,
      attributes: [.accessibilitySpeechLanguage: localization.language.rawValue])
    Text(verbatim: thanks)
      .typeStyle(.body)
      .foregroundStyle(Color(.textPrimary))
      .identified(by: .feedbackThanks)
      // The button that VoiceOver was on is gone.
      .onAppear { AccessibilityNotification.Announcement(spoken).post() }
  }
}

extension AttributedString {
  /// Words of the AI: in the language of the explanation, which need not be the app's.
  fileprivate init(_ words: String, spokenIn language: AppLanguage) {
    self.init(words)
    self.languageIdentifier = language.rawValue
  }
}
