import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The size of an iPhone 17 screen in points, and the parts the system covers.
private enum Screen {
  static let size = CGSize(width: 402, height: 874)
  static let insets = UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)
}

/// Draws `content` as a phone screen at scale 1. The picture is one screen high, or as high as
/// what scrolls in it needs. Content that is too high and does not scroll is an error, because a
/// phone would squeeze it. Only a component, whose state id starts with `components.`, may be
/// higher than a screen without scrolling.
@MainActor func picture(
  _ snapshotCase: SnapshotCase, of id: String = "test.view",
  @ViewBuilder content: (LocalizationController) -> some View
) throws -> Picture {
  let localization = LocalizationController(language: snapshotCase.language)
  let root = content(localization)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    // Inside `localized(by:)`, which would put the language's own direction back.
    .environment(
      \.layoutDirection,
      snapshotCase.isRightToLeft ? .rightToLeft : localization.language.layoutDirection
    )
    .localized(by: localization)
    .environment(\.flashesScrollIndicators, false)
    .transaction { $0.animation = nil }
    // Also makes every good picture opaque, so that one that failed to draw is noticed.
    .background(Color(.bg))

  let scene = try #require(
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
  let window = SnapshotWindow(windowScene: scene)
  window.frame = CGRect(origin: .zero, size: Screen.size)
  // All set, also the usual values, so that these settings of the simulator do not matter.
  // Others still do: Reduce Transparency, Button Shapes and the phone's language.
  window.traitOverrides.userInterfaceStyle = snapshotCase.isDark ? .dark : .light
  window.traitOverrides.preferredContentSizeCategory =
    snapshotCase.isAX5 ? .accessibilityExtraExtraExtraLarge : .large
  window.traitOverrides.layoutDirection =
    snapshotCase.isRightToLeft ? .rightToLeft : .leftToRight
  window.traitOverrides.accessibilityContrast = snapshotCase.isHighContrast ? .high : .normal
  window.traitOverrides.legibilityWeight = .regular
  window.rootViewController = UIHostingController(rootView: root)
  // Core Animation stands still at its first frame.
  window.layer.speed = 0
  window.isHidden = false
  defer {
    window.isHidden = true
    window.rootViewController = nil
    window.windowScene = nil
  }
  try window.fitContent(isComponent: id.hasPrefix("components."))
  // The glass of a bar button varies in the first drawing. In the second it was the same 120 times
  // of 120 (iOS 27.2).
  _ = try window.draw()
  return try window.draw()
}

private final class SnapshotWindow: UIWindow {
  /// The same at every height; the system's own depend on where the window ends.
  override var safeAreaInsets: UIEdgeInsets { Screen.insets }

  /// Gives the window the height at which nothing that scrolls is out of sight.
  func fitContent(isComponent: Bool) throws {
    // The scroll views that had something out of sight. The others do not set the height.
    var scrolling: [UIScrollView] = []
    var change: CGFloat = 0
    // A lazy stack guesses its height until its rows exist, so this takes several steps, and
    // the last ones may go down.
    for _ in 0..<10 {
      layoutIfNeeded()
      scrolling = scrollViews(in: self).filter { scrolling.contains($0) || $0.hiddenHeight >= 1 }
      change = scrolling.map(\.hiddenHeight).max() ?? 0
      if isComponent { change = max(change, squeezedHeight) }
      let height = max(Screen.size.height, (bounds.height + change).rounded(.up))
      if height == bounds.height {
        if !isComponent { try checkThatTheRestFits(beside: scrolling) }
        return
      }
      frame.size.height = height
    }
    throw SnapshotError.cut(by: Int(change))
  }

  /// What does not scroll has one screen, however high the window became for what does.
  private func checkThatTheRestFits(beside scrolling: [UIScrollView]) throws {
    let rest = bounds.height - (scrolling.map(\.visibleHeight).max() ?? 0)
    let excess = max(squeezedHeight, rest - Screen.size.height)
    if excess >= 1 { throw SnapshotError.doesNotScroll(by: Int(excess.rounded(.up))) }
  }

  /// How much higher the content would like to be. A navigation stack does not pass on what its
  /// content would like, so every view controller on the screen is asked.
  private var squeezedHeight: CGFloat {
    func squeezed(_ controller: UIViewController) -> CGFloat {
      guard let view = controller.viewIfLoaded, view.window != nil else { return 0 }
      let wanted = view.sizeThatFits(
        CGSize(width: view.bounds.width, height: .greatestFiniteMagnitude))
      return controller.children.map(squeezed)
        .reduce(max(0, wanted.height - view.bounds.height), max)
    }
    return rootViewController.map(squeezed) ?? 0
  }

  private func scrollViews(in view: UIView) -> [UIScrollView] {
    view.subviews.reduce([view as? UIScrollView].compactMap(\.self)) { $0 + scrollViews(in: $1) }
  }

  func draw() throws -> Picture {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    // `drawHierarchy` makes nothing higher than this. The layers have no such limit, but they
    // lack the glass of the system's own bars: a back button there is white.
    let isTooHigh = bounds.height * traitCollection.displayScale > 8192
    var isComplete = true
    let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
      if isTooHigh {
        layer.render(in: context.cgContext)
      } else {
        isComplete = drawHierarchy(in: bounds, afterScreenUpdates: true)
      }
    }
    guard isComplete, let picture = image.cgImage.map(Picture.init), !picture.isBlankAtTheEnd
    else { throw SnapshotError.noImage }
    return picture
  }
}

extension UIScrollView {
  /// How much of the content is out of sight, or less than 0 when there is room left.
  fileprivate var hiddenHeight: CGFloat { contentSize.height - visibleHeight }

  /// The height that no bar covers.
  fileprivate var visibleHeight: CGFloat {
    bounds.height - adjustedContentInset.top - adjustedContentInset.bottom
  }
}

extension Picture {
  /// The last 40 rows are fully transparent.
  fileprivate var isBlankAtTheEnd: Bool {
    pixels.suffix(40 * width * 4).allSatisfy { $0 == 0 }
  }
}
