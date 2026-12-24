import Foundation
import OSLog
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A phone that was restarted and not unlocked since: the settings are there, but whoever reads
/// them finds nothing. No test can restart a real one.
@MainActor private final class RestartedPhone {
  let test: TestDependencies
  /// What the app reads and writes while the phone is locked.
  let unreadable: TestDependencies
  let notifications = NotificationCenter()
  let clock = HeldClock()
  var isUnlocked = false
  /// How often a model was made.
  private(set) var starts = 0
  private(set) lazy var start = AppStart(
    notifications: notifications, clock: clock,
    isProtectedDataAvailable: { [unowned self] in isUnlocked },
    makeModel: { [unowned self] in
      starts += 1
      var dependencies = test.dependencies()
      if !isUnlocked { dependencies.defaults = unreadable.defaults }
      let model = AppModel(dependencies: dependencies)
      model.launch()
      return model
    })

  init() throws {
    test = try TestDependencies()
    unreadable = try TestDependencies()
  }

  /// Someone has used the app, and keeps letters.
  func fillSettings() {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .nb
    settings.promiseSeen = true
    settings.historyEnabled = true
    settings.aiSheetSeen = true
    let counters = UsageCounters(defaults: test.defaults) { .now }
    counters.addOnce(.languageSelect)
    counters.addOnce(.privacyPromise)
    counters.addOnce(.cameraPrimer)
    counters.add(.scans)
    counters.add(.scans)
  }

  func tellThatItIsUnlocked() {
    notifications.post(
      name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
  }
}

/// The time limit only ends a test that would wait for ever; nothing is concluded from time.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct AppStartTests {
  private let phone: RestartedPhone
  private var start: AppStart { phone.start }

  init() throws { phone = try RestartedPhone() }

  private func expectStartedAsLeft() throws {
    let model = try #require(start.model)
    #expect(phone.starts == 1)
    #expect(model.stage == .main)
    #expect(model.l10n.language == .nb)
    #expect(model.settings.promiseSeen)
    #expect(model.settings.aiSheetSeen)
    #expect(model.settings.historyEnabled)
    #expect(model.history.isOn)
    #expect(model.counters.total(.scans) == 2)
  }

  /// A new app does not wait: the first screen is there when the system has launched it.
  @Test func aNewAppStartsAtOnce() throws {
    phone.isUnlocked = true
    start.tryNow()
    #expect(try #require(start.model).stage == .language)
  }

  @Test func anUnlockedPhoneStartsAsTheUserLeftIt() throws {
    phone.fillSettings()
    phone.isUnlocked = true
    start.tryNow()
    try expectStartedAsLeft()
  }

  /// The system can start the app and end it again without the user.
  @Test func nothingIsDecidedOrWrittenWhileLocked() throws {
    phone.fillSettings()
    let before = phone.test.stored as NSDictionary
    let page = phone.test.scratch.appending(path: "page.jpg")
    try Data("CANARY-7Q4Z-NOT-LETTER".utf8).write(to: page)
    start.tryNow()
    start.tryNow()
    #expect(start.model == nil)
    #expect(phone.starts == 0)
    #expect(phone.unreadable.stored.isEmpty)
    #expect(before.isEqual(to: phone.test.stored))
    #expect(FileManager.default.fileExists(atPath: page.path))
  }

  /// `tryNow()` is what the app calls when it comes to the front.
  @Test func theFrontBeforeTheNotification() throws {
    phone.fillSettings()
    start.tryNow()
    start.tryNow()
    #expect(start.model == nil)
    phone.isUnlocked = true
    phone.tellThatItIsUnlocked()
    try expectStartedAsLeft()
  }

  @Test func theNotificationBeforeTheFront() throws {
    phone.fillSettings()
    start.tryNow()
    phone.isUnlocked = true
    phone.tellThatItIsUnlocked()
    let model = start.model
    start.tryNow()
    phone.tellThatItIsUnlocked()
    try expectStartedAsLeft()
    #expect(start.model === model)
  }

  /// The notification may have come while nobody listened.
  @Test func theFrontWithoutANotification() throws {
    phone.fillSettings()
    start.tryNow()
    phone.isUnlocked = true
    start.tryNow()
    try expectStartedAsLeft()
  }

  @Test func aNewAppThatStartedLockedShowsItsFirstLaunch() throws {
    start.tryNow()
    #expect(start.model == nil)
    phone.isUnlocked = true
    phone.tellThatItIsUnlocked()
    let model = try #require(start.model)
    #expect(model.stage == .language)
    #expect(model.counters.total(.languageSelect) == 1)
    model.chooseLanguage(.so)
    #expect(model.stage == .promise)
    #expect(phone.unreadable.stored.isEmpty)
  }

  @Test func theFirstWriteAfterUnlockingKeepsTheRest() throws {
    phone.fillSettings()
    var expected = phone.test.stored
    start.tryNow()
    phone.isUnlocked = true
    phone.tellThatItIsUnlocked()
    let model = try #require(start.model)
    #expect((expected as NSDictionary).isEqual(to: phone.test.stored))
    model.open(.settings)
    model.open(.language)
    model.chooseLanguage(.en)
    model.counters.add(.scans)
    expected["language"] = "en"
    expected["count.scans"] = 3
    #expect((expected as NSDictionary).isEqual(to: phone.test.stored))
  }

  /// Not when the first screen asks: that would be a moment later.
  @Test func theDelegateStartsTheAppAtTheLaunch() {
    phone.isUnlocked = true
    let delegate = AppDelegate(start: start)
    #expect(start.model == nil)
    #expect(delegate.application(.shared, didFinishLaunchingWithOptions: nil))
    #expect(start.model != nil)
    #expect(phone.starts == 1)
  }

  /// The one sign on a real phone that the case has occurred. Not again for each question.
  @Test func aWaitIsLoggedOnceAndAnOrdinaryStartIsNot() throws {
    func lines() throws -> [String] {
      try OSLogStore(scope: .currentProcessIdentifier).getEntries()
        .compactMap { $0 as? OSLogEntryLog }
        .filter { $0.category == "AppStart" }
        .map(\.composedMessage)
    }
    let before = try lines().count
    start.tryNow()
    start.tryNow()
    #expect(try lines().dropFirst(before) == ["start waited for protected data"])
    let other = try RestartedPhone()
    other.isUnlocked = true
    other.start.tryNow()
    #expect(try lines().count == before + 1)
  }

  // MARK: On the screen

  @Observable final class Phase {
    var value: ScenePhase
    init(_ value: ScenePhase) { self.value = value }
  }

  /// A view of its own, so that a change of the phase reaches the screen.
  private struct Root: View {
    let start: AppStart
    let phase: Phase

    var body: some View {
      StartView(start: start) { RootView(model: $0) }
        .environment(\.scenePhase, phase.value)
    }
  }

  private static let planted = "CANARY-7Q4Z-NOT-LETTER"

  /// The planted text is there because the helper waits for something to read.
  private func show(_ phase: Phase) async throws -> HostedView {
    try await HostedView {
      Root(start: start, phase: phase)
        .overlay(alignment: .bottom) { Text(verbatim: Self.planted) }
    }
  }

  /// The next question of the app, a quarter of a second after the one before.
  private func quarterOfASecond() async throws {
    try await HostedView.wait(for: "the app to wait") { phone.clock.sleepers == 1 }
    phone.clock.advance(by: .milliseconds(250))
  }

  /// Three seconds in front of a user, and not earlier.
  private func expectStartAfterThreeSeconds() async throws {
    for _ in 1...11 { try await quarterOfASecond() }
    try await HostedView.wait(for: "the app to wait") { phone.clock.sleepers == 1 }
    #expect(start.model == nil)
    phone.clock.advance(by: .milliseconds(249))
    #expect(phone.clock.sleepers == 1)
    phone.clock.advance(by: .milliseconds(1))
    try await HostedView.wait(for: "the app") { start.model != nil }
    #expect(phone.starts == 1)
  }

  /// No word of the app while it waits, and the app as soon as it can be.
  @Test func theScreenIsEmptyUntilTheSettingsCanBeRead() async throws {
    phone.fillSettings()
    start.tryNow()
    let phase = Phase(.background)
    let host = try await show(phase)
    #expect(host.elements.map(\.label) == [Self.planted])
    #expect(host.navigation == nil)
    phone.isUnlocked = true
    // Coming to the front is enough.
    phase.value = .active
    try await HostedView.wait(for: "the start screen") { host.navigation != nil }
    try expectStartedAsLeft()
  }

  /// Launched while the phone was locked again: it starts when it is shown, before it is active.
  @Test func aScreenThatIsShownAsksByItself() async throws {
    phone.fillSettings()
    start.tryNow()
    phone.isUnlocked = true
    let host = try await show(Phase(.inactive))
    try await HostedView.wait(for: "the start screen") { host.navigation != nil }
    try expectStartedAsLeft()
    #expect(phone.clock.sleepers == 0)
  }

  /// The answer comes late, and nothing tells of it.
  @Test func anActiveScreenGoesOnAsking() async throws {
    phone.fillSettings()
    start.tryNow()
    let host = try await show(Phase(.active))
    try await quarterOfASecond()
    try await HostedView.wait(for: "the app to wait") { phone.clock.sleepers == 1 }
    #expect(start.model == nil)
    phone.isUnlocked = true
    try await quarterOfASecond()
    try await HostedView.wait(for: "the start screen") { host.navigation != nil }
    try expectStartedAsLeft()
    // Nothing goes on waiting behind the app.
    phone.clock.advance(by: .seconds(10))
    #expect(phone.clock.sleepers == 0)
    #expect(phone.starts == 1)
  }

  @Test func anActiveScreenStartsAfterThreeSeconds() async throws {
    start.tryNow()
    let host = try await show(Phase(.active))
    try await expectStartAfterThreeSeconds()
    try await HostedView.wait(for: "the first screen") { host.navigation != nil }
    phone.isUnlocked = true
    phone.tellThatItIsUnlocked()
    #expect(phone.starts == 1)
  }

  /// Time counts only in front of a user, and from the start each time.
  @Test(arguments: [ScenePhase.inactive, .background])
  func timeAloneStartsNothing(phase notActive: ScenePhase) async throws {
    let phase = Phase(.active)
    let host = try await show(phase)
    for _ in 1...8 { try await quarterOfASecond() }
    try await HostedView.wait(for: "the app to wait") { phone.clock.sleepers == 1 }
    phase.value = notActive
    try await HostedView.wait(for: "the end of the wait") { phone.clock.sleepers == 0 }
    phone.clock.advance(by: .seconds(60))
    #expect(start.model == nil)
    #expect(phone.starts == 0)
    #expect(host.elements.map(\.label) == [Self.planted])
    phase.value = .active
    try await expectStartAfterThreeSeconds()
  }

  /// The app that runs these tests was started by the system, through its delegate.
  @Test func theRealAppHasStarted() async throws {
    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let window = try #require((scene.delegate as? any UIWindowSceneDelegate)?.window ?? nil)
    func hasStack(_ controller: UIViewController) -> Bool {
      controller is UINavigationController || controller.children.contains(where: hasStack)
    }
    try await HostedView.wait(for: "the app's own screen") {
      window.rootViewController.map(hasStack) == true
    }
  }
}
