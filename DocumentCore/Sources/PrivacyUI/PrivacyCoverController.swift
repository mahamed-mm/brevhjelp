import SwiftUI
import UIKit

/// UIKit fallback for the app switcher snapshot (Gate 7 V-F): an overlay
/// window above everything, shown synchronously when the scene deactivates.
@MainActor
public final class PrivacyCoverController {
  public static let shared = PrivacyCoverController()

  private var window: UIWindow?
  private var scene: UIWindowScene?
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

  public func install(in scene: UIWindowScene) {
    observe(object: scene, scene: scene)
  }

  /// Internal seam: observes notifications posted by `object`. Tests pass a
  /// plain object and no scene, so no `UIWindowScene` is needed.
  ///
  /// `queue: nil` runs the block synchronously on the posting thread, before
  /// `post` returns, so the cover is up before UIKit takes the app-switcher
  /// snapshot (L14). With `queue: .main` that only held because the main queue
  /// happens to run inline when posted on the main thread (review T15a). UIKit
  /// posts scene notifications on the main thread; `assumeIsolated` traps if not.
  func observe(object: AnyObject, scene: UIWindowScene?) {
    for token in tokens { center.removeObserver(token) }
    hide()
    self.scene = scene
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
    guard window == nil else { return }
    let newWindow: UIWindow
    if let scene {
      newWindow = UIWindow(windowScene: scene)
    } else {
      newWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
    }
    newWindow.windowLevel = .alert + 1
    let controller = UIViewController()
    controller.view.backgroundColor = .systemBackground
    newWindow.rootViewController = controller
    newWindow.isHidden = false
    window = newWindow
  }

  private func hide() {
    window?.isHidden = true
    window = nil
  }

  /// Test inspection: the overlay window's level and view tree.
  var overlayWindow: UIWindow? { window }
}
