import LetterPipeline
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The settings list (screens.md 2.13), in the app and with the real store.
@MainActor @Suite(.serialized, .timeLimit(.minutes(3)))
struct SettingsTests {
  /// High enough for all rows.
  private static let tall = HostedView.Screen(
    size: CGSize(width: 402, height: 1800), top: 62, bottom: 34)

  private let driver: ModelDriver
  private var file: SavedFiles { SavedFiles(folder: driver.test.history) }

  init() throws { driver = try ModelDriver() }

  // MARK: Helpers

  @MainActor private final class Moves { var count = 0 }
  private let moves = Moves()

  /// On the settings list. With history on there is one saved letter.
  private func model(history isOn: Bool, _ language: AppLanguage = .en) async throws -> AppModel {
    AppSettings(defaults: driver.test.defaults).historyEnabled = isOn
    let model = driver.readyModel()
    model.settings.language = language
    model.l10n.setLanguage(language)
    if isOn { try await save(in: model) }
    await settled(model)
    model.open(.settings)
    #expect(model.path == [.settings])
    return model
  }

  private func save(in model: AppModel) async throws {
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
    _ = try #require(await model.history.save(letter, ModelDriver.result))
  }

  /// Returns when all that was asked of the store is done.
  private func settled(_ model: AppModel) async {
    await Task { _ = await model.history.load(UUID()) }.value
  }

  private func app(
    _ model: AppModel, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = Self.tall
  ) async throws -> HostedView {
    let host = try await HostedView(textSize: textSize, on: screen) {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.moveVoiceOver) { [moves] _ in moves.count += 1 }
    }
    try await rest(host, model)
    return host
  }

  private func isMoving(_ host: HostedView) -> Bool {
    host.navigation?.transitionCoordinator != nil || host.sheet?.isBeingPresented == true
      || host.sheet?.isBeingDismissed == true
  }

  private func rest(
    _ host: HostedView, _ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: "\(model.path)", sourceLocation: sourceLocation) {
      host.navigation?.viewControllers.count == model.path.count + 1 && !isMoving(host)
    }
  }

  private func has(_ key: L10nKey, _ host: HostedView) -> Bool {
    host.elements.contains { $0.identifier == key.rawValue }
  }

  private func element(
    _ key: L10nKey, in host: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    let all = host.elements.filter { $0.identifier == key.rawValue }
    try #require(all.count == 1, "\(key): \(all.count)", sourceLocation: sourceLocation)
    return all[0]
  }

  private func text(_ key: L10nKey, _ language: AppLanguage = .en) -> String {
    LocalizationController(language: language).text(key)
  }

  private func isOff(_ host: HostedView) -> Bool {
    host.elements.contains {
      $0.identifier == L10nKey.settingsHistory.rawValue && $0.traits.contains(.button)
    }
  }

  private func isSheetShown(_ host: HostedView) -> Bool {
    host.sheet != nil && !isMoving(host) && has(.hsheetCta, host)
  }

  private func openSheet(_ host: HostedView) async throws {
    try element(.settingsHistory, in: host).activate()
    try await HostedView.wait(for: "the sheet") { isSheetShown(host) }
  }

  /// Until an alert stands on the screen, another one than `old`.
  private func alert(
    _ host: HostedView, after old: UIViewController? = nil,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> UIAlertController {
    try await HostedView.wait(for: "the alert", sourceLocation: sourceLocation) {
      host.sheet is UIAlertController && host.sheet !== old && !isMoving(host)
        && host.sheet?.view.window != nil
    }
    return try #require(host.sheet as? UIAlertController)
  }

  private func press(_ key: L10nKey, in host: HostedView) throws {
    try host.element(text(key)).activate()
  }

  // MARK: The rows

  private struct Row: Equatable {
    let key: L10nKey
    var value: L10nKey?
    var line: L10nKey?
    var isButton = true
  }

  private func rows(history isOn: Bool, _ language: AppLanguage) -> [Row] {
    let saved: [Row] =
      isOn
      ? [
        Row(
          key: .settingsHistory, value: .settingsHistoryOn, line: .settingsHistoryOnLine,
          isButton: false),
        Row(key: .settingsHistoryTurnOffButton),
      ]
      : [Row(key: .settingsHistory, value: .settingsHistoryOff, line: .settingsHistoryOffLine)]
    return [Row(key: .settingsLanguage, value: language.endonym)] + saved + [
      Row(key: .settingsDeleteAll, line: .settingsDeleteAllLine),
      Row(key: .settingsSupport, line: .settingsSupportLine),
      Row(key: .settingsPrivacy), Row(key: .settingsAiInfo),
      Row(key: .settingsAbout, line: .privacyNotOffice),
    ]
  }

  /// Each row is one element with what belongs to it: its value, then its line.
  @Test(arguments: AppLanguage.allCases, [false, true])
  func theRowsAreInOrder(language: AppLanguage, isOn: Bool) async throws {
    let model = try await model(history: isOn, language)
    let host = try await app(model)
    let title = try host.element(text(.settingsTitle, language)).frame
    let page = host.elements.filter {
      ![text(.settingsTitle, language), text(.navBack, language)].contains($0.label)
    }
    let expected = rows(history: isOn, language)
    #expect(page.map(\.identifier) == expected.map(\.key.rawValue))
    for (shown, row) in zip(page, expected) {
      #expect(shown.label == text(row.key, language))
      #expect(
        shown.value
          == [row.value, row.line].compactMap { $0.map { text($0, language) } }
          .joined(separator: ", "))
      #expect(shown.traits.contains(.button) == row.isButton, "\(row.key)")
      #expect(shown.frame.height >= 56 && shown.frame.minY >= title.maxY, "\(row.key)")
    }
  }

  /// Red alone does not say that something is deleted.
  @Test func destructiveRowsSaySoInWords() async throws {
    let words: [AppLanguage: String] = [.so: "tirtir", .nb: "slett", .en: "delete"]
    let model = try await model(history: true)
    let host = try await app(model)
    for (language, word) in words {
      model.l10n.setLanguage(language)
      try await HostedView.wait(for: "\(language)") {
        host.elements.contains { $0.label == text(.settingsLanguage, language) }
      }
      for key in [L10nKey.settingsDeleteAll, .settingsHistoryTurnOffButton] {
        let label = try element(key, in: host).label
        #expect(label.localizedCaseInsensitiveContains(word), "\(label)")
      }
    }
  }

  @Test(arguments: [
    (L10nKey.settingsLanguage, Route.language), (.settingsSupport, .support),
    (.settingsPrivacy, .privacyPolicy), (.settingsAiInfo, .aiInfo), (.settingsAbout, .about),
  ])
  func aRowLeadsToItsPage(key: L10nKey, route: Route) async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    let row = try element(key, in: host)
    row.activate()
    row.activate()
    #expect(model.path == [.settings, route])
    try await rest(host, model)
    try press(.navBack, in: host)
    #expect(model.path == [.settings])
    try await rest(host, model)
    try press(.navBack, in: host)
    #expect(model.path == [])
  }

  @Test func theLanguagesValueFollows() async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    #expect(try element(.settingsLanguage, in: host).value == "English")
    try element(.settingsLanguage, in: host).activate()
    try await rest(host, model)
    try element(.langOptionNb, in: host).activate()
    #expect(model.path == [.settings])
    try await rest(host, model)
    #expect(try element(.settingsLanguage, in: host).value == "Norsk")
    #expect(try element(.settingsLanguage, in: host).label == "Språk")
    model.l10n.setLanguage(.so)
    try await HostedView.wait(for: "Somali") {
      (try? element(.settingsLanguage, in: host).value) == "Soomaali"
    }
  }

  // MARK: Delete all data

  /// The row is there whether letters are saved or not.
  @Test(arguments: [false, true])
  func deleteAllVisibleWhenHistoryOff(isOn: Bool) async throws {
    let model = try await model(history: isOn)
    let host = try await app(model)
    try element(.settingsDeleteAll, in: host).activate()
    let alert = try await alert(host)
    #expect(alert.title == text(.confirmDeleteEverythingTitle))
    try press(.confirmCancel, in: host)
  }

  /// Cancel deletes nothing, and the row asks again at once. Then the app is a new one.
  @Test(arguments: [false, true])
  func deleteAllAsksAndBeginsAgain(isOn: Bool) async throws {
    let model = try await model(history: isOn)
    let host = try await app(model)
    let stored = driver.test.stored.keys.sorted()
    let row = try element(.settingsDeleteAll, in: host)
    row.activate()
    let first = try await alert(host)
    #expect(first.title == text(.confirmDeleteEverythingTitle))
    #expect(first.message == text(.confirmDeleteEverythingNote))
    #expect(first.actions.map(\.title) == [text(.confirmDelete), text(.confirmCancel)])
    #expect(first.actions.map(\.style) == [.destructive, .cancel])
    try press(.confirmCancel, in: host)
    row.activate()
    _ = try await alert(host, after: first)
    #expect(model.path == [.settings] && model.stage == .main)
    #expect(driver.test.stored.keys.sorted() == stored)
    #expect(try file.records().count == (isOn ? 1 : 0))

    try await host.agree(text(.confirmDelete))
    try await HostedView.wait(for: "Language Select") {
      host.sheet == nil && has(.langOptionSo, host) && !model.isDeletingEverything
    }
    #expect(model.stage == .language && model.path == [])
    #expect(model.l10n.language == .so && model.settings.language == nil)
    #expect(!model.history.isOn && model.history.rows.isEmpty && !file.folderExists)
    #expect(driver.test.stored.keys.sorted() == [])
  }

  // MARK: While everything is deleted

  private func isDimmed(_ element: HostedView.Element) -> Bool {
    element.traits.contains(.notEnabled)
  }

  @Test(arguments: [false, true])
  func noControlWorksWhileEverythingIsDeleted(isOn: Bool) async throws {
    let model = try await model(history: isOn)
    let host = try await app(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    // The button has no identifier, only its name.
    try await HostedView.wait(for: "no way back") {
      !host.elements.contains { $0.label == text(.navBack) }
    }
    let keys: [L10nKey] = [
      .settingsLanguage, isOn ? .settingsHistoryTurnOffButton : .settingsHistory,
      .settingsDeleteAll, .settingsSupport, .settingsPrivacy, .settingsAiInfo, .settingsAbout,
    ]
    for key in keys {
      let control = try element(key, in: host)
      #expect(isDimmed(control), "\(key)")
      control.activate()
    }
    try await Task.sleep(for: .milliseconds(700))
    #expect(host.sheet == nil && model.path == [.settings])
    disk.release()
    await deleting.value
  }

  /// The sheet was opened just before.
  @Test func theSheetDoesNothingWhileEverythingIsDeleted() async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    try await openSheet(host)
    // Until then its buttons take no tap anyway.
    try await Task.sleep(for: .milliseconds(1_300))
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    try await Task.sleep(for: .milliseconds(100))
    for key in [L10nKey.sheetClose, .hsheetNotNow, .hsheetCta] {
      let control = try element(key, in: host)
      #expect(isDimmed(control), "\(key)")
      control.activate()
    }
    try await Task.sleep(for: .milliseconds(700))
    #expect(isSheetShown(host))
    disk.release()
    await deleting.value
    await settled(model)
    #expect(!model.history.isOn && !file.folderExists)
  }

  /// `history.turnOn()` would wait in the store's queue and come behind the deletion (P181).
  @Test func savingIsNotTurnedOnWhileEverythingIsDeleted() async throws {
    let model = try await model(history: false)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    let deleting = Task { await model.deleteEverything() }
    try await HostedView.wait(for: "the start") { model.isDeletingEverything }
    let turningOn = Task { await model.turnOnHistory() }
    await disk.settle()
    disk.release()
    await deleting.value
    await turningOn.value
    await settled(model)
    #expect(!model.history.isOn && !model.settings.historyEnabled)

    let next = driver.model()
    next.launch()
    await settled(next)
    #expect(!next.history.isOn && !next.settings.historyEnabled && !file.folderExists)
    // With nothing being deleted it does turn saving on.
    await next.turnOnHistory()
    #expect(next.history.isOn && next.settings.historyEnabled)
  }

  // MARK: Turning saving on

  @Test func turningOnFromTheSheet() async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    try await openSheet(host)
    #expect(!model.history.isOn && !file.folderExists)
    let turnOn = try element(.hsheetCta, in: host)
    turnOn.activate()
    turnOn.activate()
    try await HostedView.wait(for: "On") { host.sheet == nil && has(.settingsHistory, host) }
    try await HostedView.wait(for: "the button") { has(.settingsHistoryTurnOffButton, host) }
    #expect(!isOff(host))
    #expect(model.settings.historyEnabled && model.history.isOn)
    #expect(model.path == [.settings])
    // The row that was pressed is another one now, so VoiceOver is led to it, once.
    try await HostedView.wait(for: "VoiceOver") { moves.count > 0 }
    try await Task.sleep(for: .milliseconds(700))
    #expect(moves.count == 1)
    #expect(host.sheet == nil)
  }

  enum WayOut: CaseIterable { case notNow, close, scrub, swipe }

  /// Twice, and the row is pressed again as soon as the sheet goes.
  @Test(arguments: WayOut.allCases)
  func anyOtherWayOutChangesNothing(way: WayOut) async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    let row = try element(.settingsHistory, in: host)
    let stored = driver.test.stored.keys.sorted()
    for _ in 1...2 {
      row.activate()
      try await HostedView.wait(for: "the sheet") { isSheetShown(host) }
      let sheet = try #require(host.sheet)
      switch way {
      case .notNow: try element(.hsheetNotNow, in: host).activate()
      case .close: try element(.sheetClose, in: host).activate()
      case .scrub: #expect(try element(.hsheetHeading, in: host).escape())
      case .swipe:
        #expect(!sheet.isModalInPresentation)
        sheet.dismiss(animated: true)
      }
    }
    try await HostedView.wait(for: "its end") { host.sheet == nil }
    try await Task.sleep(for: .milliseconds(700))
    #expect(host.sheet == nil)
    await settled(model)
    #expect(!model.settings.historyEnabled && !model.history.isOn)
    #expect(!file.folderExists)
    #expect(driver.test.stored.keys.sorted() == stored)
    #expect(isOff(host))
    #expect(moves.count == 0)
  }

  /// "Not now" and "Turn on history" with two fingers: the first counts.
  @Test func turnOnAfterNotNowDoesNothing() async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    try await openSheet(host)
    let turnOn = try element(.hsheetCta, in: host)
    try element(.hsheetNotNow, in: host).activate()
    turnOn.activate()
    try await HostedView.wait(for: "its end") { host.sheet == nil }
    await settled(model)
    #expect(!model.history.isOn && !file.folderExists)
  }

  // MARK: A quick finger

  private static let small = HostedView.Screen(
    size: CGSize(width: 375, height: 667), top: 20, bottom: 0)

  /// The second half of a double tap on the row must not turn saving on: nobody has read the
  /// promises by then (P165). Checked is that "Turn on history" does not come to rest over the row,
  /// and that a finger does not touch the list under the sheet in the end. While the sheet slides
  /// in, its elements tell the place where it will rest, so what is over the row on the way there is
  /// not checked.
  ///
  /// That the button also takes no tap at first is tested with the sheet, in `FreshResultTests`.
  @Test(
    arguments: [
      UIContentSizeCategory.large, .extraExtraLarge, .extraExtraExtraLarge, .accessibilityMedium,
      .accessibilityExtraLarge,
    ], [true, false])
  func aDoubleTapOnTheRowMeetsNoButton(
    textSize: UIContentSizeCategory, isSmall: Bool
  ) async throws {
    let screen = isSmall ? Self.small : .iPhone17
    let model = try await model(history: false)
    let host = try await app(model, textSize: textSize, on: screen)
    let list = try #require(host.navigation?.view)
    let clock = ContinuousClock()
    for language in AppLanguage.allCases {
      model.l10n.setLanguage(language)
      try await HostedView.wait(for: "\(language)") {
        host.elements.contains { $0.label == text(.settingsHistory, language) }
      }
      let row = try element(.settingsHistory, in: host).frame.intersection(screen.room)
      let inside = row.insetBy(dx: 8, dy: 8)
      try #require(!inside.isEmpty)
      let places = [inside.minX, inside.midX, inside.maxX].flatMap { x in
        [inside.minY, inside.midY, inside.maxY].map { CGPoint(x: x, y: $0) }
      }
      func touchesList(_ place: CGPoint) -> Bool {
        host.touched(x: place.x, y: place.y)?.isDescendant(of: list) == true
      }
      #expect(places.allSatisfy(touchesList), "\(language)")

      try element(.settingsHistory, in: host).activate()
      let start = clock.now
      var met: [String] = []
      while clock.now - start < .milliseconds(700) || !isSheetShown(host) {
        try #require(clock.now - start < .seconds(10))
        let buttons = host.elements.filter { $0.identifier == L10nKey.hsheetCta.rawValue }
        for place in places where buttons.contains(where: { $0.frame.contains(place) }) {
          met.append("\(clock.now - start): \(place)")
        }
        try await Task.sleep(for: .milliseconds(8))
      }
      #expect(met.isEmpty, "\(language): \(met.count), \(met.first ?? "")")
      #expect(!places.contains(where: touchesList), "\(language)")
      #expect(!model.history.isOn && !file.folderExists)
      try element(.sheetClose, in: host).activate()
      try await HostedView.wait(for: "its end") { host.sheet == nil }
    }
  }

  // MARK: Saving is on

  @Test func historyRowWhenOnIsNotTappable() async throws {
    let model = try await model(history: true)
    let host = try await app(model)
    let row = try element(.settingsHistory, in: host)
    #expect(row.traits.isDisjoint(with: [.button, .link]))
    row.activate()
    try await Task.sleep(for: .milliseconds(700))
    #expect(host.sheet == nil && model.path == [.settings])
    #expect(model.history.isOn)
  }

  /// A setting that is lost while there are letters looks the same as "On" (P117).
  @Test func aLostSettingLooksLikeOn() async throws {
    let first = try await model(history: true)
    let usual = try await app(first).elements.map { "\($0.label) \($0.value)" }
    driver.test.defaults.removeObject(forKey: "historyEnabled")
    let model = driver.readyModel()
    model.l10n.setLanguage(.en)
    await settled(model)
    model.open(.settings)
    #expect(model.history.isOn && !model.settings.historyEnabled)
    let host = try await app(model)
    #expect(host.elements.map { "\($0.label) \($0.value)" } == usual)
    try element(.settingsHistoryTurnOffButton, in: host).activate()
    _ = try await alert(host)
    try await host.agree(text(.confirmTurnOffCta))
    try await HostedView.wait(for: "Off") { isOff(host) }
    #expect(!model.history.isOn && !file.folderExists)
  }

  // MARK: Turning saving off

  @Test func turningOffAsksFirst() async throws {
    let model = try await model(history: true)
    let host = try await app(model)
    try element(.settingsHistoryTurnOffButton, in: host).activate()
    let alert = try await alert(host)
    #expect(alert.preferredStyle == .alert)
    #expect(alert.title == text(.confirmTurnOffTitle))
    #expect((alert.message ?? "") == "")
    #expect(
      Set(alert.actions.map(\.title)) == [text(.confirmTurnOffCta), text(.confirmCancel)])
    #expect(
      alert.actions.first { $0.title == text(.confirmTurnOffCta) }?.style == .destructive)
    #expect(alert.actions.first { $0.title == text(.confirmCancel) }?.style == .cancel)
    #expect(model.history.isOn)
    #expect(try file.records().count == 1)

    try await host.agree(text(.confirmTurnOffCta))
    try await HostedView.wait(for: "Off") { host.sheet == nil && isOff(host) }
    #expect(!has(.settingsHistoryTurnOffButton, host))
    #expect(!model.settings.historyEnabled && !model.history.isOn)
    #expect(!file.folderExists)
    #expect(model.counters.total(.deletedAll) == 1)
    #expect(model.path == [.settings])
    try await HostedView.wait(for: "VoiceOver") { moves.count > 0 }
    try await Task.sleep(for: .milliseconds(700))
    #expect(moves.count == 1)

    // And on again.
    try await openSheet(host)
    try element(.hsheetCta, in: host).activate()
    try await HostedView.wait(for: "On") { host.sheet == nil && !isOff(host) }
    #expect(model.history.isOn)
  }

  /// Cancel, the button at every moment after it, and "Delete and turn off".
  @Test(arguments: [0, 50, 150, 300, 450, 600, 900])
  func theAlertOpensAgainRightAfterCancel(milliseconds: Int) async throws {
    let model = try await model(history: true)
    let host = try await app(model)
    let button = try element(.settingsHistoryTurnOffButton, in: host)
    button.activate()
    let first = try await alert(host)
    try press(.confirmCancel, in: host)
    if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
    button.activate()
    let second = try await alert(host, after: first)
    // A late word about the first closing must not close it.
    try await Task.sleep(for: .milliseconds(1200))
    #expect(host.sheet === second && !isMoving(host))
    try press(.confirmCancel, in: host)
    try await HostedView.wait(for: "its end") { host.sheet == nil }
    // Nor open a third.
    try await Task.sleep(for: .milliseconds(700))
    #expect(host.sheet == nil)
    #expect(model.history.isOn && moves.count == 0)
    #expect(try file.records().count == 1)

    button.activate()
    _ = try await alert(host)
    try await host.agree(text(.confirmTurnOffCta))
    try await HostedView.wait(for: "Off") { isOff(host) }
    #expect(!file.folderExists)
  }

  /// Nothing says that it failed: it is still "On", and the same button tries again.
  @Test func aFailedTurnOffStaysOn() async throws {
    let model = try await model(history: true)
    let host = try await app(model)
    let before = host.elements.map { "\($0.label) \($0.value)" }
    try file.lock()
    defer { try? file.unlock() }
    var shown: UIAlertController?
    for _ in 1...2 {
      try element(.settingsHistoryTurnOffButton, in: host).activate()
      shown = try await alert(host, after: shown)
      try await host.agree(text(.confirmTurnOffCta))
      try await HostedView.wait(for: "its end") { host.sheet == nil }
      await settled(model)
      try await Task.sleep(for: .milliseconds(800))
      #expect(host.elements.map { "\($0.label) \($0.value)" } == before)
      #expect(!model.settings.historyEnabled && model.history.isOn)
      #expect(try file.records().count == 1)
      #expect(moves.count == 0)
    }
    try file.unlock()
    try element(.settingsHistoryTurnOffButton, in: host).activate()
    _ = try await alert(host, after: shown)
    try await host.agree(text(.confirmTurnOffCta))
    try await HostedView.wait(for: "Off") { isOff(host) }
    #expect(!file.folderExists)
  }

  // MARK: The start screen

  @Test func theLinkToSavedLettersComesAndGoes() async throws {
    let model = try await model(history: false)
    let host = try await app(model)
    func start() async throws -> Bool {
      model.back(from: .settings)
      try await rest(host, model)
      #expect(has(.primerLinkSettings, host))
      let isThere = has(.primerLinkHistory, host)
      try element(.primerLinkSettings, in: host).activate()
      try await rest(host, model)
      return isThere
    }
    #expect(try await !start())
    try await openSheet(host)
    try element(.hsheetCta, in: host).activate()
    try await HostedView.wait(for: "On") { host.sheet == nil && !isOff(host) }
    #expect(try await start())
    try element(.settingsHistoryTurnOffButton, in: host).activate()
    _ = try await alert(host)
    try await host.agree(text(.confirmTurnOffCta))
    try await HostedView.wait(for: "Off") { host.sheet == nil && isOff(host) }
    #expect(try await !start())
  }

  // MARK: Words

  /// In the list, the sheet and the alert.
  @Test(arguments: AppLanguage.allCases)
  func thereIsNoPlaceholder(language: AppLanguage) async throws {
    func check(_ host: HostedView, atLeast count: Int) {
      let words = host.elements.flatMap { [$0.label, $0.value, $0.hint] }.filter { !$0.isEmpty }
      #expect(words.count >= count)
      for text in words + [host.sheet?.title ?? ""] {
        for word in ["[", "founder", "aasaasaha", "grunnlegger"] {
          #expect(!text.localizedCaseInsensitiveContains(word), "\(text)")
        }
      }
    }
    let model = try await model(history: false, language)
    let host = try await app(model)
    check(host, atLeast: 14)
    try await openSheet(host)
    check(host, atLeast: 8)
    try element(.hsheetCta, in: host).activate()
    try await HostedView.wait(for: "On") { host.sheet == nil && !isOff(host) }
    check(host, atLeast: 15)
    try element(.settingsHistoryTurnOffButton, in: host).activate()
    _ = try await alert(host)
    check(host, atLeast: 3)
  }

  // MARK: Every size

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  /// Nothing ends in "…" and nothing is wider than the screen.
  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func nothingIsCut(textSize: DynamicTypeSize, language: AppLanguage) async throws {
    for isOn in [false, true] {
      let model = try await model(history: isOn, language)
      for width in [375, 402] as [CGFloat] {
        let shown = ShownLayouts()
        let screen = HostedView.Screen(
          size: CGSize(width: width, height: 4000), top: 20, bottom: 0)
        let host = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          SettingsView(model: model)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
              let _ = shown.store(layouts.map(\.layout))
              Color.clear.allowsHitTesting(false)
            }
        }
        let place: Comment = "\(isOn ? "on" : "off") at \(width)"
        #expect(shown.layouts.count >= (isOn ? 14 : 13), place)
        #expect(!shown.layouts.contains { $0.isTruncated }, place)
        #expect(host.elements.count == (isOn ? 8 : 7), place)
        #expect(
          host.elements.allSatisfy { $0.frame.minX >= 19.5 && $0.frame.maxX <= width - 19.5 },
          place)
      }
    }
  }
}
