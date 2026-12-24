import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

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

    func delete(_ name: String) async {
      while isBusy { try? await Task.sleep(for: .milliseconds(10)) }
      deleted.append(name)
    }
  }

  private struct DeskView: View {
    let desk: Desk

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
      .asksBeforeDeleting(desk.question, endsWith: desk.place)
      .environment(\.scenePhase, desk.phase)
    }
  }

  private let desk = Desk()

  private func deskHost() async throws -> HostedView {
    try await HostedView(language: .en) { DeskView(desk: desk) }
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

  /// Presses `opener`, then the others at their milliseconds, and returns when an alert other than
  /// `old` came, counted from the first press. `look` is asked all the time until then.
  private func press(
    _ opener: HostedView.Element, then others: [(Int, HostedView.Element)] = [],
    in host: HostedView, after old: UIViewController? = nil,
    look: (Duration) -> Void = { _ in }
  ) async throws -> Duration {
    let start = ContinuousClock.now
    var left = others
    opener.activate()
    while host.sheet == nil || host.sheet === old {
      let time = start.duration(to: .now)
      try #require(time < .seconds(10), "no alert")
      if let (due, other) = left.first, time >= .milliseconds(due) {
        other.activate()
        left.removeFirst()
      }
      look(time)
      try await Task.sleep(for: .milliseconds(4))
    }
    let came = start.duration(to: .now)
    #expect(left.isEmpty, "the alert came before all taps were made")
    return came
  }

  // MARK: The wait

  /// Taps in between do nothing, whatever they are on, and no finger reaches the screen.
  @Test func itComesHalfASecondAfterTheTap() async throws {
    let host = try await deskHost()
    let (first, second) = try (host.element("First"), host.element("Second"))
    let everything = try host.element("Everything")
    let spot = CGPoint(x: HostedView.size.width / 2, y: everything.frame.maxY + 70)
    func reachesPaper() -> Bool { host.touched(x: spot.x, y: spot.y) is Paper }
    #expect(reachesPaper())
    var reached: [Bool] = []
    let came = try await press(
      first, then: [(150, second), (300, second), (400, everything)], in: host
    ) {
      // The first moments go to the update itself, and the last to the system, which needs some
      // hundredths of a second to put the alert up.
      if $0 > .milliseconds(100) && $0 < .milliseconds(480) { reached.append(reachesPaper()) }
    }
    #expect(came >= .milliseconds(480), "\(came)")
    #expect(reached.count > 3 && !reached.contains(true), "\(reached)")
    #expect(try await alert(host).title == "Delete this letter?")
    #expect(desk.deleted.isEmpty)
    try press("Delete", in: host)
    try await isGone(host)
    try await nothingComes(host)
    #expect(desk.deleted == ["First"])
    #expect(reachesPaper())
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
      try press("Delete", in: host)
      try await HostedView.wait(for: name) { desk.deleted.last == name }
      try await isGone(host)
    }
    #expect(desk.deleted == ["First", "Second"])
  }

  /// A screen that had to read something first does not make the user wait twice.
  @Test func theTimeCountsFromTheTap() async throws {
    let start = ContinuousClock.now
    desk.question.ask(.letter {}, tapped: start - .milliseconds(400))
    #expect(desk.question.open == nil && desk.question.isAsked)
    try await HostedView.wait(for: "the question") { desk.question.open != nil }
    let came = start.duration(to: .now)
    #expect(came >= .milliseconds(90) && came < .milliseconds(450), "\(came)")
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
    try press("Delete", in: host)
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
    try press("Delete", in: host)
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

    var opener: L10nKey {
      switch self {
      case .deleteAll: .historyDeleteAll
      case .unreadable: .historyRowSaved
      case .savedSure, .savedUnsure, .resultSure, .resultUnsure: .resultDelete
      case .turnOff: .settingsHistoryTurnOffButton
      }
    }

    var title: L10nKey {
      switch self {
      case .deleteAll: .confirmDeleteAllTitle
      case .turnOff: .confirmTurnOffTitle
      default: .confirmDeleteOneTitle
      }
    }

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
    model.open(place == .turnOff ? .settings : .history)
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

  @Test(arguments: Place.allCases)
  func everyPlaceWaits(place: Place) async throws {
    let driver = try ModelDriver()
    let file = SavedFiles(folder: driver.test.history)
    let model = try await model(driver, at: place)
    let path = model.path
    let host = try await app(model)
    let opener = try await opener(place, in: host)
    let came = try await press(opener, then: [(150, opener), (300, opener)], in: host)
    #expect(came >= .milliseconds(480), "\(came)")
    #expect(try await alert(host).title == text(place.title))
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
    let screen = isSmall ? Self.small : .iPhone17
    let driver = try ModelDriver()
    let model = try await model(driver, at: .turnOff)
    let host = try await app(model, textSize: UIContentSizeCategory(size), on: screen)
    let page = try #require(host.page)
    var shown: UIAlertController?
    for language in AppLanguage.allCases {
      model.l10n.setLanguage(language)
      try await HostedView.wait(for: "\(language)") {
        host.elements.contains { $0.label == text(.settingsHistoryTurnOffButton, language) }
      }
      // Where the red button comes.
      try await opener(.turnOff, in: host).activate()
      shown = try await alert(host, after: shown)
      let red = try #require(
        host.elements.last { $0.label == text(.confirmTurnOffCta, language) }
      ).frame
      try press(text(.confirmCancel, language), in: host)
      try await isGone(host)

      let start = -page.adjustedContentInset.top
      let end = max(
        start, page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height)
      let offset =
        page.contentOffset.y + (try await opener(.turnOff, in: host)).frame.midY - red.midY
      page.contentOffset.y = min(max(offset, start), end)
      try await Task.sleep(for: .milliseconds(100))
      let button = try await opener(.turnOff, in: host)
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
