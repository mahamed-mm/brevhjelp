import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The whole app in a window of its own, with the system's own navigation. Keep it for as long as
/// the window is used.
@MainActor final class ShownApp {
  let model: AppModel
  let scanner = TestScanner()
  let scene: UIWindowScene
  private let window: UIWindow
  private let host: AppearingHost<Root>
  private let phase = Phase()

  @Observable final class Phase {
    var value = ScenePhase.active
  }

  private struct Root: View {
    let model: AppModel
    let scanner: TestScanner
    let phase: Phase

    var body: some View {
      RootView(model: model)
        .environment(\.documentScanner, scanner.view)
        .environment(\.scenePhase, phase.value)
    }
  }

  init(_ model: AppModel) throws {
    self.model = model
    scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    window = UIWindow(windowScene: scene)
    host = AppearingHost(rootView: Root(model: model, scanner: scanner, phase: phase))
    window.rootViewController = host
    window.isHidden = false
    window.layoutIfNeeded()
  }

  /// What SwiftUI tells the app about its scene. The scene itself stays as it is.
  var scenePhase: ScenePhase {
    get { phase.value }
    set { phase.value = newValue }
  }

  var stack: UINavigationController? {
    func find(_ controller: UIViewController) -> UINavigationController? {
      controller as? UINavigationController ?? controller.children.lazy.compactMap(find).first
    }
    return window.rootViewController.flatMap(find)
  }

  var presented: UIViewController? { window.rootViewController?.presentedViewController }

  /// Until the window has appeared and the system shows what the model says: a screen for each part
  /// of the path over the start screen, and the scan cover or none.
  func settled() async throws {
    try await HostedView.wait(for: "\(model.path), scanner: \(model.showsScanner)") {
      host.hasAppeared && stack?.viewControllers.count == model.path.count + 1
        && stack?.transitionCoordinator == nil
        && (presented != nil) == model.showsScanner
        && presented?.isBeingPresented != true && presented?.isBeingDismissed != true
    }
  }

  /// True while a screen of the stack slides in or out.
  var isMoving: Bool { stack?.transitionCoordinator != nil }

  /// The cover that is drawn with the views of the app. The other one has its own window.
  var isCovered: Bool {
    func covers(_ view: UIView) -> Bool {
      view is PrivacyCoverView || view.subviews.contains(where: covers)
    }
    return covers(window)
  }

  /// True when a finger in the middle of the screen would touch a view of the stack.
  var takesTaps: Bool {
    guard let stack else { return false }
    let middle = CGPoint(x: window.bounds.midX, y: window.bounds.midY)
    return window.hitTest(middle, with: nil)?.isDescendant(of: stack.view) == true
  }
}
