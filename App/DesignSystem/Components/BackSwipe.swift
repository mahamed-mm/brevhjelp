import SwiftUI
import UIKit

/// Decides whether the swipe back works on the screen it is in. Hiding the system's back button
/// can switch the swipe off, and does not stop it where there must be no way back.
struct BackSwipe: UIViewControllerRepresentable {
  let isAllowed: Bool

  func makeUIViewController(context: Context) -> Controller {
    Controller()
  }

  func updateUIViewController(_ controller: Controller, context: Context) {
    controller.isAllowed = isAllowed
  }

  /// Answers for the navigation controller's swipes while its screen is the one shown, and gives
  /// them back to the system when the screen goes.
  final class Controller: UIViewController, UIGestureRecognizerDelegate {
    var isAllowed = false {
      didSet {
        guard isAllowed != oldValue, isShown else { return }
        giveBack()
        take()
      }
    }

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
      if #available(iOS 26.0, *), !isAllowed {
        // The swipe that starts anywhere on the screen. The system knows best when it is one
        // and when it is a scroll, so it is only taken to stop it.
        gestures.append(navigationController.interactiveContentPopGestureRecognizer)
      }
      for gesture in gestures.compactMap({ $0 }) {
        taken.append((gesture, gesture.delegate))
        gesture.delegate = self
      }
    }

    private func giveBack() {
      for (gesture, system) in taken where gesture.delegate === self { gesture.delegate = system }
      taken = []
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
      guard let navigationController else { return false }
      return isAllowed && navigationController.viewControllers.count > 1
        && navigationController.transitionCoordinator == nil
    }
  }
}
