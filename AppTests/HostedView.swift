import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A view on a phone's screen, as VoiceOver meets it.
@MainActor struct HostedView {
  /// The size of a screen, and how much of it the system covers.
  struct Screen: Sendable {
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat

    static let iPhone17 = Screen(size: CGSize(width: 402, height: 874), top: 62, bottom: 34)

    /// What is between the safe areas.
    var room: CGRect {
      CGRect(x: 0, y: top, width: size.width, height: size.height - top - bottom)
    }
  }

  static let size = Screen.iPhone17.size

  private let window: UIWindow

  init(
    language: AppLanguage = .so, textSize: UIContentSizeCategory = .large,
    on screen: Screen = .iPhone17, @ViewBuilder _ content: () -> some View
  ) async throws {
    try Self.turnAccessibilityOn()
    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let window = ScreenWindow(windowScene: scene)
    window.insets = UIEdgeInsets(top: screen.top, left: 0, bottom: screen.bottom, right: 0)
    window.frame = CGRect(origin: .zero, size: screen.size)
    self.window = window
    window.traitOverrides.preferredContentSizeCategory = textSize
    let host = AppearingHost(
      rootView: content().localized(by: LocalizationController(language: language)))
    window.rootViewController = host
    // The view in it still keeps clear of what the phone that the tests run on covers at the top.
    window.rootViewController?.additionalSafeAreaInsets.top = screen.top - window.ownTop
    window.isHidden = false
    window.layoutIfNeeded()
    try #require(window.rootViewController?.view.safeAreaInsets == window.insets)
    // SwiftUI builds its elements in later turns of the main queue.
    var last: [String] = []
    try await Self.wait(for: "elements that stay the same") {
      guard host.hasAppeared else { return false }
      let current = elements.map { "\($0.label) \($0.frame)" }
      defer { last = current }
      return !current.isEmpty && current == last
    }
  }

  /// Lets the main queue run until `condition` holds, for ten seconds at most.
  static func wait(
    for what: String, sourceLocation: SourceLocation = #_sourceLocation,
    until condition: () -> Bool
  ) async throws {
    let end = ContinuousClock.now + .seconds(10)
    while !condition() {
      try #require(
        ContinuousClock.now < end, "waited ten seconds for \(what)", sourceLocation: sourceLocation)
      try await Task.sleep(for: .milliseconds(10))
    }
  }

  /// The reader changes the text size while the view is shown.
  func setTextSize(_ size: DynamicTypeSize) {
    window.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(size)
  }

  /// The sheet over the view.
  var sheet: UIViewController? { window.rootViewController?.presentedViewController }

  /// Scrolls the sheet to its start or its end.
  func scrollSheet(toEnd: Bool) throws {
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    let page = try #require(sheet?.view.flatMap(find))
    let end = page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height
    let start = -page.adjustedContentInset.top
    page.contentOffset.y = toEnd ? max(end, start) : start
    window.layoutIfNeeded()
  }

  /// Whether there is anything dark in each row of points of a part of the screen, from the top.
  func inkedRows(in area: CGRect) -> [Bool] {
    let (width, height) = (Int(area.width), Int(area.height))
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let image = UIGraphicsImageRenderer(bounds: area, format: format).image { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
    var gray = [UInt8](repeating: 255, count: width * height)
    CGContext(
      data: &gray, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?
      .draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
    return (0..<height).map { row in
      gray[(row * width)..<((row + 1) * width)].contains { $0 < 100 }
    }
  }

  /// The page of the screen that is shown, when it scrolls.
  var page: UIScrollView? {
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    return navigation?.topViewController?.view.flatMap(find)
  }

  /// The view that a finger there would touch.
  func touched(x: CGFloat, y: CGFloat) -> UIView? {
    window.hitTest(CGPoint(x: x, y: y), with: nil)
  }

  /// Everything VoiceOver can stop at, in its order.
  var elements: [Element] {
    window.layoutIfNeeded()
    func elements(in node: NSObject) -> [Element] {
      if node.isAccessibilityElement { return [Element(node: node)] }
      let listed = node.accessibilityElements as? [NSObject] ?? []
      return (listed.isEmpty ? (node as? UIView)?.subviews ?? [] : listed)
        .flatMap(elements)
    }
    return elements(in: window)
  }

  /// The one element there is.
  func onlyElement(sourceLocation: SourceLocation = #_sourceLocation) throws -> Element {
    let all = elements
    try #require(all.count == 1, "\(all.map(\.label))", sourceLocation: sourceLocation)
    return all[0]
  }

  func element(_ label: String, sourceLocation: SourceLocation = #_sourceLocation) throws
    -> Element
  {
    try #require(
      elements.first { $0.label == label }, "\(elements.map(\.label))",
      sourceLocation: sourceLocation)
  }

  /// The navigation controller of a `NavigationStack` in the view, or in a sheet over it.
  var navigation: UINavigationController? {
    func find(_ controller: UIViewController) -> UINavigationController? {
      controller as? UINavigationController
        ?? (controller.children + [controller.presentedViewController].compactMap(\.self))
        .lazy.compactMap(find).first
    }
    return window.rootViewController.flatMap(find)
  }

  /// What the views on the screen react to, besides being buttons: menus, selection and so on.
  var interactions: [any UIInteraction] {
    func interactions(in view: UIView) -> [any UIInteraction] {
      view.interactions + view.subviews.flatMap(interactions)
    }
    return interactions(in: window)
  }

  /// Everything on the screen, as an image that can be compared.
  var picture: Data {
    UIGraphicsImageRenderer(bounds: window.bounds).pngData { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
  }

  /// The colour on the screen there, as red, green, blue and alpha.
  func pixel(x: CGFloat, y: CGFloat) -> [UInt8] {
    var pixel: [UInt8] = [0, 0, 0, 0]
    let image = UIGraphicsImageRenderer(bounds: CGRect(x: x, y: y, width: 1, height: 1)).image {
      _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
    CGContext(
      data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
      .draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return pixel
  }

  /// From where to where the row `y` is dark.
  func dark(y: CGFloat) -> ClosedRange<Int>? {
    let width = Int(window.bounds.width)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let row = CGRect(x: 0, y: y.rounded(.down), width: window.bounds.width, height: 1)
    let image = UIGraphicsImageRenderer(bounds: row, format: format).image { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
    var gray = [UInt8](repeating: 255, count: width)
    CGContext(
      data: &gray, width: width, height: 1, bitsPerComponent: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?
      .draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: 1))
    guard let first = gray.firstIndex(where: { $0 < 100 }),
      let last = gray.lastIndex(where: { $0 < 100 })
    else { return nil }
    return first...last
  }

  struct Element {
    fileprivate let node: NSObject

    @MainActor var label: String { node.accessibilityLabel ?? "" }
    @MainActor var value: String { node.accessibilityValue ?? "" }
    @MainActor var hint: String { node.accessibilityHint ?? "" }
    @MainActor var identifier: String? {
      // SwiftUI's elements have one without saying that they do.
      let name = #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier)
      return node.responds(to: name)
        ? node.perform(name)?.takeUnretainedValue() as? String : nil
    }
    @MainActor var traits: UIAccessibilityTraits { node.accessibilityTraits }
    @MainActor var frame: CGRect { node.accessibilityFrame }

    /// The language each part of the label is spoken in, as "nb-Latn-NO".
    @MainActor var spokenLanguages: [String] {
      node.accessibilityAttributedLabel?.spokenLanguages ?? []
    }

    /// The same for the value.
    @MainActor var valueLanguages: [String] {
      node.accessibilityAttributedValue?.spokenLanguages ?? []
    }

    /// The names of the groups it is in, from the inside. VoiceOver says one when it enters it.
    @MainActor var groups: [String] {
      var names: [String] = []
      var next = node.value(forKey: "accessibilityContainer") as? NSObject
      while let group = next {
        if let name = group.accessibilityLabel, !name.isEmpty { names.append(name) }
        next =
          group.value(forKey: "accessibilityContainer") as? NSObject
          ?? (group as? UIResponder)?.next
      }
      return names
    }

    /// A double tap.
    @MainActor @discardableResult func activate() -> Bool { node.accessibilityActivate() }

    /// A two-finger scrub: the element and what is around it are asked until one handles it.
    @MainActor func escape() -> Bool {
      var next: NSObject? = node
      while let current = next {
        if current.accessibilityPerformEscape() { return true }
        next =
          current.value(forKey: "accessibilityContainer") as? NSObject
          ?? (current as? UIResponder)?.next
      }
      return false
    }
  }

  /// Neither UIKit nor SwiftUI tells what VoiceOver would meet until an assistive technology
  /// runs. This is the switch XCUITest uses; it has no public name. Test code only.
  private static func turnAccessibilityOn() throws {
    let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
    let function = try #require(dlsym(library, "_AXSSetAutomationEnabled"))
    unsafeBitCast(function, to: (@convention(c) (Int32) -> Void).self)(1)
  }
}

/// Knows when its window has appeared. Until then, about a tenth of a second, a `NavigationStack`
/// moves without a slide. A test would wait in vain for the slide, or change the path again and
/// again within a few frames, which no user can and SwiftUI does not always follow.
final class AppearingHost<Content: View>: UIHostingController<Content> {
  private(set) var hasAppeared = false

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    hasAppeared = true
  }
}

/// Has the safe areas of the screen it stands for, whatever phone the tests run on.
private final class ScreenWindow: UIWindow {
  var insets = UIEdgeInsets.zero
  override var safeAreaInsets: UIEdgeInsets { insets }
  var ownTop: CGFloat { super.safeAreaInsets.top }
}

extension NSAttributedString {
  /// The language each part is spoken in, as "nb-Latn-NO".
  var spokenLanguages: [String] {
    var languages: [String] = []
    enumerateAttribute(
      .accessibilitySpeechLanguage, in: NSRange(location: 0, length: length)
    ) { value, _, _ in
      if let language = value as? String { languages.append(language) }
    }
    return languages
  }
}
