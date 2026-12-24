import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A double tap on "Continue" must not accept the promise of the next screen, which nobody has read
/// yet.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct FirstScreenTests {
  private let clock = ContinuousClock()

  private func opened(after change: ContinuousClock.Instant, _ isOpen: () -> Bool) async throws {
    try await HostedView.wait(for: "the lock") { !isOpen() }
    try await HostedView.wait(for: "taps again") { isOpen() }
    #expect(clock.now - change >= .milliseconds(500))
  }

  @Test func everyNewFirstScreenTakesNoTapsForAMoment() async throws {
    let driver = try ModelDriver()
    let model = driver.model()
    model.launch()
    let app = try ShownApp(model)
    // The first one of the launch replaces nothing.
    #expect(app.takesTaps)
    let changes: [(AppModel) -> Void] = [
      { $0.chooseLanguage(.so) }, { $0.backToLanguage() }, { $0.chooseLanguage(.nb) },
      { $0.acceptPromise() },
    ]
    for change in changes {
      let start = clock.now
      change(model)
      try await opened(after: start) { app.takesTaps }
    }
    #expect(model.stage == .main)
  }

  /// One change follows another before the lock has ended, as VoiceOver can do it.
  @Test func theLockLastsFromTheLatestChange() async throws {
    let driver = try ModelDriver()
    let model = driver.model()
    let app = try ShownApp(model)
    model.chooseLanguage(.so)
    try await HostedView.wait(for: "the lock") { !app.takesTaps }
    try await Task.sleep(for: .milliseconds(300))
    let start = clock.now
    model.backToLanguage()
    try await opened(after: start) { app.takesTaps }
    // The one that was cut short does not come back.
    try await Task.sleep(for: .milliseconds(300))
    #expect(app.takesTaps)
  }

  /// P196: "I understand" comes to about the place of "Continue", and waits longer than a screen
  /// does, so that a second tap does not accept what nobody has read.
  @Test func iUnderstandWaitsLongerAtTheFirstLaunch() async throws {
    let driver = try ModelDriver()
    let model = driver.model()
    model.chooseLanguage(.so)
    let start = clock.now
    let view = try await HostedView { RootView(model: model).environment(\.scenePhase, .active) }
    try await HostedView.wait(for: "the button") {
      view.elements.contains { $0.identifier == L10nKey.privacyCta.rawValue }
    }
    // The button is pinned over the scrolling page: a finger that it does not take falls through
    // to the page.
    let page = try #require(view.page)
    func isTouched() -> Bool {
      guard
        let button = view.elements.first(where: { $0.identifier == L10nKey.privacyCta.rawValue }),
        let hit = view.touched(x: button.frame.midX, y: button.frame.midY)
      else { return false }
      return !hit.isDescendant(of: page)
    }
    #expect(!isTouched())
    try await HostedView.wait(for: "taps") { isTouched() }
    #expect(clock.now - start >= .milliseconds(1_100))
  }

  // MARK: Without a finger

  @MainActor @Observable final class Pressed {
    var names: [String] = []
  }

  /// Two screens that replace each other, each with its button at the same place.
  private struct TwoScreens: View {
    let pressed: Pressed

    var body: some View {
      NavigationStack {
        let name = pressed.names.isEmpty ? "Continue" : "I understand"
        Button {
          pressed.names.append(name)
        } label: {
          Text(verbatim: name)
        }
      }
      .tapLock(on: pressed.names.count)
    }
  }

  /// VoiceOver and Switch Control press a button in this way, and a keyboard finds it.
  @Test func theLockIsForFingersOnly() async throws {
    let pressed = Pressed()
    let view = try await HostedView { TwoScreens(pressed: pressed) }
    let stack = try #require(view.navigation)
    func isTouched(_ button: HostedView.Element) -> Bool {
      view.touched(x: button.frame.midX, y: button.frame.midY)?.isDescendant(of: stack.view) == true
    }
    let first = try view.element("Continue")
    #expect(isTouched(first))
    first.activate()
    try await HostedView.wait(for: "the next screen") {
      view.elements.contains { $0.label == "I understand" }
    }
    let second = try view.element("I understand")
    #expect(!isTouched(second))
    #expect(second.activate())
    #expect(pressed.names == ["Continue", "I understand"])
    try await HostedView.wait(for: "taps again") { isTouched(second) }
  }
}
