import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

extension HostedView {
  /// Presses the red button of the question before a deletion, when the question has stood there so
  /// long that the press counts. The same words can stand under the alert.
  func agree(_ word: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    try await Task.sleep(for: DeletionQuestion.readingTime)
    let button = try #require(
      elements.last { $0.label == word }, "\(word)", sourceLocation: sourceLocation)
    #expect(button.activate(), sourceLocation: sourceLocation)
  }
}

/// The question before anything is deleted: when it comes, when it does not, and that it deletes
/// once and the right thing. First by itself, then in every place of the app that asks it.
@MainActor @Suite(.serialized, .timeLimit(.minutes(3)))
struct DeletionQuestionTests {
  // MARK: The question by itself

  /// What a finger touches between the buttons.
  private final class Paper: UIView {}

  private struct PaperView: UIViewRepresentable {
    func makeUIView(context: Context) -> Paper { Paper() }
    func updateUIView(_ view: Paper, context: Context) {}
  }

  /// Two letters and everything, on one screen.
  @MainActor @Observable final class Desk {
    let question = DeletionQuestion()
    var place = 0
    var phase = ScenePhase.active
    var deleted: [String] = []
    /// While true the work does not end.
    var isBusy = false
    var isSheetOpen = false

    func delete(_ name: String) async {
      while isBusy { try? await Task.sleep(for: .milliseconds(10)) }
      deleted.append(name)
    }
  }

  private struct DeskView: View {
    @Bindable var desk: Desk

    var body: some View {
      VStack(spacing: 20) {
        ForEach(["First", "Second"], id: \.self) { name in
          Button {
            desk.question.ask(.letter { await desk.delete(name) })
          } label: {
            Text(verbatim: name)
          }
        }
        Button {
          desk.question.ask(
            Deletion(
              title: .confirmDeleteEverythingTitle, note: .confirmDeleteEverythingNote,
              action: .confirmDelete
            ) { await desk.delete("Everything") })
        } label: {
          Text(verbatim: "Everything")
        }
        PaperView().frame(width: 100, height: 100)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .sheet(isPresented: $desk.isSheetOpen) { Text(verbatim: "Sheet") }
      .asksBeforeDeleting(desk.question, endsWith: desk.place)
      .environment(\.scenePhase, desk.phase)
    }
  }

  private let desk = Desk()

  private func deskHost() async throws -> HostedView {
    try await HostedView(language: .en) { DeskView(desk: desk) }
  }

  /// Whether a finger gets through to what is on the screen.
  private func reachesPaper(_ host: HostedView) throws -> Bool {
    let above = try host.element("Everything").frame
    return host.touched(x: above.midX, y: above.maxY + 70) is Paper
  }

  // MARK: Helpers

  private func isAtRest(_ host: HostedView) -> Bool {
    host.sheet is UIAlertController && host.sheet?.isBeingPresented == false
      && host.sheet?.isBeingDismissed == false && host.sheet?.view.window != nil
  }

  /// Until an alert stands on the screen, another one than `old`.
  @discardableResult
  private func alert(
    _ host: HostedView, after old: UIViewController? = nil,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> UIAlertController {
    try await HostedView.wait(for: "the alert", sourceLocation: sourceLocation) {
      host.sheet !== old && isAtRest(host)
    }
    return try #require(host.sheet as? UIAlertController)
  }

  private func press(
    _ word: String, in host: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    let button = try #require(
      host.elements.last { $0.label == word }, "\(word)", sourceLocation: sourceLocation)
    button.activate()
  }

  /// Presses a button of the alert, by default the red one, so long after the alert came, or as soon
  /// as it is there. The alert may still be coming in then.
  @discardableResult
  private func press(
    _ style: UIAlertAction.Style = .destructive, at milliseconds: Int, in host: HostedView,
    after old: UIViewController? = nil
  ) async throws -> UIAlertController {
    try await HostedView.wait(for: "the alert") {
      host.sheet is UIAlertController && host.sheet !== old
        && host.elements.contains { $0.label == "Cancel" }
    }
    let came = ContinuousClock.now
    let alert = try #require(host.sheet as? UIAlertController)
    let word = try #require(alert.actions.first { $0.style == style }?.title)
    try await Task.sleep(until: came + .milliseconds(milliseconds), clock: .continuous)
    try press(word, in: host)
    return alert
  }

  private func isGone(_ host: HostedView) async throws {
    try await HostedView.wait(for: "the end of the alert") { host.sheet == nil }
  }

  /// Longer than any alert needs to come.
  private func nothingComes(
    _ host: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    let end = ContinuousClock.now + .milliseconds(1200)
    while ContinuousClock.now < end {
      try #require(host.sheet == nil, sourceLocation: sourceLocation)
      try await Task.sleep(for: .milliseconds(20))
    }
  }

  /// A finger comes down there while a question waits.
  private func touch(
    _ place: CGPoint, in host: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) {
    let layer = host.touched(x: place.x, y: place.y) as? TouchLayerView
    #expect(layer != nil, sourceLocation: sourceLocation)
    layer?.touchesBegan([], with: nil)
  }

  /// Presses `opener`, makes the other taps at their milliseconds after that, and returns when an
  /// alert other than `old` came, counted from the last tap. `look` is asked all the time until
  /// then, and gets the time since the first.
  private func press(
    _ opener: HostedView.Element, then others: [(Int, () -> Void)] = [], in host: HostedView,
    after old: UIViewController? = nil, look: (Duration) throws -> Void = { _ in }
  ) async throws -> Duration {
    let start = ContinuousClock.now
    var last = start
    var left = others
    opener.activate()
    while host.sheet == nil || host.sheet === old {
      let time = start.duration(to: .now)
      try #require(time < .seconds(10), "no alert")
      if let (due, tap) = left.first, time >= .milliseconds(due) {
        last = .now
        tap()
        left.removeFirst()
      }
      try look(time)
      try await Task.sleep(for: .milliseconds(4))
    }
    let came = last.duration(to: .now)
    #expect(left.isEmpty, "the alert came before all taps were made")
    return came
  }

  // MARK: The wait

  /// Taps in between press nothing, whatever they are on, and no finger reaches the screen.
  @Test func itComesHalfASecondAfterTheLastTap() async throws {
    let host = try await deskHost()
    let (first, second) = try (host.element("First"), host.element("Second"))
    let everything = try host.element("Everything")
    #expect(try reachesPaper(host))
    var reached: [Bool] = []
    let came = try await press(
      first,
      then: [
        (150, { second.activate() }), (300, { second.activate() }),
        (400, { everything.activate() }),
      ], in: host
    ) {
      // The first moments go to the update itself.
      if $0 > .milliseconds(100) && $0 < .milliseconds(480) {
        reached.append(try reachesPaper(host))
      }
    }
    #expect(came >= .milliseconds(480), "\(came)")
    #expect(reached.count > 3 && !reached.contains(true), "\(reached)")
    #expect(try await alert(host).title == "Delete this letter?")
    #expect(desk.deleted.isEmpty)
    try await host.agree("Delete")
    try await isGone(host)
    try await nothingComes(host)
    #expect(desk.deleted == ["First"])
    #expect(try reachesPaper(host))
  }

  /// The third tap of a quick finger would meet the red button if the time counted from the first
  /// (P182).
  @Test func everyTouchBeginsTheWaitAgain() async throws {
    let host = try await deskHost()
    let first = try host.element("First")
    let place = CGPoint(x: first.frame.midX, y: first.frame.midY)
    let elements = host.elements.map(\.label)
    let came = try await press(
      first,
      then: [
        (280, { touch(place, in: host) }),
        (
          560,
          {
            touch(place, in: host)
            // The layer reaches to the edges, and VoiceOver does not meet it.
            for edge in [CGPoint(x: 2, y: 2), CGPoint(x: 400, y: 872)] {
              #expect(host.touched(x: edge.x, y: edge.y) is TouchLayerView, "\(edge)")
            }
            #expect(host.elements.map(\.label) == elements)
          }
        ),
      ], in: host)
    #expect(came >= .milliseconds(480), "\(came)")
    try await alert(host)
    #expect(desk.deleted.isEmpty)
    try press("Cancel", in: host)
    try await isGone(host)
    #expect(try reachesPaper(host))
  }

  @Test func eachLetterIsAskedAboutByItself() async throws {
    let host = try await deskHost()
    var old: UIViewController?
    for name in ["Second", "First"] {
      try host.element(name).activate()
      old = try await alert(host, after: old)
      try press("Cancel", in: host)
      try await isGone(host)
    }
    for name in ["First", "Second"] {
      try host.element(name).activate()
      old = try await alert(host, after: old)
      try await host.agree("Delete")
      try await HostedView.wait(for: name) { desk.deleted.last == name }
      try await isGone(host)
    }
    #expect(desk.deleted == ["First", "Second"])
  }

  enum Away: CaseIterable { case place, app }

  @Test(arguments: Away.allCases)
  func itIsForgottenWhenTheUserGoesAway(away: Away) async throws {
    let host = try await deskHost()
    let first = try host.element("First")
    first.activate()
    try await Task.sleep(for: .milliseconds(150))
    switch away {
    case .place: desk.place += 1
    case .app:
      desk.phase = .inactive
      try await Task.sleep(for: .milliseconds(100))
      desk.phase = .active
    }
    try await nothingComes(host)
    #expect(!desk.question.isAsked)
    #expect(try reachesPaper(host))
    // The next tap counts, with the whole wait.
    #expect(try await press(first, in: host) >= .milliseconds(480))
    try await alert(host)
    // An open alert goes with its place, and not with the app.
    switch away {
    case .place:
      desk.place += 1
      try await isGone(host)
      try await nothingComes(host)
    case .app:
      desk.phase = .inactive
      try await Task.sleep(for: .milliseconds(700))
      #expect(isAtRest(host))
    }
    #expect(desk.deleted.isEmpty)
  }

  // MARK: An alert that does not come

  /// The question is marked open and the system shows nothing. Here nothing could: only the layer
  /// is on the screen, without the alerts.
  @Test func anAlertThatNeverCameDoesNotLockTheScreen() async throws {
    let host = try await HostedView(language: .en) {
      VStack {
        Text(verbatim: "Everything")
        PaperView().frame(width: 100, height: 100)
      }
      .modifier(TakesTouches(question: desk.question))
    }
    desk.question.ask(.letter {})
    try await HostedView.wait(for: "the question") { desk.question.open != nil }
    try await Task.sleep(for: .milliseconds(300))
    #expect(try reachesPaper(host))
    // The next tap is not lost. It waits a second time, because the old alert could still be going.
    let next = Deletion.letter {}
    let start = ContinuousClock.now
    desk.question.ask(next)
    try await Task.sleep(for: .milliseconds(100))
    #expect(try !reachesPaper(host))
    try await HostedView.wait(for: "the next question") {
      desk.question.open != nil && desk.question.asked === next
    }
    #expect(start.duration(to: .now) >= .milliseconds(980))
    try await Task.sleep(for: .milliseconds(100))
    #expect(try reachesPaper(host))
  }

  /// A sheet that is opened during the wait, as VoiceOver can. Whatever the system does with the
  /// alert then, the screen is free afterwards, and the next tap is answered.
  @Test func aSheetDuringTheWaitDoesNotLockTheScreen() async throws {
    let host = try await deskHost()
    let first = try host.element("First")
    first.activate()
    try await Task.sleep(for: .milliseconds(150))
    desk.isSheetOpen = true
    try await Task.sleep(for: .milliseconds(1500))
    desk.isSheetOpen = false
    try await Task.sleep(for: .milliseconds(1500))
    var shown = host.sheet
    if shown != nil {
      try await alert(host)
      try press("Cancel", in: host)
      try await isGone(host)
    }
    #expect(try reachesPaper(host))
    first.activate()
    shown = try await alert(host, after: shown)
    try press("Cancel", in: host)
    try await isGone(host)
    #expect(try reachesPaper(host))
    #expect(desk.deleted.isEmpty)
  }

  // MARK: The red button, too early

  /// The finger that asked, still going, or its slow second tap. Each number is a press, counted
  /// from the moment its alert came.
  @Test(arguments: [[0], [800], [0, 800], [300, 300]])
  func aPressInTheFirstSecondAsksAgain(presses: [Int]) async throws {
    let host = try await deskHost()
    try host.element("First").activate()
    var shown: UIAlertController?
    for milliseconds in presses {
      shown = try await press(at: milliseconds, in: host, after: shown)
      let pressed = ContinuousClock.now
      try await HostedView.wait(for: "the question again") {
        host.sheet != nil && host.sheet !== shown
      }
      let came = pressed.duration(to: .now)
      #expect(came >= .milliseconds(480), "\(came)")
      #expect(host.sheet?.title == "Delete this letter?")
      #expect(desk.deleted.isEmpty)
    }
    try await press(at: 1100, in: host, after: shown)
    try await HostedView.wait(for: "the deletion") { !desk.deleted.isEmpty }
    try await isGone(host)
    try await nothingComes(host)
    #expect(desk.deleted == ["First"])
  }

  @Test(arguments: [0, 300, 800])
  func cancelIsNeverTooEarly(milliseconds: Int) async throws {
    let host = try await deskHost()
    try host.element("First").activate()
    try await press(.cancel, at: milliseconds, in: host)
    try await isGone(host)
    try await nothingComes(host)
    #expect(!desk.question.isAsked)
    #expect(desk.deleted.isEmpty)
    #expect(try reachesPaper(host))
  }

  /// The letter ends in the moment between the early press and the end of its alert.
  @Test func nothingIsAskedAgainWhenTheUserHasLeft() async throws {
    let host = try await deskHost()
    try host.element("First").activate()
    try await press(at: 600, in: host)
    desk.place += 1
    try await isGone(host)
    try await nothingComes(host)
    #expect(!desk.question.isAsked)
    #expect(desk.deleted.isEmpty)
  }

  /// Whether SwiftUI still runs the button's work then is not documented.
  @Test func aLateAnswerAfterLeavingAsksNothing() async throws {
    let deletion = Deletion.letter { Issue.record("deleted") }
    desk.question.ask(deletion)
    try await HostedView.wait(for: "the question") { desk.question.open != nil }
    desk.question.end()
    desk.question.confirm(deletion)
    #expect(!desk.question.isAsked)
  }

  /// Both questions can have the same words, so the user would take the old one for the new.
  @Test func aNewerTapWinsOverAnEarlyPress() async throws {
    let old = Deletion.letter { Issue.record("deleted") }
    let new = Deletion.letter { Issue.record("deleted") }
    desk.question.ask(old)
    try await HostedView.wait(for: "the question") { desk.question.open != nil }
    try await Task.sleep(for: .milliseconds(300))
    desk.question.ask(new)
    desk.question.confirm(old)
    #expect(desk.question.waiting === new)
  }

  // MARK: Cancel

  @Test(arguments: [0, 100, 300, 600])
  func itComesAgainRightAfterCancel(milliseconds: Int) async throws {
    let host = try await deskHost()
    let (first, second) = try (host.element("First"), host.element("Second"))
    first.activate()
    var shown = try await alert(host)
    for _ in 1...2 {
      try press("Cancel", in: host)
      if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
      let came = try await press(second, in: host, after: shown)
      #expect(came >= .milliseconds(480), "\(came)")
      let next = try await alert(host, after: shown)
      // A late word about the first closing must not close it.
      try await Task.sleep(for: .milliseconds(1200))
      #expect(host.sheet === next && isAtRest(host))
      shown = next
    }
    try press("Cancel", in: host)
    try await isGone(host)
    // Nor open another.
    try await nothingComes(host)
    #expect(desk.deleted.isEmpty)
    second.activate()
    try await alert(host, after: shown)
    try await host.agree("Delete")
    // The work begins in a turn of its own, after the alert has gone.
    try await HostedView.wait(for: "the deletion") { !desk.deleted.isEmpty }
    try await isGone(host)
    #expect(desk.deleted == ["Second"])
  }

  // MARK: Deleting

  @Test func twoConfirmationsDeleteOnce() async throws {
    let host = try await deskHost()
    try host.element("First").activate()
    try await alert(host)
    let asked = try #require(desk.question.asked)
    let delete = try #require(host.elements.last { $0.label == "Delete" })
    try await Task.sleep(for: DeletionQuestion.readingTime)
    delete.activate()
    delete.activate()
    desk.question.confirm(asked)
    try await HostedView.wait(for: "the deletion") { !desk.deleted.isEmpty }
    try await isGone(host)
    // Also when the work is long over.
    desk.question.confirm(asked)
    try await nothingComes(host)
    #expect(desk.deleted == ["First"])
  }

  @Test func nothingIsAskedWhileSomethingIsDeleted() async throws {
    let host = try await deskHost()
    let second = try host.element("Second")
    desk.isBusy = true
    try host.element("First").activate()
    let shown = try await alert(host)
    try await host.agree("Delete")
    try await isGone(host)
    second.activate()
    try await nothingComes(host)
    #expect(desk.question.isDeleting && desk.deleted.isEmpty)
    desk.isBusy = false
    try await HostedView.wait(for: "the deletion") { !desk.question.isDeleting }
    // The tap from before does not come back.
    try await nothingComes(host)
    second.activate()
    try await alert(host, after: shown)
    try press("Cancel", in: host)
    try await isGone(host)
    #expect(desk.deleted == ["First"])
  }

  // MARK: The words

  @Test func aNoteStandsUnderTheTitle() async throws {
    let host = try await deskHost()
    let l10n = LocalizationController(language: .en)
    try host.element("Everything").activate()
    let everything = try await alert(host)
    #expect(everything.title == l10n.text(.confirmDeleteEverythingTitle))
    #expect(everything.message == l10n.text(.confirmDeleteEverythingNote))
    #expect(everything.actions.map(\.title) == ["Delete", "Cancel"])
    #expect(everything.actions.map(\.style) == [.destructive, .cancel])
    try press("Cancel", in: host)
    try await isGone(host)
    // Without one there is no empty line either.
    try host.element("First").activate()
    let letter = try await alert(host, after: everything)
    #expect(letter.title == "Delete this letter?")
    #expect(letter.message == nil)
  }

  // MARK: Every place in the app

  enum Place: CaseIterable {
    case deleteAll, unreadable, savedSure, savedUnsure, resultSure, resultUnsure, turnOff
    case everything

    var opener: L10nKey {
      switch self {
      case .deleteAll: .historyDeleteAll
      case .unreadable: .historyRowSaved
      case .savedSure, .savedUnsure, .resultSure, .resultUnsure: .resultDelete
      case .turnOff: .settingsHistoryTurnOffButton
      case .everything: .settingsDeleteAll
      }
    }

    var title: L10nKey {
      switch self {
      case .deleteAll: .confirmDeleteAllTitle
      case .turnOff: .confirmTurnOffTitle
      case .everything: .confirmDeleteEverythingTitle
      default: .confirmDeleteOneTitle
      }
    }

    /// On the red button. Only for the places of the settings list.
    var red: L10nKey { self == .turnOff ? .confirmTurnOffCta : .confirmDelete }
    var isSettings: Bool { self == .turnOff || self == .everything }

    var isUnsure: Bool { self == .savedUnsure || self == .resultUnsure }
    var isResult: Bool { self == .resultSure || self == .resultUnsure }
    var isSaved: Bool { self == .savedSure || self == .savedUnsure }
  }

  private static let tall = HostedView.Screen(
    size: CGSize(width: 402, height: 4000), top: 62, bottom: 34)

  private struct Root: View {
    let model: AppModel
    let desk: Desk
    var body: some View { RootView(model: model).environment(\.scenePhase, desk.phase) }
  }

  private func text(_ key: L10nKey, _ language: AppLanguage = .en) -> String {
    LocalizationController(language: language).text(key)
  }

  /// With one saved letter, and `place` on the screen.
  private func model(_ driver: ModelDriver, at place: Place) async throws -> AppModel {
    AppSettings(defaults: driver.test.defaults).historyEnabled = true
    let model = driver.readyModel()
    model.settings.aiSheetSeen = true
    model.settings.language = .en
    model.l10n.setLanguage(.en)
    let explanation =
      place.isUnsure ? RunningExample.with { $0.confidence = .low } : RunningExample.explanation
    let result = LetterResult(alreadyGuarded: explanation)
    if place.isResult {
      model.startScan()
      try await driver.advance(model, to: .redaction)
      try await driver.send(model, answer: .success(result))
      await model.saving?.value
      #expect(model.path == [.result])
      return model
    }
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
    let id = try #require(await model.history.save(letter, result))
    if place == .unreadable {
      try Data("x".utf8).write(to: SavedFiles(folder: driver.test.history).record(id))
    }
    model.open(place.isSettings ? .settings : .history)
    if place.isSaved { model.open(.saved(id)) }
    return model
  }

  private func app(
    _ model: AppModel, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = Self.tall
  ) async throws -> HostedView {
    let host = try await HostedView(language: model.l10n.language, textSize: textSize, on: screen) {
      Root(model: model, desk: desk)
    }
    try await settled(host, model)
    return host
  }

  private func settled(_ host: HostedView, _ model: AppModel) async throws {
    try await HostedView.wait(for: "\(model.path)") {
      host.navigation?.viewControllers.count == model.path.count + 1
        && host.navigation?.transitionCoordinator == nil
    }
  }

  private func opener(_ place: Place, in host: HostedView) async throws -> HostedView.Element {
    func found() -> HostedView.Element? {
      host.elements.first { $0.identifier == place.opener.rawValue }
    }
    try await HostedView.wait(for: place.opener.rawValue) { found() != nil }
    return try #require(found())
  }

  /// Before its alert comes, and `milliseconds` after that for a press on the red button.
  @Test(arguments: Place.allCases, [0, 800])
  func everyPlaceWaits(place: Place, milliseconds: Int) async throws {
    let driver = try ModelDriver()
    let file = SavedFiles(folder: driver.test.history)
    let model = try await model(driver, at: place)
    let path = model.path
    let host = try await app(model)
    let opener = try await opener(place, in: host)
    let middle = CGPoint(x: opener.frame.midX, y: opener.frame.midY)
    let came = try await press(
      opener,
      then: [
        (150, { opener.activate() }), (300, { touch(middle, in: host) }),
        (600, { touch(middle, in: host) }),
      ], in: host)
    #expect(came >= .milliseconds(480), "\(came)")
    let shown = try await press(at: milliseconds, in: host)
    #expect(shown.title == text(place.title))
    #expect(try await alert(host, after: shown).title == text(place.title))
    #expect(try file.records().count == 1)
    try press("Cancel", in: host)
    try await isGone(host)
    try await nothingComes(host)
    #expect(model.path == path)
    #expect(try file.records().count == 1)
  }

  @Test(arguments: Place.allCases, Away.allCases)
  func everyPlaceForgetsWhenTheUserGoesAway(place: Place, away: Away) async throws {
    let driver = try ModelDriver()
    let file = SavedFiles(folder: driver.test.history)
    let model = try await model(driver, at: place)
    let path = model.path
    let host = try await app(model)
    try await opener(place, in: host).activate()
    try await Task.sleep(for: .milliseconds(150))
    switch away {
    case .place: try press(place.isResult ? text(.resultDone) : text(.navBack), in: host)
    case .app:
      desk.phase = .inactive
      try await Task.sleep(for: .milliseconds(100))
      desk.phase = .active
    }
    try await nothingComes(host)
    #expect(model.path == (away == .app ? path : place.isResult ? [] : path.dropLast()))
    #expect(try file.records().count == 1)
  }

  /// A letter that takes long to read is asked about half a second after that: until then nothing
  /// has shown the user that the tap was taken.
  @Test func theWaitBeginsWhenTheLetterHasBeenRead() async throws {
    let driver = try ModelDriver()
    let model = try await model(driver, at: .unreadable)
    let host = try await app(model)
    let row = try await opener(.unreadable, in: host)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    row.activate()
    try await Task.sleep(for: .milliseconds(700))
    #expect(host.sheet == nil)
    let read = ContinuousClock.now
    disk.release()
    try await HostedView.wait(for: "the alert") { host.sheet != nil }
    let came = read.duration(to: .now)
    #expect(came >= .milliseconds(480), "\(came)")
  }

  /// The app ends an older deletion while the question about the open letter is on its way.
  @Test(arguments: [Place.savedSure, .savedUnsure])
  func nothingIsAskedAboutALetterThatHasGone(place: Place) async throws {
    let driver = try ModelDriver()
    let model = try await model(driver, at: place)
    let host = try await app(model)
    try await opener(place, in: host).activate()
    try await Task.sleep(for: .milliseconds(150))
    #expect(await model.history.delete(try #require(model.history.rows.first).id))
    try await nothingComes(host)
    #expect(model.path == [.history])
  }

  // MARK: Under the finger

  private static let small = HostedView.Screen(
    size: CGSize(width: 375, height: 667), top: 20, bottom: 0)

  /// The second half of a double tap must not delete with the question unread. The page is scrolled
  /// to where the red button comes right under the button that asks, if it can. In the first half
  /// second after the press a finger there touches no alert. Later it touches the red button, which
  /// shows that this test looks in the right place.
  @Test(arguments: DynamicTypeSize.allCases, [true, false])
  func theRedButtonIsNotUnderTheFinger(size: DynamicTypeSize, isSmall: Bool) async throws {
    try await measureRedButton(.turnOff, size: size, isSmall: isSmall)
  }

  @Test(arguments: DynamicTypeSize.allCases, [true, false])
  func theRedButtonOfDeleteAllIsNotUnderTheFinger(
    size: DynamicTypeSize, isSmall: Bool
  ) async throws {
    try await measureRedButton(.everything, size: size, isSmall: isSmall)
  }

  private func measureRedButton(
    _ place: Place, size: DynamicTypeSize, isSmall: Bool
  ) async throws {
    let screen = isSmall ? Self.small : .iPhone17
    let driver = try ModelDriver()
    let model = try await model(driver, at: place)
    let host = try await app(model, textSize: UIContentSizeCategory(size), on: screen)
    let page = try #require(host.page)
    var shown: UIAlertController?
    for language in AppLanguage.allCases {
      model.l10n.setLanguage(language)
      try await HostedView.wait(for: "\(language)") {
        host.elements.contains { $0.label == text(place.opener, language) }
      }
      // Where the red button comes.
      try await opener(place, in: host).activate()
      shown = try await alert(host, after: shown)
      let red = try #require(
        host.elements.last { $0.label == text(place.red, language) }
      ).frame
      try press(text(.confirmCancel, language), in: host)
      try await isGone(host)

      let start = -page.adjustedContentInset.top
      let end = max(
        start, page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height)
      let offset =
        page.contentOffset.y + (try await opener(place, in: host)).frame.midY - red.midY
      page.contentOffset.y = min(max(offset, start), end)
      try await Task.sleep(for: .milliseconds(100))
      let button = try await opener(place, in: host)
      let shared = button.frame.intersection(red).intersection(screen.room)
      // Else this would be a test of nothing.
      if size.isAccessibilitySize { #expect(!shared.isEmpty, "\(language)") }
      guard !shared.isEmpty else { continue }

      func touchesAlert() -> Bool {
        guard let alert = host.sheet as? UIAlertController, alert !== shown else { return false }
        return host.touched(x: shared.midX, y: shared.midY)?.isDescendant(of: alert.view) == true
      }
      let pressed = ContinuousClock.now
      button.activate()
      var reached: Duration?
      while reached == nil {
        let time = pressed.duration(to: .now)
        try #require(time < .seconds(10), "\(language): the red button was never touched")
        if touchesAlert() { reached = time }
        try await Task.sleep(for: .milliseconds(4))
      }
      #expect(try #require(reached) >= .milliseconds(500), "\(language)")
      shown = try await alert(host, after: shown)
      try press(text(.confirmCancel, language), in: host)
      try await isGone(host)
    }
    #expect(model.history.isOn)
  }
}
