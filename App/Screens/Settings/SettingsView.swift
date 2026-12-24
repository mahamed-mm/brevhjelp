import SwiftUI

/// Everything that is not a letter: the language, saved letters, deleting, and who is behind the
/// app (screens.md 2.13).
struct SettingsView: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n
  /// One for everything that can be deleted here.
  @State private var question = DeletionQuestion()

  var body: some View {
    // The swipe from the edge does not call `back`, so there is none while everything is deleted.
    let wayBack: (() -> Void)? = model.isDeletingEverything ? nil : { back() }
    return ScreenScaffold(title: l10n.text(.settingsTitle), back: wayBack) {
      SettingsGroup {
        SettingsRow(
          l10n.text(.settingsLanguage), value: l10n.text(l10n.language.endonym), line: nil,
          symbol: .characterBubble, style: .normal, action: { model.open(.language) }
        )
        .identified(by: .settingsLanguage)
        SavedLettersSetting(model: model, question: question)
      }
      SettingsGroup {
        SettingsRow(
          l10n.text(.settingsDeleteAll), value: nil, line: l10n.text(.settingsDeleteAllLine),
          style: .destructive, action: askToDeleteEverything
        )
        .identified(by: .settingsDeleteAll)
      }
      SettingsGroup {
        page(.support, .settingsSupport, line: .settingsSupportLine, symbol: .heart)
      }
      SettingsGroup {
        page(.privacyPolicy, .settingsPrivacy, symbol: .lockShield)
        page(.aiInfo, .settingsAiInfo, symbol: .sparkles)
        page(.about, .settingsAbout, line: .privacyNotOffice, symbol: .infoCircle)
      }
    } buttons: {
    }
    .disabled(model.isDeletingEverything)
    .asksBeforeDeleting(question, endsWith: model.path)
  }

  private func back() { model.back(from: .settings) }

  private func askToDeleteEverything() {
    question.ask(
      Deletion(
        title: .confirmDeleteEverythingTitle, note: .confirmDeleteEverythingNote,
        action: .confirmDelete, work: model.deleteEverything))
  }

  private func page(
    _ route: Route, _ title: L10nKey, line: L10nKey? = nil, symbol: Symbol
  ) -> some View {
    SettingsRow(
      l10n.text(title), value: nil, line: line.map { l10n.text($0) }, symbol: symbol,
      style: .normal, action: { model.open(route) }
    )
    .identified(by: title)
  }
}

/// Whether letters are saved. Off, the row explains what saving means before it is turned on. On,
/// there is nothing to open: the row is text, and the button under it turns saving off.
private struct SavedLettersSetting: View {
  let model: AppModel
  let question: DeletionQuestion

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.moveVoiceOver) private var moveVoiceOver
  @AccessibilityFocusState private var isRowFocused: Bool
  @State private var sheet = SheetOpening()

  var body: some View {
    let isOn = model.history.isOn
    VStack(spacing: 0) {
      SettingsRow(
        l10n.text(.settingsHistory),
        value: l10n.text(isOn ? .settingsHistoryOn : .settingsHistoryOff),
        line: l10n.text(isOn ? .settingsHistoryOnLine : .settingsHistoryOffLine),
        symbol: .clockArrowCirclepath, style: .normal, action: isOn ? nil : { sheet.open() }
      )
      .identified(by: .settingsHistory)
      .accessibilityFocused($isRowFocused)
      if isOn {
        SecondaryButton(
          l10n.text(.settingsHistoryTurnOffButton), symbol: nil, role: .destructive
        ) {
          question.ask(
            Deletion(title: .confirmTurnOffTitle, action: .confirmTurnOffCta, work: turnOff))
        }
        .identified(by: .settingsHistoryTurnOffButton)
        .padding([.horizontal, .bottom], Space.s4)
      }
    }
    .background(Color(.surface))
    .sheet(isPresented: $sheet.isOpen, onDismiss: sheetHasGone) {
      HistorySheetView(onTurnOn: turnOn) { sheet.close() }
        .onAppear { sheet.hasCome = true }
        .disabled(model.isDeletingEverything)
    }
  }

  private func turnOn() {
    // The second half of a double tap, or a finger that comes after "Not now".
    guard sheet.isOpen else { return }
    sheet.close()
    Task {
      await model.turnOnHistory()
      await focusRow()
    }
  }

  private func sheetHasGone() { sheet.hasGone() }

  private func turnOff() async {
    // After a failure it stays "On", and there are no words for it (P117).
    guard await model.history.turnOffAndDelete() else { return }
    Task { await focusRow() }
  }

  /// The control that VoiceOver was on is gone, and the row says what holds now. Not before the
  /// sheet or the alert is gone: VoiceOver goes back to what it was on.
  private func focusRow() async {
    try? await Task.sleep(for: .milliseconds(600))
    guard model.path.last == .settings, !sheet.isOpen, !question.isAsked else { return }
    moveVoiceOver($isRowFocused)
  }
}
