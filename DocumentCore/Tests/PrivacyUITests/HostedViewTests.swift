import SwiftUI
import Testing
import UIKit

@testable import PrivacyUI

/// What the views of this package put on the screen besides their picture.
@MainActor
@Suite struct HostedViewTests {
  /// The views that show `content`. The window has to be kept for as long as they are used.
  private func host(_ content: some View) -> (window: UIWindow, views: [UIView]) {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
    window.rootViewController = UIHostingController(rootView: content)
    window.isHidden = false
    window.layoutIfNeeded()
    RunLoop.main.run(until: .now + 0.05)
    return (window, everyView(in: window))
  }

  /// An empty menu still answers a long press: the text lifts from the page (T15c).
  @Test func letterTextOffersNoMenu() {
    func menus(_ content: some View) -> Int {
      let hosted = host(content)
      return hosted.views.flatMap(\.interactions).count { $0 is UIContextMenuInteraction }
    }
    // The check itself works.
    #expect(menus(Text(verbatim: "NAV").contextMenu { Button("Copy") {} }) == 1)
    #expect(menus(SensitiveText("NAV")) == 0)
    #expect(
      menus(
        RedactedParagraph(
          [.text("Nr. "), .chip], language: "nb", chipLabel: "removed", chipLanguage: nil
        ) { Color.red.frame(width: 80, height: 20) }) == 0)
  }

  @Test func modifierCoversOnlyAnInactiveScene() throws {
    let style = PrivacyCoverStyle(background: .purple, foreground: .yellow, title: "Brevhjelp")
    func labels(_ phase: ScenePhase, _ style: PrivacyCoverStyle?) -> [UILabel] {
      host(Color.white.privacyCover(style: style).environment(\.scenePhase, phase)).views
        .compactMap { $0 as? UILabel }
    }
    #expect(labels(.active, style).isEmpty)
    #expect(labels(.inactive, nil).isEmpty)
    for phase in [ScenePhase.inactive, .background] {
      let hosted = host(Color.white.privacyCover(style: style).environment(\.scenePhase, phase))
      let label = try #require(hosted.views.compactMap { $0 as? UILabel }.first)
      let cover = try #require(label.superview)
      try expectCover(cover, style: style, title: "Brevhjelp")
      #expect(cover.convert(cover.bounds, to: nil) == hosted.window.bounds)
    }
  }

  /// What may be seen while the scene is inactive is still covered in the background.
  @Test func modifierCanLeaveAnInactiveSceneOpen() {
    func isCovered(_ phase: ScenePhase) -> Bool {
      host(
        Color.white.privacyCover(whileInactive: false).environment(\.scenePhase, phase)
      ).views.contains { $0 is PrivacyCoverView }
    }
    #expect(!isCovered(.active))
    #expect(!isCovered(.inactive))
    #expect(isCovered(.background))
  }
}
