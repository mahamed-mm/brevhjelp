import Testing
import UIKit

@testable import PrivacyUI

/// These tests run without a `UIWindowScene`: the controller observes a plain
/// object posting the real `UIScene` notification names on a private
/// `NotificationCenter`. They prove the observation, synchronous show, hide,
/// window level and snapshot-ignore call; they do not prove a real scene
/// delivers the notifications (that is the Gate 7 V-F device check).
@MainActor
@Suite struct PrivacyCoverControllerTests {
  final class Counter { var calls = 0 }

  private func make() -> (PrivacyCoverController, NotificationCenter, NSObject, Counter) {
    let center = NotificationCenter()
    let counter = Counter()
    let controller = PrivacyCoverController(
      center: center, ignoreSnapshot: { counter.calls += 1 })
    let source = NSObject()
    controller.observe(object: source, scene: nil)
    return (controller, center, source, counter)
  }

  @Test func controllerShowsCoverOnWillDeactivate() {
    let (controller, center, source, counter) = make()
    #expect(!controller.isCoverVisible)
    center.post(name: UIScene.willDeactivateNotification, object: source)
    #expect(controller.isCoverVisible)
    #expect(controller.overlayWindow?.windowLevel == .alert + 1)
    #expect(controller.overlayWindow?.isHidden == false)
    #expect(counter.calls == 1)
    center.post(name: UIScene.didActivateNotification, object: source)
    #expect(!controller.isCoverVisible)
  }

  @Test func ignoresOtherSources() {
    let (controller, center, source, counter) = make()
    let other = NSObject()
    #expect(other !== source)
    center.post(name: UIScene.willDeactivateNotification, object: other)
    #expect(!controller.isCoverVisible)
    #expect(counter.calls == 0)
  }

  @Test func repeatedDeactivateKeepsOneWindow() {
    let (controller, center, source, _) = make()
    center.post(name: UIScene.willDeactivateNotification, object: source)
    let first = controller.overlayWindow
    center.post(name: UIScene.willDeactivateNotification, object: source)
    #expect(controller.overlayWindow === first)
  }

  @Test func coverHasNoTextSubviews() {
    let (controller, center, source, _) = make()
    center.post(name: UIScene.willDeactivateNotification, object: source)
    func hasText(_ view: UIView) -> Bool {
      view is UILabel || view is UITextView || view is UITextField
        || view.subviews.contains(where: hasText)
    }
    let root = controller.overlayWindow?.rootViewController?.view
    #expect(root != nil)
    #expect(root.map(hasText) == false)
  }
}
