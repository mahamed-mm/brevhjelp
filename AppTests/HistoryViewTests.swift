import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The list of saved letters (screens.md 2.12), in the app and with the real store.
@MainActor @Suite(.serialized, .timeLimit(.minutes(2)))
struct HistoryViewTests {
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"
  /// High enough for all rows of a test.
  private static let tall = HostedView.Screen(
    size: CGSize(width: 402, height: 2400), top: 62, bottom: 34)

  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }
  private var file: SavedFiles { SavedFiles(folder: test.history) }

  init() throws { driver = try ModelDriver() }

  // MARK: Helpers

  /// With history on. Nothing has been read yet.
  private func model(_ language: AppLanguage = .en) -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = language
    settings.promiseSeen = true
    settings.historyEnabled = true
    settings.aiSheetSeen = true
    return driver.model()
  }

  @discardableResult
  private func save(
    _ explanation: LetterExplanation? = RunningExample.explanation, on day: String = "2026-12-20",
    letter: String = ModelDriver.letter, in model: AppModel
  ) async throws -> UUID {
    test.now = try Date(day + "T12:00:00Z", strategy: .iso8601)
    let letter = LetterPipeline.prepare(try driver.document(letter))
    return try #require(
      await model.history.save(letter, LetterResult(alreadyGuarded: explanation)))
  }

  private func app(
    _ model: AppModel, phase: ScenePhase = .active, on screen: HostedView.Screen = Self.tall,
    notices: Notices? = nil
  ) async throws -> HostedView {
    let host = try await HostedView(language: model.l10n.language, on: screen) {
      RootView(model: model)
        .environment(\.scenePhase, phase)
        .environment(\.tellVoiceOver) { [notices] in notices?.told.append($0) }
        .environment(\.moveVoiceOver) { [notices] _ in notices?.moves += 1 }
    }
    try await settled(host, model)
    return host
  }

  @MainActor private final class Notices {
    var told: [VoiceOverNotice] = []
    var moves = 0
  }

  private func settled(
    _ host: HostedView, _ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: "\(model.path.count) screens", sourceLocation: sourceLocation) {
      host.navigation?.viewControllers.count == model.path.count + 1
        && host.navigation?.transitionCoordinator == nil
    }
  }

  private func rows(_ host: HostedView) -> [HostedView.Element] {
    host.elements.filter { $0.identifier == L10nKey.historyRowSaved.rawValue }
  }

  /// What stands under the title, in VoiceOver's order. The views of UIKit are listed with the bar
  /// after the page, so where the title is is asked of the screen.
  private func page(
    _ host: HostedView, under title: String, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> [String] {
    let bar = try host.element(title, sourceLocation: sourceLocation).frame
    let page = host.elements.filter { ![title, "Back"].contains($0.label) }
    #expect(page.allSatisfy { $0.frame.minY >= bar.maxY }, sourceLocation: sourceLocation)
    return page.map(\.label)
  }

  private func has(_ host: HostedView, _ key: L10nKey) -> Bool {
    host.elements.contains { $0.identifier == key.rawValue }
  }

  private func button(
    _ host: HostedView, _ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    try #require(
      host.elements.first { $0.identifier == key.rawValue }, "\(key)",
      sourceLocation: sourceLocation)
  }

  /// Until an alert stands on the screen, another one than `old`.
  private func alert(
    _ host: HostedView, after old: UIAlertController? = nil,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> UIAlertController {
    try await HostedView.wait(for: "the alert", sourceLocation: sourceLocation) {
      guard let alert = host.sheet as? UIAlertController else { return false }
      return alert !== old && !alert.isBeingPresented && !alert.isBeingDismissed
        && alert.view.window != nil
    }
    return try #require(host.sheet as? UIAlertController)
  }

  /// A button of the alert. "Delete all" is also the word on the button of the list, under it.
  private func press(
    _ host: HostedView, _ word: String, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    let button = try #require(
      host.elements.last { $0.label == word }, "\(word)", sourceLocation: sourceLocation)
    #expect(button.activate(), sourceLocation: sourceLocation)
  }

  // MARK: What is in the list

  @Test func theNewestIsFirst() async throws {
    let model = model()
    try await save(on: "2026-11-06", in: model)
    try await save(RunningExample.with { $0.confidence = .low }, on: "2026-12-20", in: model)
    try await save(RunningExample.informationExplanation, on: "2027-01-09", in: model)
    model.open(.history)
    let host = try await app(model)
    #expect(
      try page(host, under: "Saved letters") == [
        "Saved on this phone only. We cannot see them.",
        "NAV. information (informasjon). Letter date 5 January 2027. Saved 9 January 2027",
        """
        NAV. Not sure. a decision (vedtak). Letter date 12 December 2026. \
        Saved 20 December 2026
        """,
        "NAV. a decision (vedtak). Letter date 12 December 2026. Saved 6 November 2026",
        "Delete all",
      ])
    #expect(!has(host, .historyEmpty))
    for row in rows(host) {
      #expect(row.traits.contains(.button))
      #expect(row.frame.height >= 56)
    }
    #expect(rows(host).count == 3)
  }

  private struct Missing: Sendable {
    let row: HistoryRow
    let words: [String]
  }

  /// With and without each of sender, type and letter date, sure and not sure.
  private static let combinations: [Missing] = (0..<16).map { bits in
    let has = { (bit: Int) in bits & (1 << bit) != 0 }
    return Missing(
      row: HistoryRow(
        id: UUID(), sender: has(0) ? "Nordre Follo\nkommune" : nil,
        letterType: has(1) ? .innkalling : nil, letterDate: has(2) ? "2026-10-14" : nil,
        savedAt: Date(timeIntervalSince1970: 1_792_065_600), isNotSure: has(3)),
      words: [
        has(0) ? "Nordre Follo kommune" : nil, has(3) ? "Not sure" : nil,
        has(1) ? "an invitation to a meeting or appointment (innkalling)" : nil,
        has(2) ? "Letter date 14 October 2026" : nil, "Saved 15 October 2026",
      ].compactMap(\.self))
  }

  @Test func whatIsMissingIsLeftOut() async throws {
    let host = try await HostedView(
      language: .en, on: .init(size: CGSize(width: 402, height: 4000), top: 62, bottom: 34)
    ) {
      VStack { ForEach(Self.combinations, id: \.row.id) { HistoryCard(row: $0.row) {} } }
    }
    #expect(
      host.elements.map(\.label) == Self.combinations.map { $0.words.joined(separator: ". ") })
  }

  @Test func aSenderWithoutWordsAndADayThatIsNotThereAreLeftOut() async throws {
    let row = HistoryRow(
      id: UUID(), sender: " – ", letterType: nil, letterDate: "2026-02-31",
      savedAt: Date(timeIntervalSince1970: 1_792_065_600), isNotSure: false)
    let host = try await HostedView(language: .en) { HistoryCard(row: row) {} }
    #expect(try host.onlyElement().label == "Saved 15 October 2026")
  }

  /// The name and the word in parentheses are Norwegian in the letter, all else is in the app's
  /// language.
  @Test func aRowIsSpokenInItsLanguages() async throws {
    let row = try #require(Self.combinations.last).row
    let host = try await HostedView(language: .en) { HistoryCard(row: row) {} }
    let languages = try host.onlyElement().spokenLanguages.map { $0.prefix(2) }
    #expect(languages.first == "nb")
    #expect(languages.filter { $0 == "nb" }.count == 2)
    #expect(languages.contains("en"))
  }

  /// Nothing of the letter but the sender, the type and the dates.
  @Test func noOtherWordOfTheLetterIsThere() async throws {
    let model = model()
    let explanation = RunningExample.with {
      $0.sender = Self.canary
      $0.senderSourceQuote = nil
      $0.letterTypeSourceQuote = Self.canary
      $0.summarySo = Self.canary
      $0.summaryNbEasy = Self.canary
      $0.summaryEn = Self.canary
      $0.deadlineSourceQuote = Self.canary
      $0.contact = Contact(phone: nil, email: Self.canary, sourceQuote: Self.canary)
    }
    let id = try await save(
      explanation, letter: ModelDriver.letter + "\n" + Self.canary, in: model)
    model.open(.history)
    let host = try await app(model)
    let all = host.elements.flatMap { element in
      [element.label, element.value, element.hint, element.identifier ?? ""] + element.groups
    }
    #expect(all.contains("Delete all"))
    #expect(!all.contains { $0.contains("CANARY") || $0.contains(id.uuidString) })
    #expect(!all.contains { $0.contains("dagpenger") || $0.contains("deadline") })
    let names = Set(host.elements.compactMap(\.identifier).filter { $0.contains(".") })
    #expect(
      names.isSubset(of: ["history.storage_line", "history.row.saved", "history.delete_all"]))
    #expect(rows(host).count == 1)
  }

  // MARK: Empty

  /// While nobody knows whether there is something, nothing says that there is not.
  @Test func theEmptySentenceWaitsUntilTheListIsRead() async throws {
    let model = model()
    model.open(.history)
    #expect(!model.history.isLoaded)
    let host = try await app(model)
    #expect(has(host, .historyStorageLine))
    #expect(!has(host, .historyEmpty))
    #expect(!has(host, .historyDeleteAll))
    await model.history.retryPending()
    try await HostedView.wait(for: "the empty sentence") { has(host, .historyEmpty) }
    #expect(
      try page(host, under: "Saved letters") == [
        "Saved on this phone only. We cannot see them.",
        "No saved letters yet. The next letter you scan will appear here.",
      ])
  }

  // MARK: Ways out

  @Test func aRowOpensItsLetter() async throws {
    let model = model()
    let first = try await save(on: "2026-11-06", in: model)
    try await save(on: "2026-12-20", in: model)
    model.open(.history)
    let host = try await app(model)
    let row = try #require(rows(host).last)
    row.activate()
    row.activate()
    // The letter is read first.
    try await HostedView.wait(for: "the letter") { model.path == [.history, .saved(first)] }
    try await settled(host, model)
    model.back(from: .saved(first))
    try await settled(host, model)
    try host.element("Back").activate()
    #expect(model.path == [])
  }

  /// Watches the screen until the list is gone, and fails when it says "No saved letters yet".
  private func leaves(
    _ host: HostedView, _ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    var saidEmpty = false
    try await HostedView.wait(for: "the start screen", sourceLocation: sourceLocation) {
      if has(host, .historyEmpty) { saidEmpty = true }
      return model.path == [] && host.navigation?.viewControllers.count == 1
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!saidEmpty, sourceLocation: sourceLocation)
  }

  /// As when the app comes to the front and ends a deletion that had failed.
  @Test func theListIsLeftWhenHistoryGoesOff() async throws {
    let model = model()
    try await save(in: model)
    model.open(.history)
    let host = try await app(model)
    #expect(await model.history.turnOffAndDelete())
    try await leaves(host, model)
  }

  /// The letters are there and their setting is lost. With the last one history is off.
  @Test func theListIsLeftWithTheLastLetterWithoutItsSetting() async throws {
    let model = model()
    let id = try await save(in: model)
    model.open(.history)
    let host = try await app(model)
    model.settings.historyEnabled = false
    #expect(model.history.isOn)
    try button(host, .historyDeleteAll).activate()
    _ = try await alert(host)
    try await host.agree("Delete all")
    try await leaves(host, model)
    #expect(try file.names() == [])

    // The same from the letter itself: the list only comes to go.
    model.settings.historyEnabled = true
    await model.history.retryPending()
    let second = try await save(in: model)
    #expect(second != id)
    model.open(.history)
    try await settled(host, model)
    model.open(.saved(second))
    try await settled(host, model)
    model.settings.historyEnabled = false
    #expect(await model.history.delete(second))
    #expect(!model.history.isOn)
    model.letterDeleted(from: .saved(second))
    try await leaves(host, model)
  }

  // MARK: Delete all

  @Test func deleteAllAsksFirst() async throws {
    let model = model()
    try await save(on: "2026-11-06", in: model)
    try await save(on: "2026-12-20", in: model)
    model.open(.history)
    let notices = Notices()
    let host = try await app(model, notices: notices)

    // Cancelled twice, and pressed again when the alert has just gone, and before it has.
    var shown: UIAlertController?
    for waits in [true, false] {
      try button(host, .historyDeleteAll).activate()
      let alert = try await alert(host, after: shown)
      shown = alert
      #expect(alert.preferredStyle == .alert)
      #expect(alert.title == "Delete all saved letters?")
      #expect((alert.message ?? "") == "")
      #expect(Set(alert.actions.map(\.title)) == ["Delete all", "Cancel"])
      #expect(alert.actions.first { $0.title == "Delete all" }?.style == .destructive)
      #expect(alert.actions.first { $0.title == "Cancel" }?.style == .cancel)
      let deleteAll = try button(host, .historyDeleteAll)
      try press(host, "Cancel")
      if waits {
        try await HostedView.wait(for: "the end of the alert") { host.sheet == nil }
      } else {
        deleteAll.activate()
      }
      #expect(model.history.rows.count == 2)
    }
    _ = try await alert(host, after: shown)
    #expect(model.history.rows.count == 2)
    #expect(try file.records().count == 2)
    #expect(notices.moves == 0)

    try await host.agree("Delete all")
    try await HostedView.wait(for: "the empty sentence") { has(host, .historyEmpty) }
    #expect(rows(host).isEmpty)
    #expect(!has(host, .historyDeleteAll))
    #expect(try file.records().isEmpty)
    #expect(model.counters.total(.deletedAll) == 1)
    #expect(model.path == [.history])
    // VoiceOver goes to the sentence, once.
    try await HostedView.wait(for: "VoiceOver") { notices.moves > 0 }
    try await HostedView.wait(for: "the end of the alert") { host.sheet == nil }
    #expect(notices.moves == 1)
  }

  /// Nothing says that it failed. The letters are still there, and so is the button.
  @Test func whatCouldNotBeDeletedStays() async throws {
    let model = model()
    try await save(on: "2026-11-06", in: model)
    try await save(on: "2026-12-20", in: model)
    model.open(.history)
    let notices = Notices()
    let host = try await app(model, notices: notices)
    let before = host.elements.map(\.label)
    try file.lock()
    defer { try? file.unlock() }
    try button(host, .historyDeleteAll).activate()
    let first = try await alert(host)
    try await host.agree("Delete all")
    try await HostedView.wait(for: "the end of the alert") { host.sheet == nil }
    // Behind the deletion, and longer than VoiceOver is waited for.
    _ = await model.history.load(UUID())
    try await Task.sleep(for: .milliseconds(800))
    #expect(host.elements.map(\.label) == before)
    #expect(notices.moves == 0)

    try file.unlock()
    try button(host, .historyDeleteAll).activate()
    _ = try await alert(host, after: first)
    try await host.agree("Delete all")
    try await HostedView.wait(for: "the empty sentence") { has(host, .historyEmpty) }
  }

  // MARK: VoiceOver

  /// When a letter is gone, VoiceOver begins the list anew. Else it stays where it was.
  @Test func theListTellsVoiceOverThatALetterIsGone() async throws {
    let model = model()
    let first = try await save(on: "2026-11-06", in: model)
    let second = try await save(on: "2026-12-20", in: model)
    model.open(.history)
    let notices = Notices()
    let host = try await app(model, notices: notices)
    #expect(notices.told == [.screenChanged])
    model.open(.saved(first))
    try await settled(host, model)
    model.back(from: .saved(first))
    try await settled(host, model)
    #expect(notices.told == [.screenChanged])
    model.open(.saved(second))
    try await settled(host, model)
    // With the buttons, as a user does it. SwiftUI tells the list that it has gone some hundredths of
    // a second after the slide, and only then does the list note which letters there are. No user can
    // delete one before that.
    try button(host, .resultDelete).activate()
    _ = try await alert(host)
    try await host.agree("Delete")
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    try await settled(host, model)
    try await HostedView.wait(for: "the notice") { notices.told.count == 2 }
    #expect(notices.told == [.screenChanged, .screenChanged])
    #expect(rows(host).count == 1)
  }

  /// The list comes in the place of the result, without a slide.
  @Test func theListTellsVoiceOverWhenItTakesThePlaceOfAResult() async throws {
    AppSettings(defaults: test.defaults).historyEnabled = true
    let model = try await driver.model(in: .finished)
    model.settings.aiSheetSeen = true
    await model.saving?.value
    let id = try #require(model.savedID)
    let notices = Notices()
    let host = try await app(model, notices: notices)
    notices.told = []
    #expect(await model.history.delete(id))
    model.letterDeleted(from: .result)
    try await HostedView.wait(for: "the empty list") { has(host, .historyEmpty) }
    try await HostedView.wait(for: "the notice") { !notices.told.isEmpty }
    #expect(notices.told == [.screenChanged])
  }

  // MARK: The privacy cover

  @Test func theCoverHidesTheList() async throws {
    func picture(letters: Int, _ phase: ScenePhase) async throws -> Data {
      let driver = try ModelDriver()
      let settings = AppSettings(defaults: driver.test.defaults)
      settings.language = .so
      settings.promiseSeen = true
      settings.historyEnabled = true
      let model = driver.model()
      let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
      for _ in 0..<letters { _ = await model.history.save(letter, ModelDriver.result) }
      model.open(.history)
      return try await app(model, phase: phase, on: .iPhone17).picture
    }
    #expect(try await picture(letters: 0, .active) != picture(letters: 2, .active))
    #expect(try await picture(letters: 0, .inactive) == picture(letters: 2, .inactive))
    #expect(try await picture(letters: 2, .inactive) != picture(letters: 2, .active))
  }

  // MARK: Every size

  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, [375, 402] as [CGFloat])
  func notSureStandsBesideTheSenderOrUnderIt(size: DynamicTypeSize, screen: CGFloat) throws {
    let row = HistoryRow(
      id: UUID(), sender: "NAV", letterType: nil, letterDate: nil,
      savedAt: Date(timeIntervalSince1970: 1_792_065_600), isNotSure: true)
    let boxes = TextLines(width: screen - 40) {
      HistoryCard(row: row) {}.dynamicTypeSize(size)
        .localized(by: LocalizationController(language: .so))
    }.boxes
    try #require(boxes.count >= 3)
    let (sender, badge) = (boxes[0], boxes[1])
    if size.isAccessibilitySize {
      #expect(badge.minY >= sender.maxY)
    } else {
      #expect(badge.minX > sender.maxX)
      #expect(abs(badge.midY - sender.midY) < 2)
    }
  }

  private static let longRow = HistoryRow(
    id: UUID(), sender: "Arbeids- og velferdsetaten, NAV Familie- og pensjonsytelser Oslo",
    letterType: .innkalling, letterDate: "2026-10-14",
    savedAt: Date(timeIntervalSince1970: 1_792_065_600), isNotSure: true)

  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func everyLineOfARowHasItsPlace(size: DynamicTypeSize, language: AppLanguage) {
    checkEveryLine(size: size, language: language) {
      VStack {
        HistoryCard(row: Self.longRow) {}
        ForEach(Self.combinations, id: \.row.id) { HistoryCard(row: $0.row) {} }
      }
    }
  }

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  /// The whole screen, with letters and without.
  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func nothingIsCut(textSize: DynamicTypeSize, language: AppLanguage) async throws {
    let model = model(language)
    await model.history.retryPending()
    for isEmpty in [true, false] {
      if !isEmpty {
        try await save(RunningExample.with { $0.confidence = .low }, in: model)
        try await save(RunningExample.informationExplanation, in: model)
      }
      for width in [375, 402] as [CGFloat] {
        let shown = ShownLayouts()
        let screen = HostedView.Screen(
          size: CGSize(width: width, height: 4000), top: 20, bottom: 0)
        let view = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          HistoryView(model: model).overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            let _ = shown.store(layouts.map(\.layout))
            Color.clear.allowsHitTesting(false)
          }
        }
        let place: Comment = "\(isEmpty ? "empty" : "list") at \(width)"
        #expect(shown.layouts.count >= (isEmpty ? 2 : 9), place)
        #expect(!shown.layouts.contains { $0.isTruncated }, place)
        #expect(view.elements.count == (isEmpty ? 2 : 4), place)
        #expect(
          view.elements.allSatisfy { $0.frame.minX >= 19.5 && $0.frame.maxX <= width - 19.5 },
          place)
      }
    }
  }

  // MARK: Many letters

  /// Only the rows on the screen are made, so the number of letters does not slow the list down.
  @Test func twoHundredLettersOpenAtOnce() async throws {
    let model = model()
    for _ in 1...200 { try await save(in: model) }
    #expect(model.history.rows.count == 200)
    let host = try await app(model, on: .iPhone17)
    let clock = ContinuousClock()
    let start = clock.now
    var last = start
    var longest = Duration.zero
    model.open(.history)
    try await HostedView.wait(for: "the first row") {
      longest = max(longest, clock.now - last)
      last = clock.now
      return model.path == [.history] && !rows(host).isEmpty
    }
    #expect(longest < .seconds(1), "\(longest)")
    try await settled(host, model)
    #expect(rows(host).count < 40, "\(rows(host).count)")

    // The end of the list can be reached, and the button is there.
    let page = try #require(host.page)
    var end: CGFloat = -1
    while page.contentOffset.y != end {
      end = page.contentOffset.y
      page.contentOffset.y =
        page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height
      try await Task.sleep(for: .milliseconds(100))
    }
    let button = try button(host, .historyDeleteAll)
    #expect(HostedView.Screen.iPhone17.room.contains(button.frame), "\(button.frame)")
    #expect(!rows(host).isEmpty)
  }
}
