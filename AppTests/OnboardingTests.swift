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

  /// P135: the button that confirms the choice is in the chosen language, at once.
  @Test func continueIsInTheSelectedLanguage() async throws {
    let view = try await app(driver.model())
    for language in [AppLanguage.nb, .en, .so] {
      try await shows(view, text(language.endonym))
      try element(view, language.endonym).activate()
      try await shows(view, text(.langContinue, language))
      let button = try element(view, .langContinue)
      #expect(!button.spokenLanguages.isEmpty)
      #expect(button.spokenLanguages.allSatisfy { $0.hasPrefix(language.rawValue) })
    }
  }

  // MARK: The next first screen

  @MainActor private final class Notices { var all: [VoiceOverNotice] = [] }

  /// P137: one first screen replaces another in place, and VoiceOver is told. Not at launch.
  @Test func voiceOverIsToldOfTheNextFirstScreen() async throws {
    let notices = Notices()
    let model = driver.model()
    model.launch()
    let view = try await HostedView {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.tellVoiceOver) { notices.all.append($0) }
    }
    #expect(notices.all == [])
    model.chooseLanguage(.so)
    try await shows(view, text(.privacyHeading))
    try await HostedView.wait(for: "one notice") { notices.all == [.screenChanged] }
    model.backToLanguage()
    try await HostedView.wait(for: "two notices") { notices.all.count == 2 }
    model.chooseLanguage(.so)
    try await shows(view, text(.privacyHeading))
    model.acceptPromise()
    try await shows(view, text(.primerSentence))
    try await HostedView.wait(for: "four notices") { notices.all.count == 4 }
    // A screen that is pushed is the system's to tell of.
    model.open(.settings)
    model.open(.language)
    try await shows(view, text(.langOptionNb))
    model.chooseLanguage(.nb)
    try await Task.sleep(for: .milliseconds(100))
    #expect(notices.all == Array(repeating: .screenChanged, count: 4))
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

  /// P184: in Somali, the longest, the link stands above the pinned button without scrolling.
  @Test func theLinkOfThePromiseShowsInSomali() async throws {
    let view = try await app(promise(.so))
    try await shows(view, text(.privacyHeading, .so))
    let link = try element(view, .privacyPolicyLink).frame
    let button = try element(view, .privacyCta).frame
    #expect(link.maxY <= button.minY, "\(link) under \(button)")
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
      .primerCta, .primerLinkSettings,
    ] {
      #expect(has(view, key), "\(key.rawValue)")
    }
    #expect(!has(view, .primerCameraOn))
    // It did nothing (P195).
    #expect(!has(view, .primerNotNow))
    #expect(test.camera.questions == 0)
  }

  /// The word to tap is no button of ours, and does not look like one (P195).
  @Test func theWordToTapHasTheColoursOfAChip() async throws {
    let model = primer(camera: .notDetermined)
    let view = try await HostedView { CameraPrimerView(model: model, allowWord: "Tillat") }
    let chip = try element(view, .primerA11yDialogWord).frame
    let drawn = view.pixel(x: chip.minX + Space.s1, y: chip.midY)
    var (red, green, blue, alpha) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
    let light = UITraitCollection(userInterfaceStyle: .light)
    UIColor(Color(.chipBg)).resolvedColor(with: light)
      .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    for (channel, wanted) in zip(drawn, [red, green, blue]) {
      #expect(abs(Int(channel) - Int(wanted * 255)) <= 3, "\(drawn)")
    }
  }

  /// P191: with the camera allowed the button is on the first screen at the large sizes too.
  @Test(arguments: [
    UIContentSizeCategory.accessibilityMedium, .accessibilityExtraExtraExtraLarge,
  ])
  func theButtonStandsUnderTheNameAtAccessibilitySizes(_ size: UIContentSizeCategory) async throws {
    let view = try await app(primer(camera: .granted), textSize: size)
    try await shows(view, text(.primerSentence))
    let name = try element(view, .primerAppName).frame
    let button = try element(view, .primerCta).frame
    let sentence = try element(view, .primerSentence).frame
    #expect(name.maxY <= button.minY, "\(name) \(button)")
    #expect(button.maxY <= sentence.minY, "\(button) \(sentence)")
    #expect(button.maxY <= HostedView.size.height, "\(button)")
    // VoiceOver still says what the screen is for first.
    let order = view.elements.compactMap(\.identifier)
    #expect(
      order
        == [L10nKey.primerAppName, .primerSentence, .primerCta, .primerLinkSettings].map(
          \.rawValue))
  }

  @Test(arguments: [
    (CameraStatus.granted, UIContentSizeCategory.large), (.denied, .accessibilityExtraExtraLarge),
    (.notDetermined, .accessibilityExtraExtraLarge),
  ])
  func otherwiseTheButtonStandsUnderTheSentence(
    _ status: CameraStatus, _ size: UIContentSizeCategory
  ) async throws {
    let view = try await app(primer(camera: status), textSize: size)
    try await shows(view, text(.primerSentence))
    let sentence = try element(view, .primerSentence).frame
    #expect(try element(view, .primerCta).frame.minY >= sentence.maxY)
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

  /// A deletion that failed leaves letters behind, and the way to them stays.
  @Test func theSavedLettersLinkStaysWhileADeletionHasFailed() async throws {
    let file = SavedFiles(folder: test.history)
    try FileManager.default.createDirectory(at: test.history, withIntermediateDirectories: true)
    try Data("x".utf8).write(to: file.record(UUID()))
    try file.lock()
    defer { try? file.unlock() }
    let model = primer(camera: .granted, history: false)
    await model.history.retryPending()
    #expect(!model.settings.historyEnabled)
    #expect(model.history.isOn)
    let view = try await app(model)
    try await tap(view, .primerLinkHistory)
    try await HostedView.wait(for: "History") { model.path == [.history] }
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
    // The bare language: VoiceOver may not know a mark such as "en_GB".
    #expect(chip.spokenLanguages.first == language.rawValue, "\(chip.spokenLanguages)")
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
  }

  /// screens.md 2.3 (P134): the quiet links stand at the top and VoiceOver meets them after the
  /// buttons, whether the buttons are pinned or scroll with the page.
  @Test(arguments: [
    UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityLarge,
    .accessibilityExtraExtraLarge,
  ])
  func voiceOverMeetsTheLinksLast(_ size: UIContentSizeCategory) async throws {
    let model = primer(camera: .notDetermined, history: true)
    let view = try await app(model, textSize: size)
    try await shows(view, text(.primerSentence))
    let wanted: [L10nKey] = [
      .primerAppName, .primerSentence, .primerDialogHint, .primerA11yDialogWord, .primerCta,
      .primerLinkHistory, .primerLinkSettings,
    ]
    #expect(view.elements.compactMap(\.identifier) == wanted.map(\.rawValue))
  }

  /// P90: the system's question covers the screen from 34 % of its height, so the word to tap
  /// stands above that.
  @Test(arguments: AppLanguage.allCases)
  func theWordToTapStandsInTheUpperThird(_ language: AppLanguage) async throws {
    let model = primer(camera: .notDetermined)
    model.l10n.setLanguage(language)
    for size in [
      UIContentSizeCategory.extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge,
      .extraExtraExtraLarge,
    ] {
      let view = try await app(model, textSize: size)
      try await shows(view, text(.primerSentence, language))
      let bottom = try element(view, .primerA11yDialogWord).frame.maxY
      #expect(bottom <= HostedView.size.height * 0.34, "\(size.rawValue)")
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

  @Test func theCameraOnLineGoesWhenTheCameraIsTurnedOffAgain() async throws {
    let model = primer(camera: .denied)
    let view = try await app(model)
    try await shows(view, text(.primerSentence))
    test.camera.status = .granted
    model.becameActive()
    try await shows(view, text(.primerCameraOn))
    test.camera.status = .denied
    model.becameActive()
    #expect(!model.cameraWasTurnedOn)
    try await HostedView.wait(for: "the line to go") { !has(view, .primerCameraOn) }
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
    // P194: that the camera is off comes first, what to do under it.
    let sentence = try element(view, .deniedSentence)
    let manual = try element(view, .deniedManualHeading)
    #expect(sentence.label == text(.deniedSentence, language))
    #expect(sentence.traits.contains(.header))
    #expect(!manual.traits.contains(.header))
    #expect(sentence.frame.maxY <= manual.frame.minY)
    // The sign of the Settings app, not one that looks like a button.
    #expect(CameraDeniedPage.steps.first?.symbol == .gearshape)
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
    #expect(!has(view, .deniedManualHeading))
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

  private static let small = HostedView.Screen(
    size: CGSize(width: 375, height: 667), top: 20, bottom: 0)

  /// Each button can be scrolled into the room of a small phone and a finger there is on the page.
  private func reachesAll(_ view: HostedView, _ keys: [L10nKey]) async throws {
    for key in keys {
      try await HostedView.wait(for: key.rawValue) { has(view, key) }
      try view.reach(key.rawValue)
    }
  }

  private func largest(_ model: AppModel) async throws -> HostedView {
    try await app(model, textSize: .accessibilityExtraExtraExtraLarge, on: Self.small)
  }

  @Test(arguments: AppLanguage.allCases)
  func theButtonsCanBeReachedAtTheLargestSize(_ language: AppLanguage) async throws {
    let first = driver.model()
    first.l10n.setLanguage(language)
    try await reachesAll(
      try await largest(first), [.langOptionSo, .langOptionNb, .langOptionEn, .langContinue])

    // Stored, not chosen: a screen that has just taken another's place takes no finger at first.
    let settings = AppSettings(defaults: test.defaults)
    settings.language = language
    let unread = driver.model()
    #expect(unread.stage == .promise)
    let promised = try await largest(unread)
    // "I understand" takes no finger at first (P196).
    try await Task.sleep(for: .milliseconds(1_300))
    try await reachesAll(promised, [.privacyPolicyLink, .privacyCta])

    let asking = primer(camera: .notDetermined, history: true)
    asking.l10n.setLanguage(language)
    try await reachesAll(
      try await largest(asking),
      [.primerCta, .primerLinkHistory, .primerLinkSettings])

    let off = primer(camera: .denied)
    off.l10n.setLanguage(language)
    off.startScan()
    try await reachesAll(try await largest(off), [.deniedNotNow])

    let link = try await HostedView(
      language: language, textSize: .accessibilityExtraExtraExtraLarge, on: Self.small
    ) {
      NavigationStack { CameraDeniedView(model: off, form: .link) }
    }
    try await reachesAll(link, [.deniedCta, .deniedNotNow])
  }

  /// P136: on a small phone the picture of the camera gives way, so that the whole sentence
  /// stands above the pinned buttons.
  @Test(arguments: AppLanguage.allCases, [false, true])
  func theSentenceStandsAboveTheButtonsOnASmallPhone(
    _ language: AppLanguage, _ history: Bool
  ) async throws {
    let model = primer(camera: .notDetermined, history: history)
    model.l10n.setLanguage(language)
    let view = try await app(model, on: Self.small)
    try await shows(view, text(.primerSentence, language))
    let sentence = try element(view, .primerSentence).frame
    let button = try element(view, .primerCta).frame
    #expect(sentence.maxY <= button.minY, "\(sentence) under \(button)")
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
    try expectWhole(language, size, "primer, top bar") {
      CameraPrimerTopBar(model: asking)
    }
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
  /// Scrolls the element to the middle of the page, as far as the page goes, and expects all of it
  /// in the room that is left and the page under a finger in its middle.
  func reach(
    _ identifier: String, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    func scrollView(in view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(scrollView).first
    }
    let page = try #require(
      navigation?.topViewController?.view.flatMap(scrollView), sourceLocation: sourceLocation)
    func element() throws -> Element {
      try #require(
        elements.first { $0.identifier == identifier }, "no \(identifier)",
        sourceLocation: sourceLocation)
    }
    let room = page.convert(page.bounds.inset(by: page.adjustedContentInset), to: nil)
    let start = -page.adjustedContentInset.top
    let end = max(
      page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height, start)
    let wanted = page.contentOffset.y + (try element().frame.midY - room.midY)
    page.contentOffset.y = min(max(wanted, start), end)
    page.layoutIfNeeded()
    let frame = try element().frame
    #expect(
      room.insetBy(dx: -1, dy: -1).contains(frame), "\(identifier) \(frame) not in \(room)",
      sourceLocation: sourceLocation)
    #expect(
      touched(x: frame.midX, y: frame.midY)?.isDescendant(of: page) == true,
      "a finger misses \(identifier)", sourceLocation: sourceLocation)
  }
}
