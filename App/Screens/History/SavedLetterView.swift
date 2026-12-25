import LetterPipeline
import LetterSchema
import SwiftUI

/// A letter from the list of saved letters (screens.md 2.9 and 2.10, saved copy). It holds the
/// letter for as long as it is open. What it shows is `SavedLetterPage`.
///
/// The list opens it only when the letter could be read a moment ago, and asks there about one that
/// cannot. If that has changed since, the way is back to the list, without a question here.
struct SavedLetterView: View {
  let model: AppModel
  let id: UUID

  /// nil until it has been read, and from the moment the screen is left: it still slides out.
  @State private var record: HistoryRecord?
  @State private var isTextShown = false
  @State private var question = DeletionQuestion()

  private var isOpen: Bool { model.path.last == .saved(id) }
  private var isSaved: Bool { model.history.rows.contains { $0.id == id } }

  var body: some View {
    // Around the page, so that it is still there to go blank with the letter.
    page.fullTextSheet(isShown: $isTextShown, saved: record?.letterText)
      .asksBeforeDeleting(question, endsWith: record == nil)
      .task { await read() }
      .onChange(of: isOpen) {
        if !isOpen { forget() }
      }
      // Also when the app ends a deletion that had failed.
      .onChange(of: isSaved) {
        guard !isSaved else { return }
        forget()
        // In a turn of its own: a sheet whose screen goes in the same update may keep its words.
        Task { model.letterDeleted(from: .saved(id)) }
      }
  }

  @ViewBuilder private var page: some View {
    if let record {
      SavedLetterPage(
        record: record, onAISheetClosed: { model.settings.aiSheetSeen = true },
        onLetterText: { isTextShown = true }, onLeave: leave,
        onDelete: { question.ask(.letter(delete)) })
    } else {
      // The system's button would speak the phone's language.
      Color(.bg).navigationBarBackButtonHidden()
    }
  }

  private func leave() { model.back(from: .saved(id)) }

  /// After a failure the letter stays as it is.
  private func delete() async {
    if await model.history.delete(id) { model.letterDeleted(from: .saved(id)) }
  }

  /// The screen comes again when a cover over it goes, and has its letter then.
  private func read() async {
    guard record == nil else { return }
    let opened = await model.history.load(id)
    // The letter may have been left, or deleted, meanwhile.
    guard isOpen else { return }
    if let letter = opened.record { record = letter } else { leave() }
  }

  /// The sheet with the text is blank at once and closes itself. Closing it here would let the
  /// text slide out with it.
  private func forget() { record = nil }
}

/// A saved letter with the pages of a fresh result, sure or not sure.
struct SavedLetterPage: View {
  let record: HistoryRecord
  let onAISheetClosed: () -> Void
  let onLetterText: () -> Void
  /// Back and Done (P92).
  let onLeave: () -> Void
  let onDelete: () -> Void

  @Environment(LocalizationController.self) private var l10n
  /// Another language than the app's, until the letter is left.
  @State private var chosenLanguage: AppLanguage?

  var body: some View {
    let result = record.result
    if LetterPipeline.variant(of: result.explanation) == .result,
      let explanation = result.explanation
    {
      ResultPage(
        explanation: explanation, letterText: record.letterText, savedOn: record.savedAt,
        language: language, question: .hidden, lastButton: .delete(onDelete), isAISheetDue: false,
        onAISheetClosed: onAISheetClosed, onLetterText: onLetterText, onAnswer: { _ in },
        onDone: onLeave, onBack: onLeave)
    } else {
      LowConfidencePage(
        content: .make(result, explanationLanguage: language.wrappedValue, l10n: l10n),
        letterText: record.letterText, savedOn: record.savedAt, language: language,
        isAISheetDue: false, onAISheetClosed: onAISheetClosed, onLetterText: onLetterText,
        onContact: {}, onScanAgain: nil, onDone: onLeave, onDelete: onDelete, onBack: onLeave)
    }
  }

  private var language: Binding<AppLanguage> {
    Binding(get: { chosenLanguage ?? l10n.language }, set: { chosenLanguage = $0 })
  }
}
