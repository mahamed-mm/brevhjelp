import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The four information pages that Settings opens (screens.md 2.13, R13).
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct SettingsPagesTests {
  private let driver: ModelDriver

  init() throws { driver = try ModelDriver() }

  enum Page: CaseIterable {
    case support, policy, aiInfo, about

    var route: Route {
      switch self {
      case .support: .support
      case .policy: .privacyPolicy
      case .aiInfo: .aiInfo
      case .about: .about
      }
    }

    var heading: L10nKey {
      switch self {
      case .support: .settingsSupport
      case .policy: .settingsPrivacy
      case .aiInfo: .aisheetHeading
      case .about: .settingsAbout
      }
    }

    /// What the page itself holds: the heading only at accessibility sizes (P188).
    func shownKeys(at textSize: DynamicTypeSize) -> [L10nKey] {
      textSize.isAccessibilitySize ? keys : keys.filter { $0 != heading }
    }

    /// All there can be on the page, in the order VoiceOver meets it.
    var keys: [L10nKey] {
      switch self {
      case .support: [.settingsSupport, .settingsSupportLine, .supportNoThanks]
      case .policy:
        [
          .settingsPrivacy, .privacyRow1, .privacyRow2, .privacyRow3, .privacyRow4,
          .privacyNotOffice, .privacyFooter,
        ]
      case .aiInfo: [.aisheetHeading, .aisheetRow1, .aisheetRow2, .aisheetRow3, .aisheetRow4]
      case .about: [.settingsAbout, .privacyNotOffice, .aboutVersion]
      }
    }
  }

  private func text(
    _ key: L10nKey, _ language: AppLanguage = .so, _ arguments: [any CVarArg] = []
  ) -> String {
    LocalizationController(language: language).text(key, arguments: arguments)
  }

  private func label(_ key: L10nKey, _ language: AppLanguage) -> String {
    let arguments: [any CVarArg] =
      key == .aboutVersion ? [Bundle.main.shortVersion] : []
    return text(key, language, arguments)
  }

  /// The page in Settings, on the whole app.
  private func open(
    _ page: Page, in language: AppLanguage = .so, textSize: DynamicTypeSize = .large
  ) async throws -> (AppModel, HostedView) {
    let model = driver.readyModel()
    model.settings.language = language
    model.l10n.setLanguage(language)
    model.open(.settings)
    model.open(page.route)
    #expect(model.path == [.settings, page.route])
    let view = try await HostedView(
      language: language, textSize: UIContentSizeCategory(textSize)
    ) {
      RootView(model: model).environment(\.scenePhase, .active)
    }
    let first = page.shownKeys(at: textSize)[0]
    try await HostedView.wait(for: "the page and its title") {
      view.elements.contains { $0.identifier == first.rawValue }
        && view.elements.contains { $0.label == label(page.heading, language) }
    }
    return (model, view)
  }

  private func onPage(_ view: HostedView, _ page: Page) -> [HostedView.Element] {
    view.elements.filter { element in
      page.keys.contains { $0.rawValue == element.identifier }
    }
  }

  @Test(arguments: Page.allCases, AppLanguage.allCases)
  func theRouteShowsThePageWithItsTitleInTheBar(_ page: Page, _ language: AppLanguage)
    async throws
  {
    let (_, view) = try await open(page, in: language)
    let keys = page.shownKeys(at: .large)
    let shown = onPage(view, page)
    #expect(shown.compactMap(\.identifier) == keys.map(\.rawValue))
    #expect(shown.count == keys.count)
    for (element, key) in zip(shown, keys) {
      #expect(element.label.hasSuffix(label(key, language)), "\(element.label)")
    }
    // Once, as a heading, beside the way back.
    let titles = view.elements.filter { $0.label == label(page.heading, language) }
    #expect(titles.count == 1)
    let title = try #require(titles.first)
    #expect(title.traits.contains(.header))
    #expect(title.frame.minX > (try view.element(text(.navBack, language))).frame.maxX)
  }

  /// The bar's title stays small, so the large heading stays in the page too (P188).
  @Test(
    arguments: Page.allCases, [DynamicTypeSize.accessibility1, .accessibility5])
  func atAccessibilitySizesTheHeadingStaysInThePage(_ page: Page, _ textSize: DynamicTypeSize)
    async throws
  {
    let (_, view) = try await open(page, textSize: textSize)
    let shown = onPage(view, page)
    #expect(shown.compactMap(\.identifier) == page.keys.map(\.rawValue))
    #expect(shown.first?.traits.contains(.header) == true)
    #expect(view.elements.first?.identifier == page.heading.rawValue)
    #expect(view.elements.filter { $0.label == label(page.heading, .so) }.count == 2)
  }

  @Test(arguments: Page.allCases)
  func backLeadsToSettings(_ page: Page) async throws {
    let (model, view) = try await open(page)
    try view.element(text(.navBack)).activate()
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
  }

  @Test(arguments: Page.allCases)
  func aTwoFingerScrubLeaves(_ page: Page) async throws {
    let (model, view) = try await open(page)
    // UIKit tells a page that it is shown some time after it can be seen.
    let swipe = try #require(view.navigation?.interactivePopGestureRecognizer)
    try await HostedView.wait(for: "the page to be shown") {
      swipe.delegate is BackGestures.Controller
    }
    #expect(try #require(onPage(view, page).last).escape())
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
  }

  @Test func theVersionIsTheBundles() throws {
    let version = try #require(
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
    #expect(!version.isEmpty)
    #expect(Bundle.main.shortVersion == version)
    let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).bundle")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let plist = try PropertyListSerialization.data(
      fromPropertyList: ["CFBundleShortVersionString": "9.8.7"], format: .xml, options: 0)
    try plist.write(to: folder.appending(path: "Info.plist"))
    #expect(try #require(Bundle(url: folder)).shortVersion == "9.8.7")
  }

  @Test func theAboutPageShowsTheVersionItIsGiven() async throws {
    let model = driver.readyModel()
    let view = try await HostedView {
      NavigationStack { AboutView(model: model, version: "9.8.7") }
    }
    #expect(view.elements.map(\.label).contains(text(.aboutVersion, .so, ["9.8.7"])))
  }

  @Test(arguments: AppLanguage.allCases)
  func thePolicyFromThePromiseComesBackToIt(_ language: AppLanguage) async throws {
    let model = driver.model()
    model.chooseLanguage(language)
    model.open(.privacyPolicy)
    let view = try await HostedView(language: language) {
      RootView(model: model).environment(\.scenePhase, .active)
    }
    try await HostedView.wait(for: "the policy") {
      view.elements.contains { $0.identifier == L10nKey.privacyRow1.rawValue }
    }
    try view.element(text(.navBack, language)).activate()
    try await HostedView.wait(for: "the promise") { model.path == [] }
    #expect(model.stage == .promise)
  }

  @Test func supportHasNoPayment() async throws {
    let (model, view) = try await open(.support)
    let buttons = view.elements.filter { $0.traits.contains(.button) }
    #expect(buttons.map(\.label) == [text(.supportNoThanks), text(.navBack)])
    #expect(!view.elements.contains { $0.traits.contains(.link) })
    for element in view.elements {
      #expect(!element.label.contains { $0.isNumber || $0.isCurrencySymbol }, "\(element.label)")
    }
    try view.element(text(.supportNoThanks)).activate()
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
  }

  @Test(arguments: AppLanguage.allCases)
  func aboutHasNoPlaceholder(_ language: AppLanguage) async throws {
    for page in Page.allCases {
      let (_, view) = try await open(page, in: language)
      #expect(onPage(view, page).count == page.shownKeys(at: .large).count)
      for element in view.elements {
        for word in ["[", "founder", "aasaasaha", "grunnlegger"] {
          #expect(!element.label.localizedCaseInsensitiveContains(word), "\(element.label)")
        }
      }
    }
  }

  // MARK: Every size

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  @ViewBuilder private func content(_ page: Page, _ model: AppModel) -> some View {
    switch page {
    case .support:
      SupportPage()
      SupportButtons(model: model)
    case .policy: PrivacyPolicyPage()
    case .aiInfo: AIInfoPage()
    case .about: AboutPage(version: Bundle.main.shortVersion)
    }
  }

  /// Nothing ends in "…" and nothing is wider than the screen, at every text size.
  @available(iOS 18, *)
  @Test(arguments: [375, 402] as [CGFloat], DynamicTypeSize.allCases)
  func nothingIsCut(width: CGFloat, textSize: DynamicTypeSize) async throws {
    let screen = HostedView.Screen(size: CGSize(width: width, height: 3000), top: 20, bottom: 0)
    let model = driver.readyModel()
    for page in Page.allCases {
      for language in AppLanguage.allCases {
        let shown = ShownLayouts()
        let view = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          VStack(alignment: .leading, spacing: Space.blockGap) { content(page, model) }
            .padding(.horizontal, Space.screenMargin)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
              let _ = shown.store(layouts.map(\.layout))
              Color.clear.allowsHitTesting(false)
            }
        }
        #expect(
          shown.layouts.count >= page.shownKeys(at: textSize).count, "\(page), \(language)")
        #expect(!shown.layouts.contains { $0.isTruncated }, "\(page), \(language)")
        for element in view.elements {
          #expect(
            element.frame.minX >= 0 && element.frame.maxX <= width,
            "\(page), \(language): \(element.label)")
        }
      }
    }
  }
}
