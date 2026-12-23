import SwiftUI

/// Asks whether the explanation helped (design-system 6.24). It only reports the answer: it
/// counts nothing, says no thanks, and stays until the screen takes it away.
struct UnderstandingPrompt: View {
  enum Answer {
    case yes, partly, no
    /// "Not now", which is no answer to the question.
    case skip
  }

  private let onAnswer: (Answer) -> Void

  init(onAnswer: @escaping (Answer) -> Void) {
    self.onAnswer = onAnswer
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let question = localization.text(.feedbackQuestion)
    Card(header: question, headerKey: .feedbackQuestion, symbol: nil) {
      answers
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: question))
      QuietLink(localization.text(.feedbackSkip)) { onAnswer(.skip) }
        .identified(by: .feedbackSkip)
    }
    .neverCut()
  }

  /// In one row where each has room on one line, otherwise under each other.
  @ViewBuilder private var answers: some View {
    let stack = VStack(spacing: Space.buttonGap) { buttons }
    if dynamicTypeSize.isAccessibilitySize {
      stack
    } else {
      ViewThatFits(in: .horizontal) {
        EqualColumns(spacing: Space.buttonGap) { buttons }
        stack
      }
    }
  }

  @ViewBuilder private var buttons: some View {
    button(.feedbackYes, .yes)
    button(.feedbackPartly, .partly)
    button(.feedbackNo, .no)
  }

  private func button(_ key: L10nKey, _ answer: Answer) -> some View {
    SecondaryButton(localization.text(key), symbol: nil) { onAnswer(answer) }
      .identified(by: key)
  }
}
