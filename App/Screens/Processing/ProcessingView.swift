import SwiftUI

/// The wait while the letter is explained, with Stop, and the one failure there is (screens.md
/// 2.8). Only "Try again" sends from here. When the system takes the screen away, the model ends
/// what was going on (P93).
struct ProcessingView: View {
  let model: AppModel
  var clock: any Clock<Duration> = ContinuousClock()
  /// Tells VoiceOver something that it would not find by itself.
  var announce: @MainActor (NSAttributedString) -> Void = {
    AccessibilityNotification.Announcement($0).post()
  }

  @Environment(LocalizationController.self) private var l10n
  @State private var press = SendPress()
  /// How often one thing took the place of another here.
  @State private var changes = 0

  var body: some View {
    ScreenScaffold(title: nil, back: nil, escape: leave) {
      if let session = model.session, let letter = session.letter {
        if session.step == .failed {
          card(for: session)
        } else if session.step == .sending {
          // Only while it is true: the screen is empty when it slides out.
          Sending(
            session: session, removedCount: letter.removedCount, clock: clock, say: say,
            onStop: stop
          )
        }
      }
    } buttons: {
      // Stop never moves, so it stands in the page and not in a bar.
    }
    .tapLock(on: changes)
    .onChange(of: model.session?.step, initial: true) { before, step in
      if step != before { changes += 1 }
    }
  }

  private func say(_ key: L10nKey, _ priority: UIAccessibilityPriority) {
    announce(
      NSAttributedString(
        string: l10n.text(key),
        attributes: [
          // An announcement is not on the screen and gets no language from it.
          .accessibilitySpeechLanguage: l10n.language.rawValue,
          .accessibilitySpeechAnnouncementPriority: priority,
        ]))
  }

  /// VoiceOver's scrub: the way back of what is on the screen.
  private func leave() {
    if model.session?.step == .failed { backToLetter() } else { stop() }
  }

  private func stop() {
    guard let session = model.session, session.step == .sending else { return }
    session.stop()
    say(.processingA11yStopped, .high)
  }

  // MARK: The failure

  /// Its buttons belong to this failure only. A sheet that slides out while the next failure is
  /// there already can still be pressed, and may have missed the lock.
  private func card(for session: ScanSession) -> some View {
    let failure = session.failedSends
    func isStillThere() -> Bool { session.step == .failed && session.failedSends == failure }
    return Self.failureCard(in: l10n, lock: changes) {
      guard isStillThere() else { return }
      changes += 1
      press.send(model, from: .failed)
    } onBack: {
      guard isStillThere() else { return }
      backToLetter()
    } onSwipeAway: {
      // Only the sheet of the failure that is there calls it, and it has gone by then: to do
      // nothing here would leave an empty screen.
      backToLetter()
    }
  }

  private func backToLetter() { model.session?.backToLetter() }

  /// A failed send never tells why, and so the card never says that nothing has left the phone.
  /// `lock` goes up when the buttons must not take the second tap of a double tap. From AX1 the card
  /// is a sheet, which the lock of the screen does not reach.
  static func failureCard(
    in l10n: LocalizationController, lock: Int, onRetry: @escaping () -> Void,
    onBack: @escaping () -> Void, onSwipeAway: @escaping () -> Void
  ) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: l10n.text(.processingErrorServerTitle), titleKey: .processingErrorServerTitle,
      symbol: .exclamationmarkTriangle, message: [l10n.text(.processingErrorServerBody)],
      lock: lock
    ) {
      Text(verbatim: l10n.text(.processingErrorRetryNote))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textSecondary))
        .identified(by: .processingErrorRetryNote)
    } buttons: {
      VStack(spacing: Space.buttonGap) {
        PrimaryButton(l10n.text(.processingErrorRetry), symbol: .paperplane, action: onRetry)
          .identified(by: .processingErrorRetry)
        SecondaryButton(l10n.text(.processingErrorBack), symbol: .chevronBackward, action: onBack)
          .identified(by: .processingErrorBack)
      }
    } onSwipeAway: {
      onSwipeAway()
    }
  }
}

/// One send, from its start to its end, and what VoiceOver is told about it.
private struct Sending: View {
  let session: ScanSession
  let removedCount: Int
  let clock: any Clock<Duration>
  let say: (L10nKey, UIAccessibilityPriority) -> Void
  let onStop: () -> Void

  @State private var isSlow = false

  /// Not any more after Stop, also before this view has gone.
  private var isUnderWay: Bool { session.step == .sending }

  var body: some View {
    let part = SendingPart(
      isBodySent: session.isBodySent, removedCount: removedCount, isSlow: isSlow, onStop: onStop)
    part
      .onAppear { if isUnderWay { say(part.sentence, .high) } }
      .onChange(of: part.sentence) { if isUnderWay { say(part.sentence, .high) } }
      .task {
        try? await clock.sleep(for: .seconds(4))
        guard !Task.isCancelled, isUnderWay else { return }
        isSlow = true
        // Waits for what VoiceOver is reading.
        say(.processingWait, .low)
      }
  }
}

/// The bar with its sentence, Stop, and the line for those who wait long. Stop never moves: what
/// comes later has its room from the start.
struct SendingPart: View {
  let isBodySent: Bool
  let removedCount: Int
  let isSlow: Bool
  let onStop: () -> Void

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var progress: SendProgress {
    SendProgress(isBodySent: isBodySent, removedCount: removedCount)
  }
  var sentence: L10nKey { progress.sentence }

  var body: some View {
    VStack(alignment: .leading, spacing: Space.blockGap) {
      progress
      SecondaryButton(l10n.text(.processingStop), symbol: .stopCircle, action: onStop)
        .identified(by: .processingStop)
      Text(verbatim: l10n.text(.processingWait))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textSecondary))
        .opacity(isSlow ? 1 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: Motion.fade), value: isSlow)
        .accessibilityHidden(!isSlow)
        .identified(by: .processingWait)
    }
    .neverCut()
  }
}
