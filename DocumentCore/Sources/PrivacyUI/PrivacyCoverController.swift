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
  private var tokens: [any NSObjectProtocol] = []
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
  public func install(in scene: UIWindowScene, style: PrivacyCoverStyle? = nil) {
    observe(object: scene, scene: scene, style: style)
  }

  /// Internal seam: observes notifications posted by `object`. Tests pass a
  /// plain object and no scene, so no `UIWindowScene` is needed.
  ///
  /// `queue: nil` runs the block synchronously on the posting thread, before
  /// `post` returns, so the cover is up before UIKit takes the app-switcher
  /// snapshot (L14). With `queue: .main` that only held because the main queue
  /// happens to run inline when posted on the main thread (review T15a). UIKit
  /// posts scene notifications on the main thread; `assumeIsolated` traps if not.
  func observe(object: AnyObject, scene: UIWindowScene?, style: PrivacyCoverStyle? = nil) {
    for token in tokens { center.removeObserver(token) }
    hide()
    self.scene = scene
    self.style = style
    tokens = [
      center.addObserver(
        forName: UIScene.willDeactivateNotification, object: object, queue: nil
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.show() }
      },
      center.addObserver(
        forName: UIScene.didActivateNotification, object: object, queue: nil
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.hide() }
      },
    ]
  }

  private func show() {
    ignoreSnapshot()
    // Also when the cover is up already: a window may have come since.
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
    newWindow.isHidden = false
    // Now, not in the next turn of the main queue: the snapshot may come first.
    newWindow.layoutIfNeeded()
    window = newWindow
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
    window?.isHidden = true
    window = nil
    for other in closedWindows.allObjects { other.accessibilityElementsHidden = false }
    closedWindows.removeAllObjects()
  }

  /// Test inspection: the overlay window's level and view tree.
  var overlayWindow: UIWindow? { window }
}
