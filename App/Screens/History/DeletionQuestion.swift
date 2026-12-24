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
/// has read the title. So the alert opens half a second after the last tap, however many there are
/// (P178, P182). A slow second tap comes later than that. So the red button, pressed in the first
/// second of its alert, deletes nothing, and the same question is asked again (P189).
///
/// There are two alerts, which take turns, as with `PageChoice`: SwiftUI tells that one has closed
/// when it is gone from the screen already, and once more later. That late word would close an
/// alert that has opened again meanwhile.
@MainActor @Observable final class DeletionQuestion {
  /// From the last tap until the alert opens.
  static let wait = Duration.milliseconds(500)
  /// An alert that has just opened does not cover the screen yet. A tap that still reaches a button
  /// under it comes from the same quick finger. A later one means that the alert is going away.
  private static let coming = Duration.milliseconds(250)
  /// From the opening of the alert until its red button deletes.
  static let readingTime = Duration.seconds(1)

  /// Asked for. Its alert is not open yet.
  private(set) var waiting: Deletion?
  /// 0 or 1: the alert that is open.
  private(set) var open: Int?
  /// What the open alert asks about, or the last one, until the user has left the screen.
  private(set) var asked: Deletion?
  /// Of the last alert, also while it goes away.
  private(set) var words: Deletion.Words?

  /// From "Delete" until its work is done.
  @ObservationIgnored private(set) var isDeleting = false
  /// Ends when the finger has come to rest.
  @ObservationIgnored private var rest: Task<Void, Never>?
  /// Ends when the open alert can have been read.
  @ObservationIgnored private var reading: Task<Void, Never>?
  @ObservationIgnored private var isRead = false
  @ObservationIgnored private var last = 1
  @ObservationIgnored private var opened = ContinuousClock.now

  /// From the tap until the alert has closed.
  var isAsked: Bool { waiting != nil || open != nil }

  /// From the tap until the alert stands over the screen. A tap on something else that can be
  /// deleted asks nothing then.
  var isComing: Bool {
    waiting != nil || (open != nil && opened.duration(to: .now) < Self.coming)
  }

  /// Asks nothing while another question is coming, or something is being deleted.
  func ask(_ deletion: Deletion) {
    // From VoiceOver, or in the moment before the layer over the screen is there.
    if waiting != nil { return tappedAgain() }
    guard !isComing, !isDeleting else { return }
    waiting = deletion
    startRest()
  }

  /// The finger is not at rest yet, so the wait begins again.
  fileprivate func tappedAgain() {
    if waiting != nil { startRest() }
  }

  private func startRest() {
    rest?.cancel()
    rest = Task { [weak self] in
      try? await Task.sleep(for: Self.wait)
      if !Task.isCancelled { self?.openWaiting() }
    }
  }

  private func openWaiting() {
    guard let next = waiting else { return end() }
    // The last alert has had half a second to go. If it is still marked open it never came, as can
    // happen when a sheet comes or goes at the same time, and nobody will tell that it has closed.
    // Or it is still going, and the system could drop the next one too. So that one waits once more.
    if open != nil {
      open = nil
      return startRest()
    }
    rest = nil
    waiting = nil
    asked = next
    words = next.words
    opened = .now
    last = 1 - last
    open = last
    startReading()
  }

  /// The work of a button begins when its alert has gone from the screen, some tenths of a second
  /// after the press. So an alert that is going away when the time is over, or has gone, was
  /// answered too early.
  private func startReading() {
    isRead = false
    reading?.cancel()
    reading = Task { [weak self] in
      try? await Task.sleep(for: Self.readingTime)
      if !Task.isCancelled { self?.isRead = Self.isAlertStanding }
    }
  }

  /// Whether one of the system's alerts or dialogs is on the screen and stays there.
  static var isAlertStanding: Bool {
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
      .compactMap(\.rootViewController)
      .contains { root in
        sequence(first: root, next: \.presentedViewController)
          .contains { $0 is UIAlertController && !$0.isBeingDismissed }
      }
  }

  fileprivate func close(_ alert: Int) {
    if alert == open { open = nil }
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
    guard isRead else {
      // Not when the user has left the screen since the press, or has asked about something else.
      guard asked === deletion, waiting == nil else { return }
      end()
      waiting = deletion
      return startRest()
    }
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
  /// Shows the alert of `question`. On the whole screen: while the alert is waited for, a finger on
  /// the page presses nothing, and each touch begins the wait again. That stops fingers on the page
  /// only. The bar at the top can still be used, and VoiceOver, Switch Control and a keyboard press
  /// a button without touching it.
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
      .modifier(TakesTouches(question: question))
      .modifier(DeletionAlert(number: 0, question: question))
      .modifier(DeletionAlert(number: 1, question: question))
      .onChange(of: value) { question.end() }
      .onChange(of: scenePhase) {
        if scenePhase != .active { question.forgetWaiting() }
      }
  }
}

/// The clear layer over the screen while a question waits.
struct TakesTouches: ViewModifier {
  let question: DeletionQuestion

  func body(content: Content) -> some View {
    content.overlay {
      if question.waiting != nil {
        TouchLayer { question.tappedAgain() }.ignoresSafeArea().accessibilityHidden(true)
      }
    }
  }
}

/// A view of UIKit, because it hears of a finger when it comes down, not when it is lifted.
private struct TouchLayer: UIViewRepresentable {
  let onTouch: () -> Void

  func makeUIView(context: Context) -> TouchLayerView { TouchLayerView() }
  func updateUIView(_ view: TouchLayerView, context: Context) { view.onTouch = onTouch }
}

final class TouchLayerView: UIView {
  var onTouch: () -> Void = {}

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { onTouch() }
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
