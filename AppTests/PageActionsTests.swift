import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A page that is tapped while the dialog of another one goes away. The taps are tied to what the
/// system tells, not to the clock, so a busy machine changes nothing.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct PageActionsTests {
  enum Moment: CaseIterable {
    /// The dialog is still on the screen.
    case whileItGoes
    /// In the call that tells that it has closed.
    case whenToldOfIt
    case inTheNextTurn
  }

  /// Also tells when SwiftUI has told that a dialog has closed.
  private final class Choice: PageChoice {
    var onClose: () -> Void = {}
    override func close(_ dialog: Int) {
      super.close(dialog)
      onClose()
    }
  }

  private let choice = Choice()

  private func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    LocalizationController(language: .so).text(key, arguments: arguments)
  }

  @MainActor private final class Removed { var pages: [Int] = [] }
  private let removed = Removed()

  private func sheet() async throws -> HostedView {
    let host = try await HostedView {
      Color.clear.sheet(isPresented: .constant(true)) {
        Text(verbatim: "Pages").modifier(
          PageActions(choice: choice, onRetake: { _ in }, onRemove: { removed.pages.append($0) }))
      }
    }
    try await HostedView.wait(for: "the sheet") { host.sheet?.isBeingPresented == false }
    return host
  }

  /// Until the dialog of this page is open and at rest.
  private func opened(_ host: HostedView, page: Int, after old: UIViewController? = nil)
    async throws -> UIViewController
  {
    try await HostedView.wait(for: "the dialog of page \(page)") {
      guard let dialog = host.sheet?.presentedViewController, dialog !== old else { return false }
      return !dialog.isBeingPresented && !dialog.isBeingDismissed
        && host.elements.contains { $0.label == text(.pageMarker, String(page)) }
    }
    return try #require(host.sheet?.presentedViewController)
  }

  @Test(arguments: Moment.allCases, [1, 2])
  func aTapWhileTheDialogClosesOpensTheNext(moment: Moment, page: Int) async throws {
    let host = try await sheet()
    choice.open(1)
    let first = try await opened(host, page: 1)
    var taps = 0
    choice.onClose = {
      guard taps == 0 else { return }
      taps += 1
      switch moment {
      case .whileItGoes: break
      case .whenToldOfIt: choice.open(page)
      case .inTheNextTurn: DispatchQueue.main.async { choice.open(page) }
      }
    }
    #expect(try host.element(text(.pageactionsRemove)).escape())
    if moment == .whileItGoes {
      #expect(host.sheet?.presentedViewController === first)
      choice.open(page)
    }
    let second = try await opened(host, page: page, after: first)
    #expect(taps == 1)

    // And it goes on: the next one is an ordinary tap.
    #expect(try host.element(text(.pageactionsRemove)).escape())
    try await HostedView.wait(for: "the end") { host.sheet?.presentedViewController == nil }
    choice.open(3)
    _ = try await opened(host, page: 3, after: second)
    #expect(removed.pages.isEmpty)
  }

  /// Page 2 is page 1 when page 1 has been removed, so what was tapped before is not opened.
  @Test func aTapBeforeThePageIsRemovedIsForgotten() async throws {
    let host = try await sheet()
    choice.open(1)
    let first = try await opened(host, page: 1)
    try await Task.sleep(for: .milliseconds(1100))
    try host.element(text(.pageactionsRemove)).activate()
    choice.open(2)
    try await HostedView.wait(for: "the removal") { removed.pages == [1] }
    try await HostedView.wait(for: "the end") { host.sheet?.presentedViewController == nil }
    try await Task.sleep(for: .milliseconds(300))
    #expect(host.sheet?.presentedViewController == nil)
    choice.open(1)
    _ = try await opened(host, page: 1, after: first)
  }

  /// P198: a double tap on a photo can reach "Remove this page", which asks nothing.
  @Test func anEarlyRemovalAsksAgain() async throws {
    let host = try await sheet()
    let clock = ContinuousClock()
    let start = clock.now
    choice.open(1)
    let first = try await opened(host, page: 1)
    try await Task.sleep(until: start + .milliseconds(300), clock: clock)
    try host.element(text(.pageactionsRemove)).activate()
    let second = try await opened(host, page: 1, after: first)
    #expect(removed.pages.isEmpty)
    // Counted from when it has opened again.
    try await Task.sleep(for: .milliseconds(1100))
    try host.element(text(.pageactionsRemove)).activate()
    try await HostedView.wait(for: "the removal") { removed.pages == [1] }
    try await HostedView.wait(for: "the end") {
      host.sheet?.presentedViewController !== second && host.sheet?.presentedViewController == nil
    }
  }
}
