import SwiftUI
import UIKit

/// UIKit fallback for the app switcher snapshot (Gate 7 V-F): an overlay
/// window above everything, shown synchronously when the scene deactivates.
@MainActor
public final class PrivacyCoverController {
  public static let shared = PrivacyCoverController()

  /// The highest an app can have. Only the keyboard's window is above it, by one, so the keyboard
  /// is put away when the cover comes.
  private static let level = UIWindow.Level(10_000_000)

  private var window: UIWindow?
  /// The windows behind the cover that VoiceOver could read before it came, and can again when it
  /// goes. Weak: one may be closed in between.
  private let closedWindows = NSHashTable<UIWindow>.weakObjects()
  /// Weak: this object outlives a closed window, and must not keep the letter on it.
  private weak var scene: UIWindowScene?
  private var style: PrivacyCoverStyle?
  private var whileInactive: @MainActor () -> Bool = { true }
  private var tokens: [any NSObjectProtocol] = []
  /// Tells of the windows that come while the cover is up.
  private var windowToken: (any NSObjectProtocol)?
  private let center: NotificationCenter
  private let ignoreSnapshot: @MainActor () -> Void

  public var isCoverVisible: Bool { window != nil }

  private convenience init() {
    self.init(
      center: .default,
      ignoreSnapshot: { UIApplication.shared.ignoreSnapshotOnNextApplicationLaunch() })
  }

  init(center: NotificationCenter, ignoreSnapshot: @escaping @MainActor () -> Void) {
    self.center = center
    self.ignoreSnapshot = ignoreSnapshot
  }

  /// Without a style the cover is a neutral fill.
  ///
  /// `whileInactive` is asked when the scene becomes inactive, and when it comes back from the
  /// background: false where its windows may be seen, as behind a question of the system. In the
  /// background they are always covered.
  public func install(
    in scene: UIWindowScene, style: PrivacyCoverStyle? = nil,
    whileInactive: @escaping @MainActor () -> Bool = { true }
  ) {
    observe(object: scene, scene: scene, style: style, whileInactive: whileInactive)
    // A scene that connects there has not been active, so no notification brings the cover.
    if scene.activationState == .background { show() }
  }

  /// Internal seam: observes notifications posted by `object`. Tests pass a
  /// plain object and no scene, so no `UIWindowScene` is needed.
  ///
  /// `queue: nil` runs the block synchronously on the posting thread, before
  /// `post` returns, so the cover is up before UIKit takes the app-switcher
  /// snapshot (L14). With `queue: .main` that only held because the main queue
  /// happens to run inline when posted on the main thread (review T15a). UIKit
  /// posts scene notifications on the main thread; `assumeIsolated` traps if not.
  func observe(
    object: AnyObject, scene: UIWindowScene?, style: PrivacyCoverStyle? = nil,
    whileInactive: @escaping @MainActor () -> Bool = { true }
  ) {
    for token in tokens { center.removeObserver(token) }
    hide()
    self.scene = scene
    self.style = style
    self.whileInactive = whileInactive
    let moments: [(Notification.Name, @MainActor (PrivacyCoverController) -> Void)] = [
      (UIScene.willDeactivateNotification, { $0.becameInactive() }),
      (UIScene.didEnterBackgroundNotification, { $0.show() }),
      (UIScene.willEnterForegroundNotification, { $0.becameInactive() }),
      (UIScene.didActivateNotification, { $0.hide() }),
    ]
    tokens = moments.map { name, act in
      center.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
        MainActor.assumeIsolated { if let self { act(self) } }
      }
    }
  }

  /// To be called when the answer of `whileInactive` has changed: the scene may be inactive.
  public func askAgain() {
    guard scene?.activationState == .foregroundInactive else { return }
    becameInactive()
  }

  private func becameInactive() {
    if whileInactive() { show() } else { hide() }
  }

  private func show() {
    ignoreSnapshot()
    // Also when the cover is up already: a window may have moved to the scene since.
    defer { closeWindowsBehind() }
    guard window == nil else { return }
    let newWindow: UIWindow
    if let scene {
      newWindow = UIWindow(windowScene: scene)
    } else {
      // Only in tests: a scene that is gone sends no notification.
      newWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    }
    newWindow.windowLevel = Self.level
    let controller = UIViewController()
    controller.view = PrivacyCoverView(style: style)
    newWindow.rootViewController = controller
    window = newWindow
    windowToken = NotificationCenter.default.addObserver(
      forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: nil
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.closeWindowsBehind() }
    }
    newWindow.isHidden = false
    // Now, not in the next turn of the main queue: the snapshot may come first.
    newWindow.layoutIfNeeded()
  }

  private func closeWindowsBehind() {
    for other in scene?.windows ?? [] where other !== window {
      UIView.performWithoutAnimation { _ = other.endEditing(true) }
      guard !other.accessibilityElementsHidden else { continue }
      other.accessibilityElementsHidden = true
      closedWindows.add(other)
    }
  }

  private func hide() {
    if let windowToken { NotificationCenter.default.removeObserver(windowToken) }
    windowToken = nil
    window?.isHidden = true
    window = nil
    for other in closedWindows.allObjects { other.accessibilityElementsHidden = false }
    closedWindows.removeAllObjects()
  }

  /// Test inspection: the overlay window's level and view tree.
  var overlayWindow: UIWindow? { window }
}
