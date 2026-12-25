import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The model and the system's own navigation, together.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct RootViewTests {
  private let driver: ModelDriver
  private let app: ShownApp
  private var model: AppModel { app.model }
  private var stack: UINavigationController? { app.stack }
  private var presented: UIViewController? { app.presented }

  init() throws {
    driver = try ModelDriver()
    app = try ShownApp(driver.readyModel())
    model.settings.historyEnabled = true
    // The sheet that comes with the first result is not part of the path.
    model.settings.aiSheetSeen = true
  }

  private func settled() async throws { try await app.settled() }

  @Test func everyPageHasAScreen() async throws {
    try await settled()
    model.open(.settings)
    for page in [Route.language, .support, .privacyPolicy, .aiInfo, .about] {
      model.open(page)
      #expect(model.path == [.settings, page])
      try await settled()
      model.back(from: page)
      try await settled()
    }
    model.back(from: .settings)
    model.open(.history)
    model.open(.saved(UUID()))
    #expect(model.path.count == 2)
    try await settled()
  }

  /// The swipe from the edge takes a screen away and tells nobody but the path.
  @Test func aScreenTheSystemTakesAwayIsGoneInTheModel() async throws {
    model.open(.settings)
    model.open(.about)
    try await settled()
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
    try await settled()
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "the start screen") { model.path == [] }
    try await settled()
  }

  /// At the pace of a user, who sees each screen before the next tap.
  private func showPreview() async throws {
    model.startScan()
    try await settled()
    #expect(presented != nil)
    try await driver.advance(model, to: .review)
    #expect(model.path == [.review])
    try await settled()
    model.session?.confirmText()
    #expect(model.path == [.review, .redaction])
    try await settled()
  }

  /// The answer may come while Processing is still on its way in.
  private func showResult() async throws {
    try await showPreview()
    try await driver.send(model, answer: .success(ModelDriver.result))
    #expect(model.path == [.result])
    try await settled()
  }

  @Test func aLetterGoesThroughItsScreens() async throws {
    try await showResult()
    // "Scan again" takes the result away and opens the scanner at once.
    model.scanAgain()
    try await settled()
    #expect(presented != nil)
    model.endSession()
    try await settled()
    try await showResult()
    model.endSession()
    try await settled()
  }

  @Test func aLetterGoesBackByTheSwipe() async throws {
    try await showPreview()
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "the review") { model.session?.step == .review }
    try await settled()
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "the pages") { model.session?.step == .pages }
    try await settled()
    #expect(presented != nil)
    #expect(model.session?.pages.count == 1)
    model.endSession()
    try await settled()

    try await showResult()
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "the end of the letter") { model.session == nil }
    try await settled()
  }

  /// `back: nil` blocks the swipe once Processing has appeared, and not while it slides in.
  @Test(arguments: [ScanSession.Step.sending, .failed], [true, false])
  func aProcessingTakenAwayIsLeft(step: ScanSession.Step, slidesIn: Bool) async throws {
    try await showPreview()
    let sending = Task { await model.send() }
    let call = try await driver.explainer.calls.next()
    if step == .failed {
      call.answer(.failure(.service))
      await sending.value
    }
    #expect(model.session?.step == step)
    if slidesIn {
      try await HostedView.wait(for: "the slide") {
        app.isMoving && stack?.viewControllers.count == 4
      }
    } else {
      try await settled()
    }
    stack?.popViewController(animated: false)
    try await HostedView.wait(for: "the preview") { model.session?.step == .redaction }
    try await settled()
    #expect(model.path == [.review, .redaction])
    if step == .sending {
      call.answer(.success(ModelDriver.result))
      await sending.value
      #expect(driver.explainer.calls.cancelled == 1)
      #expect(model.session?.step == .redaction)
    }
    // The letter is still there and can be sent.
    try await driver.send(model, answer: .success(ModelDriver.result))
    try await settled()
    #expect(model.path == [.result])
  }

  /// The words of the screens, which the app's own do not have yet.
  private struct NamedScreens: View {
    @Bindable var model: AppModel

    var body: some View {
      NavigationStack(path: $model.path) {
        Text(verbatim: "start").navigationDestination(for: Route.self) { route in
          Text(verbatim: "\(route)")
        }
      }
    }
  }

  /// "Delete this" on a result: the system draws the list where the result was, without a slide.
  @Test func theListTakesThePlaceOfADeletedResult() async throws {
    let model = try await driver.model(in: .finished)
    let view = try await HostedView { NamedScreens(model: model) }
    func words() -> [String] { view.elements.map(\.label).filter { $0 != "Back" } }
    try await HostedView.wait(for: "the result") { words() == ["result"] }
    model.letterDeleted(from: .result)
    try await HostedView.wait(for: "the list") { words() == ["history"] }
    #expect(view.navigation?.viewControllers.count == 2)
    #expect(view.navigation?.transitionCoordinator == nil)
    view.navigation?.popViewController(animated: false)
    try await HostedView.wait(for: "the start screen") { words() == ["start"] }
    #expect(model.path == [])
  }

  @Test func theAppLooksAtTheCameraWhenItIsInUseAgain() async throws {
    driver.test.camera.status = .denied
    model.startScan()
    try await settled()
    #expect(model.path == [.cameraDenied])
    app.scenePhase = .inactive
    try await HostedView.wait(for: "the scene") { app.isCovered }
    driver.test.camera.status = .granted
    #expect(model.path == [.cameraDenied])
    app.scenePhase = .active
    try await HostedView.wait(for: "the start screen") { model.path == [] }
    #expect(model.cameraWasTurnedOn)
    try await settled()
  }

  /// Only the step opens and closes the scan cover.
  @Test func theScanCoverCannotBeTakenAway() async throws {
    model.startScan()
    try await settled()
    try await driver.advance(model, to: .pages)
    #expect(presented?.accessibilityPerformEscape() != true)
    try await settled()
    #expect(model.session?.step == .pages)
  }

  /// The one cover of the app is on the scene, in the app's own look.
  @Test func theCoverIsReady() throws {
    let shared = PrivacyCoverController.shared
    #expect(!shared.isCoverVisible)
    let scene = app.scene
    NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: scene)
    defer {
      NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
    }
    let cover = try #require(shared.overlayWindow)
    #expect(cover.windowScene === scene)
    let title = try #require(cover.rootViewController?.view.subviews.first as? UILabel)
    #expect(title.text == "Brevhjelp")
    #expect(title.window === cover)
  }

  /// Nothing about a letter is left with the system for the next launch.
  @Test func theSystemKeepsNoState() async throws {
    try await showResult()
    #expect(!(Route.result is any Encodable))
    #expect(app.scene.userActivity == nil)
    // SwiftUI keeps a record of its own, with the name of the window and nothing else.
    let kept = app.scene.session.stateRestorationActivity?.userInfo ?? [:]
    #expect(kept.keys.allSatisfy { $0 == AnyHashable("com.apple.SwiftUI.sceneID") })
    #expect(stack?.viewControllers.allSatisfy { $0.userActivity == nil } == true)
  }
}
