import SwiftUI

/// Which saved letter "Delete this letter?" is asked about.
///
/// There are two alerts, which take turns, for the reason given at `PageChoice`: SwiftUI tells late
/// that an alert has closed, and more than once. The same alert, opened again before that, would be
/// closed by the late word or never open again.
@MainActor @Observable final class DeleteQuestion {
  private(set) var letter: UUID?
  /// 0 or 1: the alert that is open, or was the last to be.
  private(set) var alert = 1
  @ObservationIgnored private var asked = ContinuousClock.now
  /// The letter whose button was pressed while the alert was going away.
  @ObservationIgnored private var waiting: UUID?
  /// From "Delete" until what follows from it is done.
  @ObservationIgnored private(set) var isDeleting = false

  /// Does nothing while a letter is being deleted.
  func ask(about letter: UUID) {
    guard !isDeleting else { return }
    if self.letter == nil {
      alert = 1 - alert
      self.letter = letter
      asked = .now
    } else if asked.duration(to: .now) > .milliseconds(500) {
      // An earlier one is the second half of a double tap.
      waiting = letter
    }
  }

  func close(_ alert: Int) {
    guard alert == self.alert else { return }
    letter = nil
    if let next = waiting {
      waiting = nil
      ask(about: next)
    }
  }

  /// Nothing is asked, and nothing will be.
  func end() {
    waiting = nil
    letter = nil
  }

  fileprivate func delete(_ letter: UUID, by work: @escaping @MainActor (UUID) async -> Void) {
    end()
    guard !isDeleting else { return }
    isDeleting = true
    Task {
      await work(letter)
      isDeleting = false
    }
  }
}

extension View {
  /// The system's alert "Delete this letter?". Its Cancel closes it and does nothing else.
  func deleteLetterAlert(
    _ question: DeleteQuestion, onDelete: @escaping @MainActor (UUID) async -> Void
  ) -> some View {
    modifier(DeleteLetterAlert(number: 0, question: question, onDelete: onDelete))
      .modifier(DeleteLetterAlert(number: 1, question: question, onDelete: onDelete))
  }
}

private struct DeleteLetterAlert: ViewModifier {
  let number: Int
  let question: DeleteQuestion
  let onDelete: @MainActor (UUID) async -> Void

  @Environment(LocalizationController.self) private var l10n

  func body(content: Content) -> some View {
    let letter = question.alert == number ? question.letter : nil
    content.alert(
      Text(verbatim: l10n.text(.confirmDeleteOneTitle)),
      isPresented: Binding {
        question.alert == number && question.letter != nil
      } set: {
        if !$0 { question.close(number) }
      },
      presenting: letter
    ) { letter in
      Button(role: .destructive) {
        question.delete(letter, by: onDelete)
      } label: {
        Text(verbatim: l10n.text(.confirmDelete))
      }
      .identified(by: .confirmDelete)
      Button(role: .cancel) {
      } label: {
        Text(verbatim: l10n.text(.confirmCancel))
      }
      .identified(by: .confirmCancel)
    }
  }
}
