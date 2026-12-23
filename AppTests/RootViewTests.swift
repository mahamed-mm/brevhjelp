import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The model and the system's own navigation, together.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct RootViewTests {
  private let driver: ModelDriver
  private let model: AppModel
  private let scene: UIWindowScene
  private let window: UIWindow

  init() throws {
    driver = try ModelDriver()
    model = driver.readyModel()
    model.settings.historyEnabled = true
    scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    window = UIWindow(windowScene: scene)
    window.rootViewController = UIHostingController(rootView: RootView(model: model))
    window.isHidden = false
    window.layoutIfNeeded()
  }

  private var stack: UINavigationController? {
    func find(_ controller: UIViewController) -> UINavigationController? {
      controller as? UINavigationController ?? controller.children.lazy.compactMap(find).first
    }
    return window.rootViewController.flatMap(find)
  }

  private var presented: UIViewController? { window.rootViewController?.presentedViewController }

  /// Until the system shows what the model says: a screen for each part of the path over the
  /// start screen, and the scan cover or none.
  private func settled() async throws {
    try await HostedView.wait(for: "\(model.path), scanner: \(model.showsScanner)") {
      stack?.viewControllers.count == model.path.count + 1 && stack?.transitionCoordinator == nil
        && (presented != nil) == model.showsScanner
        && presented?.isBeingPresented != true && presented?.isBeingDismissed != true
    }
  }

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

  /// At the pace of a user, who sees each screen before the next tap. The answer may come while
  /// Processing is still on its way in.
  private func showResult() async throws {
    model.startScan()
    try await settled()
    #expect(presented != nil)
    try await driver.advance(model, to: .review)
    #expect(model.path == [.review])
    try await settled()
    model.session?.confirmText()
    #expect(model.path == [.review, .redaction])
    try await settled()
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
    model.startScan()
    try await settled()
    try await driver.advance(model, to: .review)
    try await settled()
    model.session?.confirmText()
    try await settled()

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
    #expect(scene.userActivity == nil)
    // SwiftUI keeps a record of its own, with the name of the window and nothing else.
    let kept = scene.session.stateRestorationActivity?.userInfo ?? [:]
    #expect(kept.keys.allSatisfy { $0 == AnyHashable("com.apple.SwiftUI.sceneID") })
    #expect(stack?.viewControllers.allSatisfy { $0.userActivity == nil } == true)
  }
}
