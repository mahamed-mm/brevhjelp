import SwiftUI
import Testing
import UIKit
import os

@testable import Brevhjelp

/// The size of an iPhone 17 screen in points, and the parts the system covers.
private enum Screen {
  static let size = CGSize(width: 402, height: 874)
  static let insets = UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)
}

/// Draws `content` as a phone screen at scale 1. The picture is one screen high, or as high as
/// the content needs: nothing scrolls and nothing is cut.
@MainActor func picture(
  _ snapshotCase: SnapshotCase,
  @ViewBuilder content: (LocalizationController) -> some View
) throws -> Picture {
  let localization = LocalizationController(language: snapshotCase.language)
  let missingHeight = MissingHeight(initialState: 0)
  let root = MissingHeightReader(missingHeight: missingHeight) { content(localization) }
    // Inside `localized(by:)`, which would put the language's own direction back.
    .environment(
      \.layoutDirection,
      snapshotCase.isRightToLeft ? .rightToLeft : localization.language.layoutDirection
    )
    .localized(by: localization)
    .transaction { $0.animation = nil }
    // Also makes every good picture opaque, so that one that failed to draw is noticed.
    .background(Color(.bg))

  let scene = try #require(
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
  let window = SnapshotWindow(windowScene: scene)
  window.frame = CGRect(origin: .zero, size: Screen.size)
  // All set, also the usual values, so the simulator's own settings cannot leak in.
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
  try window.growToFit(missingHeight)
  return try window.draw()
}

private final class SnapshotWindow: UIWindow {
  /// The same at every height; the system's own depend on where the window ends.
  override var safeAreaInsets: UIEdgeInsets { Screen.insets }

  /// Makes the window higher until no content is out of sight.
  func growToFit(_ missingHeight: MissingHeight) throws {
    var missing: CGFloat = 0
    // A lazy stack only knows its height once its rows exist, so one step may not be enough.
    for _ in 0..<10 {
      layoutIfNeeded()
      missing = max(missingHeight.withLock { $0 }, hiddenHeight(in: self))
      if missing < 1 { return }
      frame.size.height += missing.rounded(.up)
    }
    throw SnapshotError.cut(by: Int(missing))
  }

  /// How much of the content of the scroll views in `view` is out of sight.
  private func hiddenHeight(in view: UIView) -> CGFloat {
    var hidden: CGFloat = 0
    if let scroll = view as? UIScrollView {
      let insets = scroll.adjustedContentInset
      hidden = scroll.contentSize.height + insets.top + insets.bottom - scroll.bounds.height
    }
    return view.subviews.reduce(hidden) { max($0, hiddenHeight(in: $1)) }
  }

  func draw() throws -> Picture {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    let renderer = UIGraphicsImageRenderer(bounds: bounds, format: format)
    let image = renderer.image { _ in drawHierarchy(in: bounds, afterScreenUpdates: true) }
    guard let drawn = image.cgImage.map(Picture.init) else { throw SnapshotError.noImage }
    guard drawn.isBlankAtTheEnd else { return drawn }
    // A window higher than 2 730 pt (8 192 pixels) comes out empty. This way has no such limit,
    // but it leaves out the glass of the system's own bars: a back button there is white.
    let layerImage = renderer.image { layer.render(in: $0.cgContext) }
    guard let rendered = layerImage.cgImage.map(Picture.init), !rendered.isBlankAtTheEnd else {
      throw SnapshotError.noImage
    }
    return rendered
  }
}

extension Picture {
  /// The last 40 rows are fully transparent.
  fileprivate var isBlankAtTheEnd: Bool {
    pixels.suffix(40 * width * 4).allSatisfy { $0 == 0 }
  }
}

/// How much higher content that does not scroll wants to be.
private typealias MissingHeight = OSAllocatedUnfairLock<CGFloat>

/// Lays its one view out as a screen does, and notes how much higher the view would like to be.
private struct MissingHeightReader: Layout {
  let missingHeight: MissingHeight

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    proposal.replacingUnspecifiedDimensions()
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let ideal = subviews.map {
      $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
    }
    missingHeight.withLock { $0 = (ideal.max() ?? 0) - bounds.height }
    for subview in subviews {
      subview.place(
        at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
        proposal: ProposedViewSize(bounds.size))
    }
  }
}
