import SwiftUI

/// Whether the system's alert is open, for a button that is pressed again right after it closed.
///
/// There are two alerts, which take turns, as with `PageChoice`: SwiftUI tells that one has closed
/// when it is gone from the screen already, and once more later. That late word would close an
/// alert that has opened again meanwhile.
struct AlertTurns {
  /// 0 or 1: the alert that is open.
  private(set) var open: Int?
  private var last = 1
  /// Asked for while an alert was still going away.
  private var isAwaited = false

  mutating func ask() {
    if open == nil {
      last = 1 - last
      open = last
    } else {
      isAwaited = true
    }
  }

  mutating func close(_ alert: Int) {
    guard alert == open else { return }
    open = nil
    if isAwaited {
      isAwaited = false
      ask()
    }
  }

  /// The user has agreed. What was asked for before that is over.
  mutating func forgetWaiting() { isAwaited = false }
}

extension View {
  /// Asks with a system alert before something is deleted: `action`, or Cancel.
  func deletionAlert(
    _ turns: Binding<AlertTurns>, title: L10nKey, action: L10nKey, onDelete: @escaping () -> Void
  ) -> some View {
    modifier(
      DeletionAlert(number: 0, turns: turns, title: title, action: action, onDelete: onDelete)
    )
    .modifier(
      DeletionAlert(number: 1, turns: turns, title: title, action: action, onDelete: onDelete))
  }
}

private struct DeletionAlert: ViewModifier {
  let number: Int
  @Binding var turns: AlertTurns
  let title: L10nKey
  let action: L10nKey
  let onDelete: () -> Void

  @Environment(LocalizationController.self) private var l10n

  func body(content: Content) -> some View {
    content.alert(
      Text(verbatim: l10n.text(title)),
      isPresented: Binding {
        turns.open == number
      } set: {
        if !$0 { turns.close(number) }
      }
    ) {
      Button(role: .destructive) {
        turns.forgetWaiting()
        onDelete()
      } label: {
        Text(verbatim: l10n.text(action))
      }
      .identified(by: action)
      Button(role: .cancel) {
      } label: {
        Text(verbatim: l10n.text(.confirmCancel))
      }
      .identified(by: .confirmCancel)
    }
  }
}
