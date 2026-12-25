import SwiftUI
import UIKit

/// The ways back that need UIKit, for the screen it is in: the swipes, and VoiceOver's two-finger
/// scrub. Hiding the system's back button can switch them off, and does not stop the swipes where
/// there must be no way back.
struct BackGestures: UIViewControllerRepresentable {
  let allowsSwipe: Bool
  /// What the scrub does. Where it is nil, what is around the stack is asked, such as a sheet.
  let escape: (() -> Void)?

  func makeUIViewController(context: Context) -> Controller {
    Controller()
  }

  func updateUIViewController(_ controller: Controller, context: Context) {
    controller.allowsSwipe = allowsSwipe
    controller.escape = escape
  }

  /// Answers for the navigation controller while its screen is the one shown, and gives everything
  /// back to the system when the screen goes.
  final class Controller: UIViewController, UIGestureRecognizerDelegate {
    var allowsSwipe = false {
      didSet {
        guard allowsSwipe != oldValue, isShown else { return }
        giveBack()
        take()
      }
    }
    var escape: (() -> Void)?

    private var isShown = false
    /// Each swipe with the delegate the system gave it.
    private var taken: [(UIGestureRecognizer, (any UIGestureRecognizerDelegate)?)] = []

    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      isShown = true
      take()
    }

    override func viewWillDisappear(_ animated: Bool) {
      super.viewWillDisappear(animated)
      isShown = false
      giveBack()
    }

    private func take() {
      guard taken.isEmpty, let navigationController else { return }
      var gestures = [navigationController.interactivePopGestureRecognizer]
      if #available(iOS 26.0, *), !allowsSwipe {
        // The swipe that starts anywhere on the screen. The system knows best when it is one
        // and when it is a scroll, so it is only taken to stop it.
        gestures.append(navigationController.interactiveContentPopGestureRecognizer)
      }
      for gesture in gestures.compactMap({ $0 }) {
        taken.append((gesture, gesture.delegate))
        gesture.delegate = self
      }
      // This view is around the top bar and the page. A SwiftUI action does not reach the title in
      // the bar, and SwiftUI drops it from a page that is only a scroll view. The property can only
      // be set: iOS 27.2 has no getter for it and stops the app.
      navigationController.view.accessibilityPerformEscapeBlock = { [weak self] in
        guard let escape = self?.escape else { return false }
        escape()
        return true
      }
    }

    private func giveBack() {
      for (gesture, system) in taken where gesture.delegate === self { gesture.delegate = system }
      taken = []
      navigationController?.view.accessibilityPerformEscapeBlock = nil
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
      guard let navigationController else { return false }
      return allowsSwipe && navigationController.viewControllers.count > 1
        && navigationController.transitionCoordinator == nil
    }
  }
}
