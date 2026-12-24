import SwiftUI

/// Something the user can delete: the words of the question about it, and the work.
@MainActor final class Deletion {
  struct Words {
    let title: L10nKey
    /// A second text, under the title.
    var note: L10nKey?
    /// On the red button.
    let action: L10nKey
  }

  let words: Words
  private var work: (@MainActor () async -> Void)?

  init(
    title: L10nKey, note: L10nKey? = nil, action: L10nKey,
    work: @escaping @MainActor () async -> Void
  ) {
    words = Words(title: title, note: note, action: action)
    self.work = work
  }

  /// "Delete this letter?"
  static func letter(_ work: @escaping @MainActor () async -> Void) -> Deletion {
    Deletion(title: .confirmDeleteOneTitle, action: .confirmDelete, work: work)
  }

  /// Once. nil from then on.
  fileprivate func takeWork() -> (@MainActor () async -> Void)? {
    defer { work = nil }
    return work
  }
}

/// The system's alert that asks before anything is deleted. One for a screen, whatever can be
/// deleted there, so that there are never two questions at once.
///
/// Its red button can come right under the finger that asked, and takes a tap long before anybody
/// has read the title. So the alert opens only when the taps of a quick finger are over, and they
/// do nothing (P178).
///
/// There are two alerts, which take turns, as with `PageChoice`: SwiftUI tells that one has closed
/// when it is gone from the screen already, and once more later. That late word would close an
/// alert that has opened again meanwhile.
@MainActor @Observable final class DeletionQuestion {
  /// From the tap until the alert opens.
  static let wait = Duration.milliseconds(500)
  /// An alert that has just opened does not cover the screen yet. A tap that still reaches a button
  /// under it comes from the same quick finger. A later one means that the alert is going away.
  private static let coming = Duration.milliseconds(250)

  /// Asked for. Its alert is not open yet.
  private(set) var waiting: Deletion?
  /// 0 or 1: the alert that is open.
  private(set) var open: Int?
  /// What the open alert asks about.
  private(set) var asked: Deletion?
  /// Of the last alert, also while it goes away.
  private(set) var words: Deletion.Words?

  /// From "Delete" until its work is done.
  @ObservationIgnored private(set) var isDeleting = false
  /// Until the finger has come to rest.
  @ObservationIgnored private var rest: Task<Void, Never>?
  @ObservationIgnored private var last = 1
  @ObservationIgnored private var opened = ContinuousClock.now

  /// From the tap until the alert has closed.
  var isAsked: Bool { waiting != nil || open != nil }

  /// From the tap until the alert stands over the screen. Other taps do nothing then.
  var isComing: Bool {
    waiting != nil || (open != nil && opened.duration(to: .now) < Self.coming)
  }

  /// Does nothing while another question is coming, or something is being deleted. `tapped` is for
  /// a screen that had to find out first what to ask.
  func ask(_ deletion: Deletion, tapped: ContinuousClock.Instant = .now) {
    guard !isComing, !isDeleting else { return }
    waiting = deletion
    rest = Task { [weak self] in
      try? await Task.sleep(until: tapped + Self.wait)
      if Task.isCancelled { return }
      self?.rest = nil
      self?.openNext()
    }
  }

  /// Not before the last alert has closed.
  private func openNext() {
    guard rest == nil, open == nil, let next = waiting else { return }
    waiting = nil
    asked = next
    words = next.words
    opened = .now
    last = 1 - last
    open = last
  }

  fileprivate func close(_ alert: Int) {
    guard alert == open else { return }
    open = nil
    asked = nil
    openNext()
  }

  /// An alert that is open stays.
  func forgetWaiting() {
    rest?.cancel()
    rest = nil
    waiting = nil
  }

  /// Nothing is asked, and nothing will be.
  func end() {
    forgetWaiting()
    open = nil
    asked = nil
  }

  /// The user has agreed. What was asked for before that is over.
  func confirm(_ deletion: Deletion) {
    end()
    guard !isDeleting, let work = deletion.takeWork() else { return }
    isDeleting = true
    Task {
      await work()
      isDeleting = false
    }
  }
}

extension View {
  /// Shows the alert of `question`. On the whole screen, which takes no taps while the alert is
  /// waited for.
  ///
  /// The question ends when `value` changes: give it what tells that the user has left the screen,
  /// or that what would be deleted is another. An alert that is not open yet is also forgotten when
  /// the app leaves the front.
  func asksBeforeDeleting(
    _ question: DeletionQuestion, endsWith value: some Equatable
  ) -> some View {
    modifier(AsksBeforeDeleting(question: question, value: value))
  }
}

private struct AsksBeforeDeleting<Value: Equatable>: ViewModifier {
  let question: DeletionQuestion
  let value: Value

  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .allowsHitTesting(question.waiting == nil)
      .modifier(DeletionAlert(number: 0, question: question))
      .modifier(DeletionAlert(number: 1, question: question))
      .onChange(of: value) { question.end() }
      .onChange(of: scenePhase) {
        if scenePhase != .active { question.forgetWaiting() }
      }
  }
}

private struct DeletionAlert: ViewModifier {
  let number: Int
  let question: DeletionQuestion

  @Environment(LocalizationController.self) private var l10n

  func body(content: Content) -> some View {
    content.alert(
      Text(verbatim: question.words.map { l10n.text($0.title) } ?? ""),
      isPresented: Binding {
        question.open == number
      } set: {
        if !$0 { question.close(number) }
      },
      presenting: question.open == number ? question.asked : nil
    ) { deletion in
      Button(role: .destructive) {
        question.confirm(deletion)
      } label: {
        Text(verbatim: l10n.text(deletion.words.action))
      }
      .identified(by: deletion.words.action)
      Button(role: .cancel) {
      } label: {
        Text(verbatim: l10n.text(.confirmCancel))
      }
      .identified(by: .confirmCancel)
    } message: { deletion in
      if let note = deletion.words.note { Text(verbatim: l10n.text(note)) }
    }
  }
}
