import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A letter from the list of saved letters: a tap opens it, sure or not sure, and it can be deleted.
/// In the app and with the real store.
@MainActor @Suite(.serialized, .timeLimit(.minutes(3)))
struct OpenedLetterTests {
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"
  /// High enough for a whole result.
  private static let tall = HostedView.Screen(
    size: CGSize(width: 402, height: 4000), top: 62, bottom: 34)

  enum Answer: CaseIterable {
    case sure, unsure, partial, invalid

    var explanation: LetterExplanation? {
      switch self {
      case .sure: RunningExample.explanation
      case .unsure: RunningExample.with { $0.confidence = .low }
      case .partial: RunningExample.with { $0.deadline = nil }
      case .invalid: nil
      }
    }

    /// What VoiceOver reads after the disclosure and the line about saving.
    var third: String {
      switch self {
      case .sure: "original.pill"
      case .unsure, .invalid: "low.heading.a"
      case .partial: "low.heading.b"
      }
    }
  }

  private let driver: ModelDriver
  private var test: TestDependencies { driver.test }
  private var file: SavedFiles { SavedFiles(folder: test.history) }

  init() throws { driver = try ModelDriver() }

  // MARK: The app with saved letters

  @MainActor private final class Notices {
    var told: [VoiceOverNotice] = []
    var moves = 0
  }
  private let notices = Notices()

  /// With history on, on a phone where the AI sheet has been closed once.
  private func model() -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .en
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

  /// What SwiftUI tells the app about its scene.
  @Observable final class Phase { var value = ScenePhase.active }
  private let phase = Phase()

  private struct Root: View {
    let model: AppModel
    let phase: Phase
    var body: some View { RootView(model: model).environment(\.scenePhase, phase.value) }
  }

  private func app(
    _ model: AppModel, phase: ScenePhase = .active, on screen: HostedView.Screen = Self.tall
  ) async throws -> HostedView {
    self.phase.value = phase
    let host = try await HostedView(language: model.l10n.language, on: screen) {
      Root(model: model, phase: self.phase)
        .environment(\.tellVoiceOver) { [notices] in notices.told.append($0) }
        .environment(\.moveVoiceOver) { [notices] _ in notices.moves += 1 }
    }
    try await settled(host, model)
    return host
  }

  /// With the list on the screen, read as after a launch.
  private func list(_ model: AppModel) async throws -> HostedView {
    await model.history.retryPending()
    model.open(.history)
    return try await app(model)
  }

  /// With one saved letter, opened by a tap on its row.
  private func opened(
    _ answer: Answer = .sure, letter: String = ModelDriver.letter, in model: AppModel
  ) async throws -> (HostedView, UUID) {
    let id = try await save(answer.explanation, letter: letter, in: model)
    let host = try await list(model)
    try await open(0, in: host, model)
    return (host, id)
  }

  /// Taps on a row and waits until its letter can be read.
  private func open(
    _ row: Int, in host: HostedView, _ model: AppModel,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    let rows = rows(host)
    try #require(rows.count > row, sourceLocation: sourceLocation)
    rows[row].activate()
    try await HostedView.wait(for: "the letter", sourceLocation: sourceLocation) {
      model.path.count == 2 && has(host, .resultDone)
    }
    try await settled(host, model, sourceLocation: sourceLocation)
  }

  private func settled(
    _ host: HostedView, _ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: "\(model.path.count) screens", sourceLocation: sourceLocation) {
      host.navigation?.viewControllers.count == model.path.count + 1
        && host.navigation?.transitionCoordinator == nil
    }
  }

  /// Returns when all that was asked of the store is done, and the app has had time to answer.
  private func rest(_ model: AppModel) async throws {
    _ = await model.history.load(UUID())
    try await Task.sleep(for: .milliseconds(700))
  }

  // MARK: What is on the screen

  private func rows(_ host: HostedView) -> [HostedView.Element] {
    host.elements.filter { $0.identifier == L10nKey.historyRowSaved.rawValue }
  }

  private func has(_ host: HostedView, _ key: L10nKey) -> Bool {
    host.elements.contains { $0.identifier == key.rawValue }
  }

  private func reads(_ host: HostedView, _ words: String) -> Bool {
    host.elements.contains { $0.label.contains(words) }
  }

  private func element(
    _ host: HostedView, _ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    try #require(
      host.elements.first { $0.identifier == key.rawValue }, "\(key)",
      sourceLocation: sourceLocation)
  }

  private func names(_ host: HostedView) -> [String] {
    host.elements.filter { $0.label != "Back" }.map { element in
      // Its words count: they tell the day.
      if element.identifier == L10nKey.resultSavedOn.rawValue { return element.label }
      return element.identifier.flatMap { $0.isEmpty ? nil : $0 } ?? element.label
    }
  }

  /// Until "Delete this letter?" stands on the screen, another one than `old`.
  @discardableResult
  private func alert(
    _ host: HostedView, after old: UIViewController? = nil,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> UIAlertController {
    try await HostedView.wait(for: "the alert", sourceLocation: sourceLocation) {
      guard let alert = host.sheet as? UIAlertController else { return false }
      return alert !== old && !alert.isBeingPresented && !alert.isBeingDismissed
        && alert.view.window != nil
    }
    let alert = try #require(host.sheet as? UIAlertController)
    #expect(alert.title == "Delete this letter?", sourceLocation: sourceLocation)
    #expect((alert.message ?? "") == "", sourceLocation: sourceLocation)
    #expect(
      Set(alert.actions.map(\.title)) == ["Delete", "Cancel"], sourceLocation: sourceLocation)
    return alert
  }

  private func press(
    _ host: HostedView, _ word: String, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    let button = try #require(
      host.elements.last { $0.label == word }, "\(word)", sourceLocation: sourceLocation)
    #expect(button.activate(), sourceLocation: sourceLocation)
  }

  private func isGone(_ host: HostedView) async throws {
    try await HostedView.wait(for: "the end of the alert") { host.sheet == nil }
  }

  /// All that is counted and all settings.
  private func stored() -> NSDictionary { NSDictionary(dictionary: test.stored) }

  // MARK: A tap on a row

  @Test(arguments: Answer.allCases)
  func aTapOpensTheLetter(answer: Answer) async throws {
    let model = model()
    let (host, id) = try await opened(answer, in: model)
    #expect(model.path == [.history, .saved(id)])
    let read = names(host)
    #expect(
      Array(read.prefix(3)) == ["result.disclosure", "Saved on 20 December 2026", answer.third])
    // An answer that could not be used names no sender, so Done is the filled button. All of the
    // letter ends the page (guardrail 4, P206).
    let heading = try #require(read.firstIndex(of: L10nKey.originalHeading.rawValue))
    #expect(Array(read[..<heading].suffix(2)) == ["result.done", "result.delete"])
    #expect(read[(heading + 1)...].joined(separator: "\n") == ModelDriver.letter)
    #expect(!has(host, .resultKeep))
    // It would throw the old letter away for a new one.
    #expect(!has(host, .lowScanAgain))
    #expect(!has(host, .feedbackQuestion))
    #expect(!has(host, .settingsHistoryOffLine))
    #expect(reads(host, "Vi har behandlet"))
    #expect(host.elements.contains { $0.label == "Back" })
    #expect(host.sheet == nil)
  }

  @Test func twoQuickTapsOpenOneLetter() async throws {
    let model = model()
    try await save(on: "2026-11-06", in: model)
    let newest = try await save(on: "2026-12-20", in: model)
    let host = try await list(model)
    let rows = rows(host)
    try #require(rows.count == 2)
    rows[0].activate()
    rows[0].activate()
    rows[1].activate()
    try await HostedView.wait(for: "the letter") { has(host, .resultDone) }
    try await rest(model)
    #expect(model.path == [.history, .saved(newest)])
    #expect(host.navigation?.viewControllers.count == 3)
    #expect(reads(host, "Saved on 20 December 2026"))
  }

  // MARK: What cannot be opened

  /// All the user can do with it is delete it. The question stands on the list.
  @Test func anUnreadableLetterCanBeDeleted() async throws {
    let model = model()
    let damaged = try await save(on: "2026-11-06", in: model)
    let whole = try await save(on: "2026-12-20", in: model)
    try Data("x".utf8).write(to: file.record(damaged))
    let host = try await list(model)
    notices.told = []
    rows(host)[1].activate()
    let first = try await alert(host)
    #expect(model.path == [.history])
    try press(host, "Cancel")
    try await isGone(host)
    #expect(try file.records() == [damaged, whole])
    #expect(rows(host).count == 2)

    rows(host)[1].activate()
    try await alert(host, after: first)
    try await host.agree("Delete")
    try await HostedView.wait(for: "the row to go") { rows(host).count == 1 }
    #expect(try file.records() == [whole])
    #expect(model.counters.total(.deletedOne) == 1)
    #expect(model.path == [.history])
    // The row that VoiceOver was on is gone, and nothing slides.
    try await HostedView.wait(for: "VoiceOver") { !notices.told.isEmpty }
    #expect(notices.told == [.screenChanged])
    try await open(0, in: host, model)
  }

  /// P186: the saved letter says it as the live one does, sure and not sure.
  @Test(arguments: [Answer.sure, .unsure])
  func aSavedLetterWithoutAProvenSenderSaysNotFound(answer: Answer) async throws {
    let model = model()
    var draft = RunningExample.Draft(try #require(answer.explanation))
    draft.sender = Self.canary
    draft.senderSourceQuote = nil
    try await save(draft.explanation, in: model)
    let host = try await list(model)
    try await open(0, in: host, model)
    #expect(host.elements.map(\.label).contains("From: Not found"))
    #expect(!reads(host, Self.canary))
    #expect(!reads(host, "Contact Not found"))
    #expect(!reads(host, "From Not found"))
  }

  /// "Delete" can come right under the finger that tapped on the row. So the question waits until
  /// the taps of a quick finger are over, and they do nothing, on this row or another.
  @Test func theQuestionWaitsUntilTheFingerIsAtRest() async throws {
    let model = model()
    let damaged = try await save(on: "2026-11-06", in: model)
    let whole = try await save(on: "2026-12-20", in: model)
    try Data("x".utf8).write(to: file.record(damaged))
    let host = try await list(model)
    let rows = rows(host)
    try #require(rows.count == 2)
    let start = ContinuousClock.now
    rows[1].activate()
    var others = [(150, rows[1]), (300, rows[0])]
    var asked: Duration?
    while asked == nil, start.duration(to: .now) < .seconds(5) {
      if host.sheet != nil { asked = start.duration(to: .now) }
      if let (time, row) = others.first, start.duration(to: .now) > .milliseconds(time) {
        row.activate()
        others.removeFirst()
      }
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(try #require(asked) >= .milliseconds(480))
    #expect(others.isEmpty)
    let shown = try await alert(host)
    #expect(model.path == [.history])
    #expect(try file.records() == [damaged, whole])
    try press(host, "Cancel")
    try await isGone(host)
    // None of the other taps comes back later.
    try await Task.sleep(for: .milliseconds(1200))
    #expect(host.sheet == nil)
    #expect(model.path == [.history])
    // And the next tap counts.
    rows[1].activate()
    try await alert(host, after: shown)
    try press(host, "Cancel")
    try await isGone(host)
  }

  enum Away: CaseIterable { case list, app }

  @Test(arguments: Away.allCases)
  func nothingIsAskedWhenTheUserHasGoneAway(away: Away) async throws {
    let model = model()
    let id = try await save(in: model)
    try Data("x".utf8).write(to: file.record(id))
    let host = try await list(model)
    try #require(rows(host).first).activate()
    try await Task.sleep(for: .milliseconds(100))
    #expect(host.sheet == nil)
    switch away {
    case .list: try host.element("Back").activate()
    case .app:
      phase.value = .inactive
      try await Task.sleep(for: .milliseconds(100))
      phase.value = .active
    }
    try await Task.sleep(for: .milliseconds(1200))
    #expect(host.sheet == nil)
    #expect(model.path == (away == .list ? [] : [.history]))
    #expect(try file.records() == [id])
    guard away == .app else { return }
    try #require(rows(host).first).activate()
    try await alert(host)
    try press(host, "Cancel")
    try await isGone(host)
  }

  /// Its question stands on the screen when the letter has been read: nothing slides in under it.
  @Test(arguments: [true, false])
  func noLetterOpensUnderDeleteAll(isReadable: Bool) async throws {
    let model = model()
    let id = try await save(in: model)
    if !isReadable { try Data("x".utf8).write(to: file.record(id)) }
    let host = try await list(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    try #require(rows(host).first).activate()
    await disk.settle()
    try element(host, .historyDeleteAll).activate()
    try await HostedView.wait(for: "the question") { host.sheet is UIAlertController }
    disk.release()
    try await rest(model)
    #expect((host.sheet as? UIAlertController)?.title == "Delete all saved letters?")
    #expect(model.path == [.history])
    try press(host, "Cancel")
    try await isGone(host)
    try await rest(model)
    #expect(host.sheet == nil)
    #expect(model.path == [.history])
  }

  @Test func anUnreadableLetterThatCannotBeDeletedStays() async throws {
    let model = model()
    let id = try await save(in: model)
    try Data("x".utf8).write(to: file.record(id))
    let host = try await list(model)
    notices.told = []
    let before = host.elements.map(\.label)
    try file.lock()
    defer { try? file.unlock() }
    rows(host)[0].activate()
    try await alert(host)
    try await host.agree("Delete")
    try await isGone(host)
    try await rest(model)
    #expect(host.elements.map(\.label) == before)
    #expect(notices.told.isEmpty)
    #expect(model.counters.total(.deletedOne) == 0)
  }

  /// The letter is whole, as far as anybody knows.
  @Test func aLockedLetterStaysInTheListWithoutAQuestion() async throws {
    let model = model()
    let id = try await save(in: model)
    let host = try await list(model)
    let before = host.elements.map(\.label)
    try file.lock(file.record(id))
    defer { try? file.unlock(file.record(id)) }
    for _ in 1...2 {
      try #require(rows(host).first).activate()
      try await rest(model)
      #expect(host.sheet == nil)
      #expect(model.path == [.history])
      #expect(host.elements.map(\.label) == before)
    }
    try file.unlock(file.record(id))
    try await open(0, in: host, model)
  }

  @Test func aLetterThatIsGoneLeavesTheList() async throws {
    let model = model()
    let gone = try await save(on: "2026-11-06", in: model)
    let there = try await save(on: "2026-12-20", in: model)
    let host = try await list(model)
    try FileManager.default.removeItem(at: file.record(gone))
    rows(host)[1].activate()
    try await HostedView.wait(for: "the row to go") { rows(host).count == 1 }
    try await rest(model)
    #expect(host.sheet == nil)
    #expect(model.path == [.history])
    #expect(model.history.rows.map(\.id) == [there])
  }

  /// History ends with its last letter also when only the file had gone. `isLost`: the setting is
  /// not there at all.
  @Test(arguments: [true, false])
  func theListIsLeftWhenItsLastFileHasGone(isLost: Bool) async throws {
    let model = model()
    let id = try await save(in: model)
    let host = try await list(model)
    model.settings.historyEnabled = false
    if isLost { test.defaults.removeObject(forKey: "historyEnabled") }
    try FileManager.default.removeItem(at: file.record(id))
    try #require(rows(host).first).activate()
    var saidEmpty = false
    try await HostedView.wait(for: "the start") {
      if has(host, .historyEmpty) { saidEmpty = true }
      return model.path == [] && host.navigation?.viewControllers.count == 1
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!saidEmpty)
    #expect(host.sheet == nil)
    #expect(!model.history.isOn)
    #expect(!file.folderExists)
    #expect(model.counters.total(.deletedAll) == 0)
  }

  enum Change: CaseIterable { case damaged, locked, gone }

  /// The letter changes between the tap and its screen: back to the list, with no question.
  @Test(arguments: Change.allCases)
  func theScreenWithoutALetterGoesBack(change: Change) async throws {
    let model = model()
    let id = try await save(in: model)
    let host = try await list(model)
    let record = file.record(id)
    switch change {
    case .damaged: try Data("x".utf8).write(to: record)
    case .locked: try file.lock(record)
    case .gone: try FileManager.default.removeItem(at: record)
    }
    defer { if change == .locked { try? file.unlock(record) } }
    model.open(.saved(id))
    #expect(model.path == [.history, .saved(id)])
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    try await settled(host, model)
    try await rest(model)
    #expect(host.sheet == nil)
    #expect(rows(host).count == (change == .gone ? 0 : 1))
    #expect(host.navigation?.viewControllers.count == 2)
  }

  // MARK: Ways out

  enum WayOut: CaseIterable { case done, back, scrub }

  @Test(arguments: WayOut.allCases, [Answer.sure, .unsure, .partial])
  func everyWayOutLeadsToTheList(way: WayOut, answer: Answer) async throws {
    let model = model()
    let (host, _) = try await opened(answer, in: model)
    let swipe = try #require(host.navigation?.interactivePopGestureRecognizer)
    #expect(swipe.delegate?.gestureRecognizerShouldBegin?(swipe) == true)
    notices.told = []
    switch way {
    case .done: try element(host, .resultDone).activate()
    case .back: try host.element("Back").activate()
    case .scrub: #expect(try element(host, .resultDone).escape())
    }
    #expect(model.path == [.history])
    try await settled(host, model)
    #expect(rows(host).count == 1)
    #expect(!has(host, .resultDone))
    // The letter is still there, so VoiceOver keeps its place.
    #expect(notices.told.isEmpty)
    #expect(try file.records().count == 1)
  }

  // MARK: The letter's text

  @Test(arguments: [Answer.sure, .unsure])
  func savedCopyShowsNoPhoto(answer: Answer) async throws {
    let model = model()
    let (host, _) = try await opened(answer, in: model)
    try element(host, .originalPill).activate()
    try await HostedView.wait(for: "the text") {
      host.sheet?.isBeingPresented == false && has(host, .fulltextClose)
    }
    let sheet = try #require(host.elements.firstIndex { $0.identifier == "fulltext.heading" })
    let shown = host.elements[sheet...].filter { $0.label != "Sheet Grabber" }
    #expect(shown.contains { $0.label.contains("Klagefristen er 6 uker") })
    #expect(!shown.contains { $0.traits.contains(.image) })
    let photo = model.l10n.text(.fulltextPhotoA11y, "1")
    #expect(!host.elements.contains { $0.label.contains(photo) })
    try element(host, .fulltextClose).activate()
    try await HostedView.wait(for: "its end") { host.sheet == nil }
    #expect(model.path.count == 2)
  }

  /// Neither the page nor the sheet with the text shows an ID number, only that it was removed. The
  /// number is made here and never told: a failure says no more than where it was.
  @Test(arguments: [Answer.sure, .unsure])
  func noNumberIsShown(answer: Answer) async throws {
    var random = SystemRandomNumberGenerator()
    let number = GeneratedIDNumbers.fodselsnummer(using: &random)
    let model = model()
    let (host, _) = try await opened(
      answer, letter: ModelDriver.letter + "\nFødselsnummer: " + number, in: model)
    func check(_ place: Comment, _ elements: [HostedView.Element]) {
      let words = elements.flatMap { [$0.label, $0.value, $0.hint, $0.identifier ?? ""] }
      let isShown = words.contains { $0.filter(\.isNumber).contains(number) }
      let looksLikeOne = words.contains { $0.contains(/\d{6} ?\d{5}/) }
      let isMarked = words.contains { $0.contains("ID number removed") }
      #expect(!isShown, place)
      #expect(!looksLikeOne, place)
      #expect(isMarked, place)
    }
    check("the page", host.elements)
    try element(host, .originalPill).activate()
    try await HostedView.wait(for: "the text") {
      host.sheet?.isBeingPresented == false && has(host, .fulltextClose)
    }
    // Only what is in the sheet: the page may still be listed behind it.
    let sheet = try #require(host.elements.firstIndex { $0.identifier == "fulltext.heading" })
    check("the sheet", Array(host.elements[sheet...]))
  }

  // MARK: The language

  /// The words of the AI change, for as long as the letter is open. Nothing is stored, and nothing
  /// that is done here is counted.
  @Test(arguments: [Answer.sure, .partial])
  func nothingIsStoredOrCounted(answer: Answer) async throws {
    let model = model()
    try await save(answer.explanation, in: model)
    let host = try await list(model)
    let before = stored()
    let explanation = try #require(answer.explanation)
    let english = try #require(explanation.summaryEn.components(separatedBy: "\n\n").first)
    let norwegian = try #require(explanation.summaryNbEasy.components(separatedBy: "\n\n").first)
    for _ in 1...2 {
      try await open(0, in: host, model)
      #expect(reads(host, english))
      try host.element("Norsk").activate()
      try await HostedView.wait(for: "the Norwegian words") { reads(host, norwegian) }
      #expect(!reads(host, english))
      #expect(reads(host, "Saved on 20 December 2026"))
      try element(host, .originalPill).activate()
      try await HostedView.wait(for: "the text") {
        host.sheet?.isBeingPresented == false && has(host, .fulltextClose)
      }
      try element(host, .fulltextClose).activate()
      try await HostedView.wait(for: "its end") { host.sheet == nil }
      try element(host, .resultDone).activate()
      try await settled(host, model)
    }
    #expect(stored() == before)
    #expect(model.l10n.language == .en)
  }

  // MARK: "Delete this"

  @Test(arguments: [Answer.sure, .unsure, .partial])
  func oneOfTwoIsDeleted(answer: Answer) async throws {
    let model = model()
    let old = try await save(answer.explanation, on: "2026-11-06", in: model)
    let new = try await save(answer.explanation, on: "2026-12-20", in: model)
    let host = try await list(model)
    try await open(1, in: host, model)
    #expect(model.path == [.history, .saved(old)])
    notices.told = []
    try element(host, .resultDelete).activate()
    let first = try await alert(host)
    try press(host, "Cancel")
    try await isGone(host)
    #expect(try file.records() == [old, new])
    #expect(model.path == [.history, .saved(old)])
    // A tap in the half second after an alert came is the second half of a double tap.
    try await Task.sleep(for: .milliseconds(600))
    try element(host, .resultDelete).activate()
    try await alert(host, after: first)
    try await host.agree("Delete")
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    try await settled(host, model)
    #expect(try file.records() == [new])
    #expect(rows(host).count == 1)
    #expect(rows(host).first?.label.contains("Saved 20 December 2026") == true)
    #expect(model.counters.total(.deletedOne) == 1)
    #expect(host.sheet == nil)
    // VoiceOver begins the list anew.
    try await HostedView.wait(for: "VoiceOver") { !notices.told.isEmpty }
    #expect(notices.told == [.screenChanged])
  }

  @Test(arguments: [Answer.sure, .unsure])
  func aFailedDeletionChangesNothing(answer: Answer) async throws {
    let model = model()
    let (host, id) = try await opened(answer, in: model)
    let before = host.elements.map(\.label)
    notices.told = []
    try file.lock()
    defer { try? file.unlock() }
    try element(host, .resultDelete).activate()
    let first = try await alert(host)
    try await host.agree("Delete")
    try await isGone(host)
    try await rest(model)
    #expect(model.path == [.history, .saved(id)])
    #expect(host.elements.map(\.label) == before)
    #expect(try file.records() == [id])
    #expect(notices.told.isEmpty)

    try file.unlock()
    try element(host, .resultDelete).activate()
    try await alert(host, after: first)
    try await host.agree("Delete")
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    #expect(try file.records().isEmpty)
  }

  /// With history on the list is empty. With its setting lost the last letter takes history with
  /// it: back to the start, and "No saved letters yet" is not said on the way.
  @Test(arguments: [true, false], [true, false])
  func theLastLetterIsDeleted(isHistoryOn: Bool, isReadable: Bool) async throws {
    let model = model()
    let id = try await save(in: model)
    if !isReadable { try Data("x".utf8).write(to: file.record(id)) }
    let host = try await list(model)
    if isReadable {
      try await open(0, in: host, model)
      if !isHistoryOn { model.settings.historyEnabled = false }
      try element(host, .resultDelete).activate()
    } else {
      if !isHistoryOn { model.settings.historyEnabled = false }
      rows(host)[0].activate()
    }
    try await alert(host)
    try await host.agree("Delete")
    var saidEmpty = false
    try await HostedView.wait(for: "the end") {
      if has(host, .historyEmpty) { saidEmpty = true }
      return isHistoryOn
        ? saidEmpty && model.path == [.history]
        : model.path == [] && host.navigation?.viewControllers.count == 1
          && host.navigation?.transitionCoordinator == nil
    }
    #expect(saidEmpty == isHistoryOn)
    #expect(try file.records().isEmpty)
    try await rest(model)
    #expect(model.path == (isHistoryOn ? [.history] : []))
    #expect(host.sheet == nil)
    if isHistoryOn && !isReadable { #expect(notices.moves == 1) }
  }

  /// The moment between the last row and the end of history, made as long as the test wants.
  @Test func theEmptySentenceIsNotSaidWhileHistoryEnds() async throws {
    let model = model()
    let id = try await save(in: model)
    let host = try await list(model)
    model.settings.historyEnabled = false
    let first = await HeldDisk(model.history)
    let deletion = Task { await model.history.delete(id) }
    await first.settle()
    // Sits behind the record's deletion, and before the folder's.
    let second = Task { await HeldDisk(model.history) }
    await first.settle()
    first.release()
    let disk = await second.value
    try await HostedView.wait(for: "the row to go") { rows(host).isEmpty }
    let isInBetween = model.history.isOn && model.history.isLoaded
    #expect(isInBetween, "the disk was not held in between, so nothing is proven")
    #expect(!has(host, .historyEmpty))
    disk.release()
    #expect(await deletion.value)
    try await HostedView.wait(for: "the start") { model.path == [] }
  }

  // MARK: Deleted meanwhile

  /// The deletion is asked for while the letter is being read.
  @Test func aLetterThatIsDeletedWhileItIsReadIsNotShown() async throws {
    let model = model()
    let id = try await save(letter: ModelDriver.letter + "\n" + Self.canary, in: model)
    let host = try await list(model)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    model.open(.saved(id))
    try await settled(host, model)
    // The plain background until it is read.
    #expect(!has(host, .resultDone))
    #expect(!reads(host, Self.canary))
    let deletion = Task { await model.history.delete(id) }
    await disk.settle()
    disk.release()
    #expect(await deletion.value)
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    try await settled(host, model)
    try await rest(model)
    #expect(!reads(host, Self.canary))
    #expect(rows(host).isEmpty)
    #expect(host.sheet == nil)
  }

  /// The app comes to the front and ends a deletion that had failed, while the letter's text is
  /// open. The words go at once, not when the sheet has slid away.
  @Test func aLetterThatGoesWhileItIsOpenLeavesNothing() async throws {
    let model = model()
    let (host, _) = try await opened(
      letter: ModelDriver.letter + "\n" + Self.canary, in: model)
    #expect(reads(host, Self.canary))
    try element(host, .originalPill).activate()
    try await HostedView.wait(for: "the text") {
      host.sheet?.isBeingPresented == false && has(host, .fulltextClose)
    }
    #expect(await model.history.turnOffAndDelete())
    // As in `nothingOfTheLetterStays`: one turn for the app to hear of it.
    try await Task.sleep(for: .milliseconds(1))
    var read: [Bool] = []
    try await HostedView.wait(for: "the start") {
      read.append(reads(host, Self.canary))
      return model.path == [] && host.sheet == nil && host.navigation?.viewControllers.count == 1
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!read.contains(true), "\(read.count { $0 }) of \(read.count)")
    #expect(read.count > 5, "too few looks to say anything")
    #expect(!reads(host, Self.canary))
  }

  // MARK: Memory

  /// The words go at once, not when the screen has slid out, and nothing holds the screen after.
  @Test(arguments: [Answer.sure, .unsure])
  func nothingOfTheLetterStays(answer: Answer) async throws {
    let model = model()
    let (host, _) = try await opened(
      answer, letter: ModelDriver.letter + "\n" + Self.canary, in: model)
    #expect(reads(host, Self.canary))
    weak let screen = host.navigation?.topViewController
    #expect(screen != nil)
    try element(host, .resultDone).activate()
    try await Task.sleep(for: .milliseconds(1))
    var read: [Bool] = []
    try await HostedView.wait(for: "the list") {
      read.append(reads(host, Self.canary))
      return host.navigation?.viewControllers.count == 2
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!read.contains(true), "\(read.count { $0 }) of \(read.count)")
    try await HostedView.wait(for: "the end of the screen") { screen == nil }
  }

  // MARK: The privacy cover

  @Test func theCoverHidesTheLetter() async throws {
    func picture(_ answer: Answer, _ phase: ScenePhase) async throws -> Data {
      let driver = try ModelDriver()
      let settings = AppSettings(defaults: driver.test.defaults)
      settings.language = .en
      settings.promiseSeen = true
      settings.historyEnabled = true
      settings.aiSheetSeen = true
      let model = driver.model()
      let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
      let id = try #require(
        await model.history.save(letter, LetterResult(alreadyGuarded: answer.explanation)))
      model.open(.history)
      model.open(.saved(id))
      let host = try await app(model, phase: phase, on: .iPhone17)
      if phase == .active {
        try await HostedView.wait(for: "the letter") { has(host, .resultDone) }
      } else {
        try await rest(model)
      }
      return host.picture
    }
    #expect(try await picture(.sure, .active) != picture(.unsure, .active))
    #expect(try await picture(.sure, .inactive) == picture(.unsure, .inactive))
    #expect(try await picture(.sure, .inactive) != picture(.sure, .active))
  }

  // MARK: Every size

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  @available(iOS 18, *)
  @Test(arguments: [375, 402] as [CGFloat], DynamicTypeSize.allCases)
  func nothingIsCut(width: CGFloat, textSize: DynamicTypeSize) async throws {
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
    let screen = HostedView.Screen(size: CGSize(width: width, height: 2000), top: 62, bottom: 34)
    for language in AppLanguage.allCases {
      for answer in Answer.allCases {
        let record = HistoryRecord(
          id: UUID(), savedAt: Date(timeIntervalSince1970: 1_797_163_200), letter: letter,
          result: LetterResult(alreadyGuarded: answer.explanation))
        let shown = ShownLayouts()
        let view = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          NavigationStack {
            SavedLetterPage(
              record: record, onAISheetClosed: {}, onLetterText: {}, onLeave: {}, onDelete: {})
          }
          .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            let _ = shown.store(layouts.map(\.layout))
            Color.clear.allowsHitTesting(false)
          }
        }
        let place: Comment = "\(answer), \(language)"
        #expect(shown.layouts.count > 5, place)
        #expect(!shown.layouts.contains { $0.isTruncated }, place)
        #expect(has(view, .resultDelete), place)
        #expect(
          view.elements.allSatisfy { $0.frame.minX >= 0 && $0.frame.maxX <= width }, place)
      }
    }
  }
}
