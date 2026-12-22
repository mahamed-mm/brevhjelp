import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A view on an iPhone 17 screen, as VoiceOver meets it.
@MainActor struct HostedView {
  static let size = CGSize(width: 402, height: 874)

  private let window: UIWindow

  init(
    language: AppLanguage = .so, textSize: UIContentSizeCategory = .large,
    @ViewBuilder _ content: () -> some View
  ) async throws {
    try Self.turnAccessibilityOn()
    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    window = UIWindow(windowScene: scene)
    window.frame = CGRect(origin: .zero, size: Self.size)
    window.traitOverrides.preferredContentSizeCategory = textSize
    window.rootViewController = UIHostingController(
      rootView: content().localized(by: LocalizationController(language: language)))
    window.isHidden = false
    // SwiftUI builds its elements in later turns of the main queue.
    var last: [String] = []
    try await Self.wait(for: "elements that stay the same") {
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
