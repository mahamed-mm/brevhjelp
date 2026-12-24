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

  // MARK: "Remove this page", too early (P198)

  /// Presses "Remove this page" so long after the dialog came, `times` times in one turn. The dialog
  /// may still be coming in then.
  private func pressRemove(
    at milliseconds: Int, times: Int = 1, in host: HostedView, after old: UIViewController?
  ) async throws -> UIViewController {
    try await HostedView.wait(for: "the dialog") {
      guard let dialog = host.sheet?.presentedViewController, dialog !== old else { return false }
      return host.elements.contains { $0.label == text(.pageactionsRemove) }
    }
    let came = ContinuousClock.now
    let dialog = try #require(host.sheet?.presentedViewController)
    try await Task.sleep(until: came + .milliseconds(milliseconds), clock: .continuous)
    let button = try host.element(text(.pageactionsRemove))
    for _ in 0..<times { button.activate() }
    return dialog
  }

  /// Longer than any dialog needs to come.
  private func nothingComes(_ host: HostedView) async throws {
    try await HostedView.wait(for: "the end") { host.sheet?.presentedViewController == nil }
    let end = ContinuousClock.now + .milliseconds(1200)
    while ContinuousClock.now < end {
      try #require(host.sheet?.presentedViewController == nil)
      try await Task.sleep(for: .milliseconds(20))
    }
  }

  /// A double tap on a photo can reach the button, which asks nothing. Each number is a press,
  /// counted from the moment its dialog came.
  @Test(arguments: [[], [300], [800], [300, 800]])
  func aPressInTheFirstSecondAsksAgain(presses: [Int]) async throws {
    let host = try await sheet()
    choice.open(1)
    var shown: UIViewController?
    for milliseconds in presses {
      shown = try await pressRemove(at: milliseconds, in: host, after: shown)
      let pressed = ContinuousClock.now
      try await HostedView.wait(for: "the dialog again") {
        let dialog = host.sheet?.presentedViewController
        return dialog != nil && dialog !== shown || !removed.pages.isEmpty
      }
      let came = pressed.duration(to: .now)
      try #require(removed.pages.isEmpty, "removed \(came) after the press")
      #expect(came >= .milliseconds(480), "\(came)")
      try await HostedView.wait(for: "its page") {
        host.elements.contains { $0.label == text(.pageMarker, "1") }
      }
    }
    _ = try await pressRemove(at: 1100, times: 2, in: host, after: shown)
    try await HostedView.wait(for: "the removal") { !removed.pages.isEmpty }
    try await nothingComes(host)
    #expect(removed.pages == [1])
  }

  @Test func aDialogRemovesOnePageAtMost() async throws {
    let host = try await sheet()
    choice.open(1)
    _ = try await opened(host, page: 1)
    try await Task.sleep(for: .milliseconds(1100))
    for _ in 0..<2 { choice.confirm(1) { removed.pages.append($0) } }
    #expect(removed.pages == [1])
  }

  @Test func cancelIsNeverTooEarly() async throws {
    let host = try await sheet()
    choice.open(1)
    _ = try await opened(host, page: 1)
    #expect(try host.element(text(.pageactionsRemove)).escape())
    try await nothingComes(host)
    #expect(choice.page == nil)
    #expect(removed.pages.isEmpty)
  }

  /// The work of the button can come when the pages were left, or a page was taken again.
  @Test(arguments: [true, false])
  func aLateAnswerDoesNothing(isLeft: Bool) async throws {
    choice.open(1)
    if isLeft { choice.end() } else { choice.forgetWaiting() }
    choice.close(choice.dialog)
    choice.confirm(1) { removed.pages.append($0) }
    try await Task.sleep(for: .milliseconds(800))
    #expect(choice.page == nil)
    #expect(removed.pages.isEmpty)
  }

  /// Another page is tapped after the early press: its dialog comes, and the first does not follow.
  @Test func aNewerTapWinsOverAnEarlyPress() async throws {
    choice.open(1)
    choice.confirm(1) { removed.pages.append($0) }
    choice.open(2)
    choice.close(choice.dialog)
    #expect(choice.page == 2)
    try await Task.sleep(for: .milliseconds(800))
    #expect(choice.page == 2)
    choice.close(choice.dialog)
    #expect(choice.page == nil)
    #expect(removed.pages.isEmpty)
  }
}
