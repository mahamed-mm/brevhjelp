import LetterReview
import SwiftUI

/// "Did we read this right?": what was read, for the reader to compare with the paper (screens.md
/// 2.6). All of it happens on the phone.
///
/// Nothing has been removed from the letter yet, so the sentence, the text and the photos can show
/// an ID number. They are only drawn.
struct TextReviewView: View {
  let model: AppModel

  @State private var isTextShown = false

  var body: some View {
    TextReviewPage(
      readBack: model.session?.readBack, isUnsent: model.session?.mayHaveBeenSent == false,
      onOpenText: { isTextShown = true }, onYes: { model.session?.confirmText() },
      onNo: model.scanAgain, onBack: { model.back(from: .review) }
    )
    .fullTextSheet(isShown: $isTextShown, of: model.session)
  }
}

/// The screen. Without a `readBack` there is no letter any more, and it is blank.
struct TextReviewPage: View {
  let readBack: ReadBack?
  let isUnsent: Bool
  let onOpenText: () -> Void
  let onYes: () -> Void
  let onNo: () -> Void
  let onBack: () -> Void

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    ScreenScaffold(title: nil, back: onBack) {
      if let readBack {
        TextReviewContent(readBack: readBack, isUnsent: isUnsent, onOpenText: onOpenText)
      }
    } buttons: {
      if readBack != nil {
        PrimaryButton(l10n.text(.reviewYes), symbol: .checkmarkCircle, action: onYes)
          .identified(by: .reviewYes)
        SecondaryButton(l10n.text(.reviewNo), symbol: .arrowCounterclockwise, action: onNo)
          .identified(by: .reviewNo)
      }
    }
  }
}

/// What scrolls above the buttons.
struct TextReviewContent: View {
  let readBack: ReadBack
  /// Nothing of this letter can have left the phone. After a first send nobody knows (P73).
  let isUnsent: Bool
  let onOpenText: () -> Void

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    VStack(alignment: .leading, spacing: Space.blockGap) {
      if isUnsent {
        Text(verbatim: l10n.text(.reviewStatus))
          .typeStyle(.paragraph)
          .foregroundStyle(Color(.textSecondary))
          .identified(by: .reviewStatus)
      }
      // Seen above the question, and heard after what was read.
      LetterTextPill(action: onOpenText).accessibilitySortPriority(-1)
      SentenceHeading(l10n.text(.reviewHeading)).identified(by: .reviewHeading)
      Card(header: nil, symbol: nil) {
        Group {
          row(.reviewLabelSender, readBack.sender, norwegianWord: readBack.sender?.value)
          row(.reviewLabelDate, readBack.letterDate.flatMap(shownDate))
          // Not "deadline": nothing has been checked yet.
          row(.reviewLabelDateSentence, readBack.dateSentence, isLetterText: true)
        }
        .padding(.vertical, Space.s2)
      }
    }
    .neverCut()
    .accessibilityElement(children: .contain)
  }

  private func row(
    _ label: L10nKey, _ found: Found<String>?, isLetterText: Bool = false,
    norwegianWord: String? = nil
  ) -> some View {
    ReadBackRow(
      label: l10n.text(label), value: found?.value, isUncertain: found?.isSure == false,
      isLetterText: isLetterText, norwegianWord: norwegianWord
    )
    .identified(by: label)
  }

  /// nil for a day that no calendar has, which only a misread gives.
  private func shownDate(_ found: Found<DateComponents>) -> Found<String>? {
    l10n.date(found.value).map { Found(value: $0, isSure: found.isSure) }
  }
}
