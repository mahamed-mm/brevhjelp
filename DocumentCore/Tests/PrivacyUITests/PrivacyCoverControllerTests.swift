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

  private func make(
    style: PrivacyCoverStyle? = nil, whileInactive: Bool = true
  ) -> (PrivacyCoverController, NotificationCenter, NSObject, Counter) {
    let center = NotificationCenter()
    let counter = Counter()
    let controller = PrivacyCoverController(
      center: center, ignoreSnapshot: { counter.calls += 1 })
    let source = NSObject()
    controller.observe(object: source, scene: nil, style: style) { whileInactive }
    return (controller, center, source, counter)
  }

  @Test func controllerShowsCoverOnWillDeactivate() {
    let (controller, center, source, counter) = make()
    #expect(!controller.isCoverVisible)
    center.post(name: UIScene.willDeactivateNotification, object: source)
    #expect(controller.isCoverVisible)
    // UIKit gives an app no higher level than this. The keyboard is one above it.
    #expect(controller.overlayWindow?.windowLevel == UIWindow.Level(10_000_000))
    #expect(controller.overlayWindow?.isHidden == false)
    #expect(counter.calls == 1)
    center.post(name: UIScene.didActivateNotification, object: source)
    #expect(!controller.isCoverVisible)
  }

  /// The app can say that what is on the screen may be seen while the scene is inactive. In the
  /// background, where the system takes its picture, that does not count.
  @Test(arguments: [true, false])
  func theBackgroundIsAlwaysCovered(whileInactive: Bool) {
    let (controller, center, source, counter) = make(whileInactive: whileInactive)
    center.post(name: UIScene.willDeactivateNotification, object: source)
    #expect(controller.isCoverVisible == whileInactive)
    #expect(counter.calls == (whileInactive ? 1 : 0))
    let first = controller.overlayWindow
    center.post(name: UIScene.didEnterBackgroundNotification, object: source)
    #expect(controller.isCoverVisible)
    #expect(counter.calls == (whileInactive ? 2 : 1))
    if whileInactive { #expect(controller.overlayWindow === first) }
    center.post(name: UIScene.willEnterForegroundNotification, object: source)
    #expect(controller.isCoverVisible == whileInactive)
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

  /// Everything is there when `post` returns: the system may take its picture right after.
  @Test func styledCoverShowsItsTitleAndNothingElse() throws {
    let style = PrivacyCoverStyle(background: .purple, foreground: .yellow, title: "Brevhjelp")
    let (controller, center, source, _) = make(style: style)
    center.post(name: UIScene.willDeactivateNotification, object: source)
    let window = try #require(controller.overlayWindow)
    let cover = try #require(window.rootViewController?.view)
    try expectCover(cover, style: style, title: "Brevhjelp")
    #expect(cover.frame == window.bounds)
  }

  /// The last style wins, and none brings the neutral cover back.
  @Test func installingAgainReplacesTheStyle() throws {
    let (controller, center, source, _) = make(
      style: PrivacyCoverStyle(background: .purple, foreground: .yellow, title: "Brevhjelp"))
    controller.observe(object: source, scene: nil)
    center.post(name: UIScene.willDeactivateNotification, object: source)
    let cover = try #require(controller.overlayWindow?.rootViewController?.view)
    #expect(cover.backgroundColor == .systemBackground)
    #expect(everyView(in: cover) == [cover])
  }

  /// `shared` lives as long as the app: it must not keep a closed window's scene, and the
  /// letter on it, alive.
  @Test func theSceneIsNotKeptAlive() {
    let (controller, _, source, _) = make()
    weak var closed: UIWindowScene?
    autoreleasepool {
      // A scene cannot be made with an initialiser, and nothing here uses it as one.
      let object = class_createInstance(UIWindowScene.self, 0) as AnyObject
      let scene = unsafeDowncast(object, to: UIWindowScene.self)
      closed = scene
      controller.observe(object: source, scene: scene)
      #expect(closed != nil)
    }
    #expect(closed == nil)
  }
}

@MainActor func everyView(in view: UIView) -> [UIView] {
  [view] + view.subviews.flatMap(everyView)
}

/// The colours and the title of the style, in the middle, and nothing that VoiceOver can meet.
@MainActor func expectCover(
  _ cover: UIView, style: PrivacyCoverStyle, title: String,
  sourceLocation: SourceLocation = #_sourceLocation
) throws {
  let views = everyView(in: cover)
  #expect(views.count == 2, "\(views)", sourceLocation: sourceLocation)
  let label = try #require(
    views.compactMap { $0 as? UILabel }.first, sourceLocation: sourceLocation)
  #expect(label.text == title, sourceLocation: sourceLocation)
  #expect(cover.backgroundColor == .purple, sourceLocation: sourceLocation)
  #expect(label.textColor == .yellow, sourceLocation: sourceLocation)
  #expect(label.frame.width > 0 && label.frame.height > 0, sourceLocation: sourceLocation)
  #expect(abs(label.frame.midX - cover.bounds.midX) <= 1, sourceLocation: sourceLocation)
  #expect(abs(label.frame.midY - cover.bounds.midY) <= 1, sourceLocation: sourceLocation)
  #expect(cover.accessibilityElementsHidden, sourceLocation: sourceLocation)
}
