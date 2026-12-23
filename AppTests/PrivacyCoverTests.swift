import Capture
import Recognition
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The cover on a real scene. The package's own tests have none.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct PrivacyCoverTests {
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"

  private let scene: UIWindowScene
  private let center = NotificationCenter()
  private let source = NSObject()
  private let cover: PrivacyCoverController

  init() throws {
    scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    cover = PrivacyCoverController(center: center, ignoreSnapshot: {})
    cover.observe(
      object: source, scene: scene,
      style: .brevhjelp(LocalizationController(language: .so)))
  }

  private func deactivate() {
    center.post(name: UIScene.willDeactivateNotification, object: source)
  }

  private func activate() {
    center.post(name: UIScene.didActivateNotification, object: source)
  }

  // MARK: What is seen

  enum Presentation: CaseIterable { case none, sheet, fullScreenCover, alert }

  private struct Letter: View {
    let presentation: Presentation

    private func shows(_ presentation: Presentation) -> Binding<Bool> {
      .constant(self.presentation == presentation)
    }

    var body: some View {
      text
        .sheet(isPresented: shows(.sheet)) { text }
        .fullScreenCover(isPresented: shows(.fullScreenCover)) { text }
        .alert(Text(verbatim: canary), isPresented: shows(.alert)) {}
    }

    private var text: some View { Text(verbatim: canary).font(.title2) }
  }

  @Test(arguments: Presentation.allCases)
  func noLetterTextIsInThePicture(under presentation: Presentation) async throws {
    let window = window(UIHostingController(rootView: Letter(presentation: presentation)))
    if presentation != .none {
      try await HostedView.wait(for: "\(presentation)") {
        guard let presented = window.rootViewController?.presentedViewController else {
          return false
        }
        return presented.view.window != nil && !presented.isBeingPresented
      }
    }
    let open = picture
    deactivate()
    let covered = picture
    activate()
    // The same reader finds the text when nothing covers it.
    #expect(try await text(in: open).contains("CANARY"))
    let seen = try await text(in: covered)
    #expect(seen.trimmingCharacters(in: .whitespacesAndNewlines) == "Brevhjelp")
  }

  /// No window of an app can be above the keyboard's. So the keyboard goes, and the cover is above
  /// all the rest.
  @Test func nothingIsAboveTheCover() async throws {
    let controller = UIViewController()
    let field = UITextField(frame: CGRect(x: 0, y: 100, width: 200, height: 44))
    controller.view.addSubview(field)
    let window = window(controller)
    window.makeKey()
    #expect(field.becomeFirstResponder())
    try await HostedView.wait(for: "the keyboard's window") {
      everyWindow.contains(where: isKeyboard)
    }
    #expect(field.isFirstResponder)
    deactivate()
    defer { activate() }
    #expect(!field.isFirstResponder)
    let top = try #require(cover.overlayWindow)
    for other in everyWindow where other !== top && !isKeyboard(other) {
      #expect(other.windowLevel < top.windowLevel, "\(type(of: other))")
    }
  }

  /// The system changes the look of an app also while it is in the background.
  @Test func theCoverFollowsTheSystem() throws {
    deactivate()
    defer { activate() }
    let window = try #require(cover.overlayWindow)
    let view = try #require(window.rootViewController?.view)
    let title = try #require(view.subviews.first as? UILabel)
    var heights: [CGFloat] = []
    for (look, size) in [
      (UIUserInterfaceStyle.light, UIContentSizeCategory.large),
      (.dark, .accessibilityExtraExtraExtraLarge), (.light, .large),
    ] {
      window.traitOverrides.userInterfaceStyle = look
      window.traitOverrides.preferredContentSizeCategory = size
      window.layoutIfNeeded()
      let traits = UITraitCollection(userInterfaceStyle: look)
      let (background, text) = (ColorToken.privacyCoverBg, ColorToken.privacyCoverText)
      #expect(
        parts(view.backgroundColor, view.traitCollection)
          == parts(UIColor(named: background.rawValue), traits))
      #expect(
        parts(title.textColor, title.traitCollection)
          == parts(UIColor(named: text.rawValue), traits))
      #expect(view.bounds.contains(title.frame))
      heights.append(title.frame.height)
    }
    #expect(heights[1] > heights[0])
    #expect(heights[2] == heights[0])
  }

  // MARK: What VoiceOver finds

  @Test func theTreeBehindTheCoverIsClosedAndComesBackAsItWas() {
    let open = window(UIViewController())
    let closed = window(UIViewController())
    closed.accessibilityElementsHidden = true
    var closing: UIWindow? = window(UIViewController())
    let before = scene.windows.map(\.accessibilityElementsHidden)
    let windows = scene.windows

    deactivate()
    #expect(isTreeClosed)
    closing?.isHidden = true
    closing?.windowScene = nil
    closing = nil
    let opened = window(UIViewController())
    #expect(isTreeClosed)
    // Inactive twice in a row, as with a call while the notifications are down.
    deactivate()
    #expect(isTreeClosed)

    activate()
    #expect(!open.accessibilityElementsHidden)
    #expect(closed.accessibilityElementsHidden)
    #expect(!opened.accessibilityElementsHidden)
    #expect(windows.map(\.accessibilityElementsHidden) == before)
    activate()
    #expect(closed.accessibilityElementsHidden)

    // And the next time again.
    deactivate()
    #expect(open.accessibilityElementsHidden)
    activate()
    #expect(!open.accessibilityElementsHidden)
    #expect(closed.accessibilityElementsHidden)
  }

  // MARK: A scene that connects

  private final class BackgroundScene: UIWindowScene {
    override var activationState: UIScene.ActivationState { .background }
  }

  /// It was never active, so nothing told the cover to come.
  @Test func aSceneInTheBackgroundIsCoveredAtOnce() throws {
    let open = window(UIViewController())
    cover.install(in: scene)
    #expect(!cover.isCoverVisible)
    // A test has no scene in the background, and cannot make one.
    let own: AnyClass = try #require(object_setClass(scene, BackgroundScene.self))
    cover.install(in: scene)
    object_setClass(scene, own)
    #expect(cover.isCoverVisible)
    #expect(open.accessibilityElementsHidden)
    center.post(name: UIScene.didActivateNotification, object: scene)
    #expect(!cover.isCoverVisible)
    #expect(!open.accessibilityElementsHidden)
  }

  // MARK: The answer changes

  /// Asked again, the app's answer counts only while the scene is inactive: an app in use is never
  /// covered, and one in the background always is.
  @Test func theAnswerCountsAgainOnlyWhileInactive() async throws {
    var covers = false
    cover.observe(object: source, scene: scene) { covers }
    await withSceneState(.foregroundInactive) {
      deactivate()
      #expect(!cover.isCoverVisible)
      covers = true
      cover.askAgain()
      #expect(cover.isCoverVisible)
      covers = false
      cover.askAgain()
      #expect(!cover.isCoverVisible)
    }
    covers = true
    try #require(scene.activationState == .foregroundActive)
    cover.askAgain()
    #expect(!cover.isCoverVisible)
    await withSceneState(.background) {
      center.post(name: UIScene.didEnterBackgroundNotification, object: source)
      covers = false
      cover.askAgain()
      #expect(cover.isCoverVisible)
    }
    activate()
  }

  // MARK: Helpers

  /// Over the windows of the tests that run at the same time.
  private func window(_ controller: UIViewController) -> UIWindow {
    let window = UIWindow(windowScene: scene)
    window.windowLevel = .normal + 1
    window.rootViewController = controller
    window.isHidden = false
    window.layoutIfNeeded()
    return window
  }

  /// The scene as the system pictures it: every window, the highest last.
  private var picture: CGImage {
    let windows = scene.windows.filter { !$0.isHidden }
      .sorted { $0.windowLevel < $1.windowLevel }
    return UIGraphicsImageRenderer(bounds: scene.coordinateSpace.bounds).image { _ in
      for window in windows {
        window.drawHierarchy(in: window.frame, afterScreenUpdates: true)
      }
    }.cgImage!
  }

  private func text(in picture: CGImage) async throws -> String {
    try await TextRecognizer().recognize([CapturedPage(number: 1, image: picture)]).joinedText
  }

  /// Also the system's own, which a scene does not list. It has no public name. Test code only.
  private var everyWindow: [UIWindow] {
    typealias Function = @convention(c) (AnyClass, Selector, Bool, Bool) -> NSArray
    let name = NSSelectorFromString("allWindowsIncludingInternalWindows:onlyVisibleWindows:")
    let method = class_getClassMethod(UIWindow.self, name)!
    let function = unsafeBitCast(method_getImplementation(method), to: Function.self)
    return function(UIWindow.self, name, true, false) as? [UIWindow] ?? []
  }

  private func isKeyboard(_ window: UIWindow) -> Bool {
    String(describing: type(of: window)).contains("Keyboard")
  }

  /// Every window but the cover's own.
  private var isTreeClosed: Bool {
    scene.windows.allSatisfy { $0 === cover.overlayWindow || $0.accessibilityElementsHidden }
  }

  /// Red, green, blue and alpha, from 0 to 255.
  private func parts(_ color: UIColor?, _ traits: UITraitCollection) -> [Int] {
    var (red, green, blue, alpha) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
    color?.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    return [red, green, blue, alpha].map { Int(($0 * 255).rounded()) }
  }
}
