import Foundation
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
  var isUnlocked = false
  /// How often a model was made.
  private(set) var starts = 0
  private(set) lazy var start = AppStart(
    notifications: notifications,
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

  // MARK: On the screen

  @Observable final class Phase {
    var value = ScenePhase.background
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

  /// No word of the app while it waits, and the app as soon as it can be. The planted text is
  /// there because the helper waits for something to read.
  @Test func theScreenIsEmptyUntilTheSettingsCanBeRead() async throws {
    let planted = "CANARY-7Q4Z-NOT-LETTER"
    phone.fillSettings()
    start.tryNow()
    let phase = Phase()
    let host = try await HostedView {
      Root(start: start, phase: phase)
        .overlay(alignment: .bottom) { Text(verbatim: planted) }
    }
    #expect(host.elements.map(\.label) == [planted])
    #expect(host.navigation == nil)
    phone.isUnlocked = true
    // Coming to the front is enough.
    phase.value = .active
    try await HostedView.wait(for: "the start screen") { host.navigation != nil }
    try expectStartedAsLeft()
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
