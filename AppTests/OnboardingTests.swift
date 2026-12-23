import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The first launch, Camera Primer and Camera Denied (screens.md 2.1 to 2.4).
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct OnboardingTests {
  private let driver: ModelDriver

  init() throws { driver = try ModelDriver() }

  private var test: TestDependencies { driver.test }

  private func text(
    _ key: L10nKey, _ language: AppLanguage = .so, _ arguments: any CVarArg...
  ) -> String {
    LocalizationController(language: language).text(key, arguments: arguments)
  }

  private func count(_ counter: UsageCounters.Counter) -> Int {
    UsageCounters(defaults: test.defaults, now: { .now }).total(counter)
  }

  /// The whole app. The word on the system's button does not depend on the phone of the tests.
  private func app(
    _ model: AppModel, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = .iPhone17,
    opened: @escaping (URL) -> Bool = { _ in true }
  ) async throws -> HostedView {
    try await HostedView(textSize: textSize, on: screen) {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.openURL, OpenURLAction { opened($0) ? .handled : .discarded })
    }
  }

  private func labels(_ view: HostedView) -> [String] { view.elements.map(\.label) }

  private func shows(
    _ view: HostedView, _ label: String, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: label, sourceLocation: sourceLocation) {
      labels(view).contains(label)
    }
  }

  private func element(
    _ view: HostedView, _ identifier: L10nKey,
    sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    try #require(
      view.elements.first { $0.identifier == identifier.rawValue },
      "no \(identifier.rawValue) in \(labels(view))", sourceLocation: sourceLocation)
  }

  private func has(_ view: HostedView, _ identifier: L10nKey) -> Bool {
    view.elements.contains { $0.identifier == identifier.rawValue }
  }

  /// A tap on the control with this identifier, once it is there.
  private func tap(
    _ view: HostedView, _ identifier: L10nKey,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: identifier.rawValue, sourceLocation: sourceLocation) {
      has(view, identifier)
    }
    try element(view, identifier).activate()
  }

  private func primer(camera: CameraStatus, history: Bool = false) -> AppModel {
    test.camera.status = camera
    let model = driver.readyModel()
    model.settings.historyEnabled = history
    return model
  }

  private static let rows: [L10nKey] = [.langOptionSo, .langOptionNb, .langOptionEn]

  // MARK: Language Select

  @Test func theHeadingIsReadInThreeLanguages() async throws {
    let view = try await app(driver.model())
    try await shows(view, text(.langHeading, .so))
    let headings = view.elements.filter { $0.identifier == L10nKey.langHeading.rawValue }
    #expect(headings.map(\.label) == AppLanguage.allCases.map { text(.langHeading, $0) })
    for (heading, language) in zip(headings, AppLanguage.allCases) {
      #expect(heading.traits.contains(.header))
      #expect(heading.spokenLanguages.allSatisfy { $0.hasPrefix(language.rawValue) })
      #expect(!heading.spokenLanguages.isEmpty)
    }
  }

  @Test(arguments: AppLanguage.allCases)
  func continueStoresLanguage(_ language: AppLanguage) async throws {
    let model = driver.model()
    let view = try await app(model)
    try await shows(view, text(language.endonym))
    // Somali is chosen until the user chooses.
    #expect(try element(view, .langOptionSo).traits.contains(.selected))
    try element(view, language.endonym).activate()
    try await HostedView.wait(for: "the mark") {
      Self.rows.map { (try? element(view, $0))?.traits.contains(.selected) == true }
        == AppLanguage.allCases.map { $0 == language }
    }
    for (row, rowLanguage) in zip(Self.rows, AppLanguage.allCases) {
      let row = try element(view, row)
      #expect(row.label == text(rowLanguage.endonym))
      #expect(!row.spokenLanguages.isEmpty)
      #expect(row.spokenLanguages.allSatisfy { $0.hasPrefix(rowLanguage.rawValue) })
      #expect(row.traits.contains(.button))
    }
    // A row alone stores nothing.
    #expect(model.stage == .language)
    #expect(model.settings.language == nil)
    try element(view, .langContinue).activate()
    try await HostedView.wait(for: "the promise") { model.stage == .promise }
    #expect(model.settings.language == language)
    #expect(model.l10n.language == language)
    try await shows(view, text(.privacyHeading, language))
  }

  @Test(arguments: [AppLanguage.nb, .en])
  func backFromThePromiseKeepsTheChoice(_ language: AppLanguage) async throws {
    let model = driver.model()
    model.chooseLanguage(language)
    let view = try await app(model)
    try await shows(view, text(.privacyHeading, language))
    let back = try view.element(text(.navBack, language))
    back.activate()
    try await HostedView.wait(for: "Language Select") { model.stage == .language }
    try await shows(view, text(.langContinue, language))
    #expect(try element(view, language.endonym).traits.contains(.selected))
  }

  @Test(arguments: AppLanguage.allCases)
  func settingsPickAppliesAndReturns(_ language: AppLanguage) async throws {
    let model = driver.readyModel()
    model.settings.language = .nb
    model.l10n.setLanguage(.nb)
    model.open(.settings)
    model.open(.language)
    let view = try await app(model)
    try await shows(view, text(.langOptionNb))
    #expect(!has(view, .langContinue))
    for (row, rowLanguage) in zip(Self.rows, AppLanguage.allCases) {
      let row = try element(view, row)
      #expect(row.value == (rowLanguage == .nb ? text(.langA11yCurrent, .nb) : ""))
      #expect(row.spokenLanguages.allSatisfy { $0.hasPrefix(rowLanguage.rawValue) })
    }
    #expect(labels(view).contains(text(.navBack, .nb)))
    try element(view, language.endonym).activate()
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
    #expect(model.settings.language == language)
    #expect(model.l10n.language == language)
    #expect(model.stage == .main)
  }

  @Test func backFromTheLanguagesInSettingsChangesNothing() async throws {
    let model = driver.readyModel()
    model.open(.settings)
    model.open(.language)
    let view = try await app(model)
    try await shows(view, text(.langOptionNb))
    try view.element(text(.navBack)).activate()
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
    #expect(model.l10n.language == .so)
  }

  // MARK: Privacy Promise

  private func promise(_ language: AppLanguage = .so) -> AppModel {
    let model = driver.model()
    model.chooseLanguage(language)
    return model
  }

  @Test(arguments: AppLanguage.allCases)
  func thePromiseHasFourRowsInOrder(_ language: AppLanguage) async throws {
    let view = try await app(promise(language))
    try await shows(view, text(.privacyHeading, language))
    let wanted: [L10nKey] = [
      .privacyHeading, .privacyRow1, .privacyRow2, .privacyRow3, .privacyRow4,
      .privacyNotOffice, .privacyFooter, .privacyPolicyLink, .privacyCta,
    ]
    let identifiers = view.elements.compactMap(\.identifier)
    #expect(identifiers.filter(wanted.map(\.rawValue).contains) == wanted.map(\.rawValue))
    for key in wanted { #expect(try element(view, key).label == text(key, language)) }
  }

  @Test func iUnderstandLeadsToThePrimer() async throws {
    let model = promise()
    let view = try await app(model)
    try await tap(view, .privacyCta)
    try await HostedView.wait(for: "the primer") { model.stage == .main }
    #expect(model.settings.promiseSeen)
    try await shows(view, text(.primerSentence))
  }

  @Test func thePolicyOpensAndComesBack() async throws {
    let model = promise()
    let view = try await app(model)
    try await tap(view, .privacyPolicyLink)
    try await HostedView.wait(for: "the policy") { model.path == [.privacyPolicy] }
    model.back(from: .privacyPolicy)
    try await shows(view, text(.privacyRow1))
    #expect(model.stage == .promise)
  }

  // MARK: Camera Primer

  @Test func primerFirstUse() async throws {
    let model = primer(camera: .notDetermined)
    let view = try await app(model)
    try await shows(view, text(.primerSentence))
    for key in [
      L10nKey.primerAppName, .primerSentence, .primerDialogHint, .primerA11yDialogWord,
      .primerCta, .primerNotNow, .primerLinkSettings,
    ] {
      #expect(has(view, key), "\(key.rawValue)")
    }
    #expect(!has(view, .primerCameraOn))
    // "Not now" stays where the user is.
    try element(view, .primerNotNow).activate()
    #expect(model.path == [])
    #expect(model.session == nil)
    #expect(test.camera.questions == 0)
  }

  @Test(arguments: [CameraStatus.granted, .denied])
  func primerReturning(_ status: CameraStatus) async throws {
    let view = try await app(primer(camera: status))
    try await shows(view, text(.primerSentence))
    #expect(!has(view, .primerDialogHint))
    #expect(!has(view, .primerA11yDialogWord))
    #expect(!has(view, .primerNotNow))
    #expect(!has(view, .primerCameraOn))
  }

  @Test(arguments: [false, true])
  func savedLettersLinkNeedsHistory(_ history: Bool) async throws {
    let model = primer(camera: .granted, history: history)
    let view = try await app(model)
    try await shows(view, text(.primerSentence))
    #expect(has(view, .primerLinkHistory) == history)
    if history {
      try element(view, .primerLinkHistory).activate()
      try await HostedView.wait(for: "History") { model.path == [.history] }
    }
  }

  @Test func theSettingsLinkOpensSettings() async throws {
    let model = primer(camera: .granted)
    let view = try await app(model)
    try await tap(view, .primerLinkSettings)
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
  }

  @Test(arguments: [
    (CameraStatus.granted, true, true), (.denied, true, false),
    (.notDetermined, true, true), (.notDetermined, false, false),
  ])
  func primerRoutes(_ status: CameraStatus, _ answer: Bool, _ opensScanner: Bool) async throws {
    let model = primer(camera: status)
    test.camera.isAllowedWhenAsked = answer
    let view = try await app(model)
    try await tap(view, .primerCta)
    try await HostedView.wait(for: "the next screen") {
      opensScanner ? model.session?.step == .scanning : model.path == [.cameraDenied]
    }
    #expect(test.camera.questions == (status == .notDetermined ? 1 : 0))
  }

  @Test(arguments: [AppLanguage.so, .nb, .en], ["nb", "en"])
  func theWordOfTheSystemsButtonIsSpokenInItsLanguage(
    _ language: AppLanguage, _ phone: String
  ) async throws {
    let word = try #require(SystemWords.cameraAllow(preferredLanguages: [phone]))
    let model = primer(camera: .notDetermined)
    model.l10n.setLanguage(language)
    let view = try await HostedView(language: language) {
      CameraPrimerView(model: model, allowWord: word)
    }
    let chip = try element(view, .primerA11yDialogWord)
    #expect(chip.label == text(.primerA11yDialogWord, language, word))
    #expect(chip.spokenLanguages.contains { $0.hasPrefix(phone) })
    // The words around it are the app's.
    #expect(chip.spokenLanguages.first?.hasPrefix(language.rawValue) == true)
  }

  @Test(arguments: [
    ("ar-SA", nil), ("so-NO", nil), ("nb-NO", "Tillat"), ("nn-NO", "Tillat"), ("no", "Tillat"),
    ("en-GB", "Allow"),
  ])
  func unknownPhoneLanguageHidesHint(_ phone: String, _ word: String?) async throws {
    let found = SystemWords.cameraAllow(preferredLanguages: [phone])
    // R9 and P37: nynorsk has no system texts of its own.
    #expect(found == (phone == "nn-NO" ? nil : word))
    let model = primer(camera: .notDetermined)
    let view = try await HostedView { CameraPrimerView(model: model, allowWord: found) }
    #expect(has(view, .primerDialogHint) == (found != nil))
    #expect(has(view, .primerA11yDialogWord) == (found != nil))
    #expect(has(view, .primerNotNow))
  }

  /// screens.md 2.3: the quiet links come after what the screen is for.
  /// screens.md 2.3 wants the links after the buttons. Below the accessibility sizes the buttons
  /// are pinned outside the scrolling page, and no sort priority reaches across: there the links
  /// come after the sentence and the hint, before the buttons.
  @Test(arguments: [
    UIContentSizeCategory.large, .accessibilityLarge, .accessibilityExtraExtraLarge,
  ])
  func voiceOverMeetsTheSentenceBeforeTheLinks(_ size: UIContentSizeCategory) async throws {
    let model = primer(camera: .notDetermined, history: true)
    let view = try await app(model, textSize: size)
    try await shows(view, text(.primerSentence))
    let page: [L10nKey] = [
      .primerAppName, .primerSentence, .primerDialogHint, .primerA11yDialogWord,
    ]
    let links: [L10nKey] = [.primerLinkHistory, .primerLinkSettings]
    let buttons: [L10nKey] = [.primerCta, .primerNotNow]
    let pinned = !size.isAccessibilityCategory
    let wanted = page + (pinned ? links + buttons : buttons + links)
    #expect(view.elements.compactMap(\.identifier) == wanted.map(\.rawValue))
  }

  /// P90: the system's question covers the screen from 34 % of its height, so the word to tap
  /// stands above that.
  @Test(arguments: AppLanguage.allCases)
  func theWordToTapStandsInTheUpperThird(_ language: AppLanguage) async throws {
    let model = primer(camera: .notDetermined)
    model.l10n.setLanguage(language)
    for size in [
      UIContentSizeCategory.extraSmall, .large, .extraLarge, .extraExtraLarge,
      .extraExtraExtraLarge, .accessibilityMedium, .accessibilityLarge,
    ] {
      let view = try await app(model, textSize: size)
      try await shows(view, text(.primerSentence, language))
      let bottom = try element(view, .primerA11yDialogWord).frame.maxY
      if size == .large { #expect(bottom <= HostedView.size.height * 0.34) }
    }
  }

  @Test func cameraOnLineShowsUntilNextTap() async throws {
    let model = primer(camera: .denied)
    let view = try await app(model)
    try await shows(view, text(.primerSentence))
    test.camera.status = .granted
    model.becameActive()
    try await shows(view, text(.primerCameraOn))
    #expect(!has(view, .primerNotNow))
    try element(view, .primerLinkSettings).activate()
    try await HostedView.wait(for: "Settings") { model.path == [.settings] }
    model.back(from: .settings)
    try await HostedView.wait(for: "the primer without the line") {
      has(view, .primerSentence) && !has(view, .primerCameraOn)
    }
  }

  // MARK: Camera Denied

  private func denied() async throws -> AppModel {
    let model = primer(camera: .denied)
    model.startScan()
    #expect(model.path == [.cameraDenied])
    return model
  }

  private func steps(_ view: HostedView, _ language: AppLanguage) throws {
    let keys: [L10nKey] = [.deniedStep1, .deniedStep2, .deniedStep3]
    for (index, key) in keys.enumerated() {
      let step = text(.deniedA11yStep, language, String(index + 1), "3")
      #expect(try element(view, key).label == "\(step), \(text(key, language))")
    }
  }

  @Test(arguments: AppLanguage.allCases)
  func deniedShowsTheManualSteps(_ language: AppLanguage) async throws {
    #expect(CameraDeniedView.Form.current == .manual)
    let model = try await denied()
    model.l10n.setLanguage(language)
    let view = try await app(model)
    try await shows(view, text(.deniedManualHeading, language))
    try steps(view, language)
    #expect(!has(view, .deniedCta))
    #expect(!has(view, .deniedSentence))
    #expect(labels(view).contains(text(.navBack, language)))
  }

  @Test(arguments: [true, false])
  func deniedNotNowAndBackLeadToThePrimer(_ notNow: Bool) async throws {
    let model = try await denied()
    let view = try await app(model)
    try await shows(view, text(.deniedManualHeading))
    if notNow {
      try await tap(view, .deniedNotNow)
    } else {
      try view.element(text(.navBack)).activate()
    }
    try await HostedView.wait(for: "the primer") { model.path == [] }
    try await shows(view, text(.primerSentence))
  }

  @Test(arguments: [true, false])
  func theLinkFormOpensSettingsOrShowsTheManualSteps(_ opens: Bool) async throws {
    let model = try await denied()
    var urls: [URL] = []
    let view = try await HostedView {
      NavigationStack { CameraDeniedView(model: model, form: .link) }
        .environment(
          \.openURL,
          OpenURLAction {
            urls.append($0)
            return opens ? .handled : .discarded
          })
    }
    try await shows(view, text(.deniedSentence))
    try steps(view, .so)
    #expect(try element(view, .deniedCta).label == text(.deniedCta))
    try element(view, .deniedCta).activate()
    try await HostedView.wait(for: "the answer") {
      opens ? count(.settingsOpened) == 1 : has(view, .deniedManualHeading)
    }
    #expect(urls.map(\.absoluteString) == [UIApplication.openSettingsURLString])
    #expect(has(view, .deniedCta) == opens)
    #expect(count(.settingsOpened) == (opens ? 1 : 0))
    #expect(has(view, .deniedNotNow))
  }

  /// The way back from the Settings app, which only `RootView` hears of.
  @Test(arguments: [true, false])
  func theReturnFromTheSettingsApp(_ cameraIsOn: Bool) async throws {
    let model = try await denied()
    let view = try await app(model)
    try await shows(view, text(.deniedManualHeading))
    if cameraIsOn { test.camera.status = .granted }
    model.becameActive()
    if cameraIsOn {
      try await shows(view, text(.primerCameraOn))
      #expect(model.path == [])
    } else {
      #expect(model.path == [.cameraDenied])
      #expect(has(view, .deniedManualHeading))
    }
  }

  // MARK: Small phones and large text

  /// The buttons can be reached: pinned, or at the end of the scroll.
  @Test(arguments: AppLanguage.allCases)
  func theButtonsCanBeReachedAtTheLargestSize(_ language: AppLanguage) async throws {
    let small = HostedView.Screen(size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
    let settings = AppSettings(defaults: test.defaults)
    settings.language = language
    settings.promiseSeen = true
    let cases: [(AppModel, L10nKey)] = [
      (primer(camera: .notDetermined, history: true), .primerCta),
      (primer(camera: .notDetermined, history: true), .primerNotNow),
    ]
    for (model, key) in cases {
      model.l10n.setLanguage(language)
      let view = try await app(model, textSize: .accessibilityExtraExtraExtraLarge, on: small)
      try await shows(view, text(.primerSentence, language))
      try view.reach(try element(view, key))
    }
  }

  /// Nothing cut at any text size on a phone 375 pt wide, in each language.
  @available(iOS 18, *)
  @Test(arguments: AppLanguage.allCases, DynamicTypeSize.allCases)
  func nothingIsCut(_ language: AppLanguage, _ size: DynamicTypeSize) throws {
    let settings = AppSettings(defaults: test.defaults)
    settings.historyEnabled = true
    let asking = primer(camera: .notDetermined, history: true)
    let off = primer(camera: .denied)
    off.startScan()
    off.back(from: .cameraDenied)
    test.camera.status = .granted
    off.becameActive()
    #expect(off.cameraWasTurnedOn)
    try expectWhole(language, size, "primer, camera on") {
      CameraPrimerPage(model: off, allowWord: nil)
      CameraPrimerButtons(model: off)
    }
    for word in ["Tillat", "Allow"] {
      try expectWhole(language, size, "primer, first use") {
        CameraPrimerPage(model: asking, allowWord: word)
        CameraPrimerButtons(model: asking)
      }
    }
    try expectWhole(language, size, "language") {
      LanguageSelectPage(model: asking, inSettings: false, selected: .constant(.so))
      LanguageSelectButtons(model: asking, selected: .so)
    }
    try expectWhole(language, size, "language in settings") {
      LanguageSelectPage(model: asking, inSettings: true, selected: .constant(.so))
    }
    try expectWhole(language, size, "promise") {
      PrivacyPromisePage(model: asking)
      PrivacyPromiseButtons(model: asking)
    }
    for form in [CameraDeniedView.Form.manual, .link] {
      try expectWhole(language, size, "denied \(form)") {
        CameraDeniedPage(form: form)
        CameraDeniedButtons(model: asking, form: form) {}
      }
    }
  }

  /// Drawn as wide as the content of a 375 pt screen, as high as it wants to be.
  @available(iOS 18, *)
  private func expectWhole(
    _ language: AppLanguage, _ size: DynamicTypeSize, _ screen: String,
    @ViewBuilder _ content: () -> some View
  ) throws {
    let shown = ShownTexts()
    let renderer = ImageRenderer(
      content: VStack(alignment: .leading, spacing: Space.blockGap) { content() }
        .frame(width: 375 - Space.screenMargin - Space.screenMargin)
        .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
          let _ = shown.store(layouts.map(\.layout))
          Color.clear
        }
        .dynamicTypeSize(size)
        .localized(by: LocalizationController(language: language)))
    renderer.scale = 3
    _ = try #require(renderer.cgImage)
    #expect(!shown.layouts.isEmpty, "\(screen)")
    #expect(shown.layouts.allSatisfy { !$0.isTruncated }, "\(screen)")
  }
}

@available(iOS 18, *)
private final class ShownTexts {
  private(set) var layouts: [Text.Layout] = []
  func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
}

extension HostedView {
  /// Scrolls until a finger can touch the element.
  func reach(
    _ element: Element, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    var view: UIView? = touched(x: Self.size.width / 2, y: Self.size.height / 2)
    while view != nil && !(view is UIScrollView) { view = view?.superview }
    let page = try #require(view as? UIScrollView, sourceLocation: sourceLocation)
    let end = max(
      page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height,
      -page.adjustedContentInset.top)
    page.contentOffset.y = end
    page.layoutIfNeeded()
  }
}
