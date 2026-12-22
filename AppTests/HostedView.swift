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
    window.layoutIfNeeded()
    // SwiftUI builds its elements, and UIKit tells a page that it is shown, in later turns of
    // the main queue.
    try await Task.sleep(for: .milliseconds(100))
    window.layoutIfNeeded()
  }

  /// Everything VoiceOver can stop at, in its order.
  var elements: [Element] {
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

  /// The navigation controller of a `NavigationStack` in the view.
  var navigation: UINavigationController? {
    func find(_ controller: UIViewController) -> UINavigationController? {
      controller as? UINavigationController ?? controller.children.lazy.compactMap(find).first
    }
    return window.rootViewController.flatMap(find)
  }

  struct Element {
    fileprivate let node: NSObject

    @MainActor var label: String { node.accessibilityLabel ?? "" }
    @MainActor var value: String { node.accessibilityValue ?? "" }
    @MainActor var traits: UIAccessibilityTraits { node.accessibilityTraits }
    @MainActor var frame: CGRect { node.accessibilityFrame }

    /// The language each part of the label is spoken in, as "nb-Latn-NO".
    @MainActor var spokenLanguages: [String] {
      guard let label = node.accessibilityAttributedLabel else { return [] }
      var languages: [String] = []
      label.enumerateAttribute(
        .accessibilitySpeechLanguage, in: NSRange(location: 0, length: label.length)
      ) { value, _, _ in
        if let language = value as? String { languages.append(language) }
      }
      return languages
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
