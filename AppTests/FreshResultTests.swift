import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A fresh result, sure or not: that it was saved, "Delete this", "Keep this letter", and the sheet
/// that says what saving means.
@MainActor @Suite(.serialized, .timeLimit(.minutes(3)))
struct FreshResultTests {
  enum Answer: CaseIterable {
    case sure, unsure, partial

    var explanation: LetterExplanation {
      switch self {
      case .sure: RunningExample.explanation
      case .unsure: RunningExample.with { $0.confidence = .low }
      case .partial: RunningExample.with { $0.deadline = nil }
      }
    }
  }

  private let driver: ModelDriver
  private var file: SavedFiles { SavedFiles(folder: driver.test.history) }
  private let l10n = LocalizationController(language: .so)

  init() throws { driver = try ModelDriver() }

  // MARK: The app with a result

  /// With a letter on Redaction Preview, on a phone where the AI sheet has been closed once.
  private func model(history isOn: Bool) async throws -> AppModel {
    AppSettings(defaults: driver.test.defaults).historyEnabled = isOn
    let model = driver.readyModel()
    model.settings.aiSheetSeen = true
    model.startScan()
    try await driver.advance(model, to: .redaction)
    await settled(model)
    return model
  }

  /// With a result, and the save on arrival over.
  private func finished(_ answer: Answer = .sure, history isOn: Bool) async throws -> AppModel {
    let model = try await model(history: isOn)
    try await bring(answer, to: model)
    await model.saving?.value
    return model
  }

  private func bring(_ answer: Answer, to model: AppModel) async throws {
    try await driver.send(
      model, answer: .success(LetterResult(alreadyGuarded: answer.explanation)))
    #expect(model.path == [.result])
  }

  /// Returns when all that was asked of the store is done.
  private func settled(_ model: AppModel) async {
    await Task { _ = await model.history.load(UUID()) }.value
  }

  /// What VoiceOver was told.
  @MainActor private final class Told { var notices: [VoiceOverNotice] = [] }
  private let told = Told()

  private func app(
    _ model: AppModel, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = .iPhone17
  ) async throws -> HostedView {
    let scanner = TestScanner()
    let view = try await HostedView(textSize: textSize, on: screen) {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.documentScanner, scanner.view)
        .environment(\.tellVoiceOver) { [told] in told.notices.append($0) }
    }
    try await HostedView.wait(for: "rest") { !isMoving(view) }
    return view
  }

  private func isMoving(_ view: HostedView) -> Bool {
    view.navigation?.transitionCoordinator != nil || view.sheet?.isBeingPresented == true
      || view.sheet?.isBeingDismissed == true
  }

  private func isAtStart(_ view: HostedView) -> Bool {
    view.sheet == nil && view.navigation?.viewControllers.count == 1 && !isMoving(view)
  }

  /// The next letter at the pace of a user, who sees each screen before the next tap.
  private func bringNext(_ answer: Answer, to model: AppModel, in view: HostedView) async throws {
    func settled(_ screens: Int) async throws {
      try await HostedView.wait(for: "\(model.path), scanner: \(model.showsScanner)") {
        view.navigation?.viewControllers.count == screens
          && (view.sheet != nil) == model.showsScanner && !isMoving(view)
      }
    }
    model.startScan()
    try await settled(1)
    try await driver.advance(model, to: .review)
    try await settled(2)
    model.session?.confirmText()
    try await settled(3)
    try await bring(answer, to: model)
    try await settled(2)
  }

  // MARK: What is on the screen

  private func names(_ view: HostedView) -> [String] {
    view.elements.map { element in
      // Its words count: they tell the day.
      if element.identifier == L10nKey.resultSavedOn.rawValue { return element.label }
      return element.identifier.flatMap { $0.isEmpty ? nil : $0 } ?? element.label
    }
  }

  private func has(_ key: L10nKey, _ view: HostedView) -> Bool {
    view.elements.contains { $0.identifier == key.rawValue }
  }

  private func element(
    _ key: L10nKey, in view: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    try #require(
      view.elements.first { $0.identifier == key.rawValue }, "\(key.rawValue): \(names(view))",
      sourceLocation: sourceLocation)
  }

  /// "Saved on …" with the day of the test.
  private var savedLine: String { l10n.text(.resultSavedOn, l10n.date(driver.test.now)) }

  /// Whether there is the line, "Delete this" and "Keep this letter".
  private func shown(_ view: HostedView) -> [Bool] {
    [
      view.elements.contains { $0.label == savedLine }, has(.resultDelete, view),
      has(.resultKeep, view),
    ]
  }

  private func isSheetShown(_ view: HostedView) -> Bool {
    view.sheet != nil && !isMoving(view) && has(.hsheetCta, view)
  }

  private func isAlertShown(_ view: HostedView) -> Bool {
    view.sheet is UIAlertController && !isMoving(view)
  }

  /// The words that nothing is saved, right above the last buttons (P206).
  private func saysNothingIsSaved(_ view: HostedView) -> Bool {
    let names = names(view)
    guard let line = names.firstIndex(of: L10nKey.settingsHistoryOffLine.rawValue) else {
      return false
    }
    #expect(view.elements[line].label == l10n.text(.settingsHistoryOffLine))
    let first = names.first { [L10nKey.resultDone, .lowScanAgain].map(\.rawValue).contains($0) }
    #expect(first != nil && names.dropFirst(line + 1).first == first, "\(names)")
    return true
  }

  /// `saved`, `deletedOne` and `deletedAll`.
  private func counts(_ model: AppModel) -> [Int] {
    [UsageCounters.Counter.saved, .deletedOne, .deletedAll].map(model.counters.total)
  }

  // MARK: Saved on arrival

  /// The disk does nothing until the test lets go.
  @Test(arguments: Answer.allCases)
  func nothingIsShownWhileItIsWritten(answer: Answer) async throws {
    let model = try await model(history: true)
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    try await bring(answer, to: model)
    let view = try await app(model)
    #expect(has(.resultDone, view))
    #expect(shown(view) == [false, false, false])
    #expect(!saysNothingIsSaved(view))
    disk.release()
    try await HostedView.wait(for: "the line") { shown(view) == [true, true, false] }
    // Nobody asked for it, so nobody is interrupted.
    #expect(told.notices.isEmpty)
  }

  /// "Saved" is not said of a letter that is not on the disk.
  @Test(arguments: Answer.allCases)
  func aWaitingLetterCanBeDeletedAndIsNotSaved(answer: Answer) async throws {
    let model = try await model(history: true)
    try file.lock()
    try await bring(answer, to: model)
    await model.saving?.value
    let view = try await app(model)
    #expect(shown(view) == [false, true, false])
    #expect(!saysNothingIsSaved(view))
    try file.unlock()
    model.becameActive()
    try await HostedView.wait(for: "the line") { shown(view) == [true, true, false] }
  }

  @Test(arguments: Answer.allCases)
  func withHistoryOffOnlyASureLetterCanBeKept(answer: Answer) async throws {
    let view = try await app(try await finished(answer, history: false))
    #expect(shown(view) == [false, false, answer == .sure])
    #expect(saysNothingIsSaved(view))
  }

  /// Guardrail 4: all of the letter stands on the page, open, after the last button (P206).
  @Test(arguments: Answer.allCases, [false, true])
  func theWholeLetterEndsThePage(answer: Answer, isSaved: Bool) async throws {
    let view = try await app(try await finished(answer, history: isSaved))
    let all = view.elements
    let heading = try #require(
      all.firstIndex { $0.identifier == L10nKey.originalHeading.rawValue })
    let last: L10nKey = isSaved ? .resultDelete : answer == .sure ? .resultKeep : .resultDone
    #expect(names(view)[heading - 1] == last.rawValue)
    let panel = all[(heading + 1)...]
    #expect(panel.map(\.label).joined(separator: "\n") == ModelDriver.letter)
    #expect(panel.allSatisfy { $0.traits.isDisjoint(with: [.button, .link]) })
    #expect(panel.allSatisfy { $0.frame.minY > all[heading].frame.minY && $0.frame.height > 0 })
  }

  /// History is off, but a letter of before is still on the disk: "Nothing is saved" is untrue.
  @Test(arguments: Answer.allCases)
  func nothingIsSaidWhileAnOldLetterIsOnTheDisk(answer: Answer) async throws {
    let model = try await model(history: true)
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter + "\nAnnet brev"))
    _ = try #require(await model.history.save(letter, ModelDriver.result))
    model.settings.historyEnabled = false
    try await bring(answer, to: model)
    let view = try await app(model)
    #expect(model.history.isOn)
    #expect(!saysNothingIsSaved(view))
  }

  @Test func theLineGoesWhenTheLetterIsSaved() async throws {
    let view = try await app(try await finished(history: false))
    #expect(saysNothingIsSaved(view))
    try element(.resultKeep, in: view).activate()
    try await HostedView.wait(for: "the sheet") { isSheetShown(view) }
    try element(.hsheetCta, in: view).activate()
    try await HostedView.wait(for: "the line") {
      view.sheet == nil && shown(view) == [true, true, false]
    }
    #expect(!saysNothingIsSaved(view))
  }

  // MARK: "Keep this letter"

  @Test(arguments: Answer.allCases)
  func aFailedSaveIsTriedAgainWithoutTheSheet(answer: Answer) async throws {
    let model = try await model(history: true)
    try file.breakFolder()
    try await bring(answer, to: model)
    await model.saving?.value
    let view = try await app(model)
    #expect(shown(view) == [false, false, answer == .sure])
    #expect(!saysNothingIsSaved(view))
    guard answer == .sure else { return try file.mendFolder() }

    // It fails once more, and nothing is said.
    let keep = try element(.resultKeep, in: view)
    keep.activate()
    keep.activate()
    try await Task.sleep(for: .milliseconds(500))
    #expect(view.sheet == nil)
    #expect(shown(view) == [false, false, true])
    #expect(told.notices.isEmpty)

    try file.mendFolder()
    try element(.resultKeep, in: view).activate()
    #expect(view.sheet == nil)
    try await HostedView.wait(for: "the line") { shown(view) == [true, true, false] }
    #expect(view.sheet == nil)
    #expect(counts(model) == [1, 0, 0])
    try await HostedView.wait(for: "the word of it") { told.notices.count == 1 }
  }

  /// The three ways out of the sheet: "Not now", Close and VoiceOver's scrub. The button is pressed
  /// again right after each.
  @Test(arguments: [L10nKey.hsheetNotNow, .sheetClose, nil])
  func notNowSavesNothing(way: L10nKey?) async throws {
    let model = try await finished(history: false)
    let view = try await app(model)
    let keep = try element(.resultKeep, in: view)
    for _ in 1...2 {
      keep.activate()
      try await HostedView.wait(for: "the sheet") { isSheetShown(view) }
      if let way {
        try element(way, in: view).activate()
      } else {
        #expect(try element(.hsheetHeading, in: view).escape())
      }
    }
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await Task.sleep(for: .milliseconds(700))
    #expect(view.sheet == nil)
    await settled(model)
    #expect(!model.settings.historyEnabled)
    #expect(!model.history.isOn)
    #expect(!file.folderExists)
    #expect(counts(model) == [0, 0, 0])
    #expect(shown(view) == [false, false, true])
    #expect(told.notices.isEmpty)
  }

  @Test func twoTapsOnTurnOnSaveOnce() async throws {
    let model = try await finished(history: false)
    let view = try await app(model)
    try element(.resultKeep, in: view).activate()
    try await HostedView.wait(for: "the sheet") { isSheetShown(view) }
    let turnOn = try element(.hsheetCta, in: view)
    turnOn.activate()
    turnOn.activate()
    try await HostedView.wait(for: "the line") {
      view.sheet == nil && shown(view) == [true, true, false]
    }
    await settled(model)
    #expect(model.settings.historyEnabled)
    #expect(try file.records().count == 1)
    #expect(counts(model) == [1, 0, 0])
    #expect(model.path == [.result])
    // The button that VoiceOver was on is gone, so it hears once what has happened.
    try await HostedView.wait(for: "the word of it") { !told.notices.isEmpty }
    #expect(
      told.notices == [
        .announcement(
          NSAttributedString(
            string: savedLine, attributes: [.accessibilitySpeechLanguage: "so"]))
      ])
  }

  /// "Not now" and "Turn on history" with two fingers: the first counts.
  @Test func turnOnAfterNotNowDoesNothing() async throws {
    let model = try await finished(history: false)
    let view = try await app(model)
    try element(.resultKeep, in: view).activate()
    try await HostedView.wait(for: "the sheet") { isSheetShown(view) }
    let (turnOn, notNow) = try (
      element(.hsheetCta, in: view), element(.hsheetNotNow, in: view)
    )
    notNow.activate()
    turnOn.activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    await settled(model)
    #expect(!model.settings.historyEnabled)
    #expect(!file.folderExists)
  }

  private static let smallPhone = HostedView.Screen(
    size: CGSize(width: 375, height: 667), top: 20, bottom: 0)

  @MainActor @Observable final class Switch {
    var isOn = false
  }

  /// What a finger touches where nothing above it takes the tap.
  private final class Backdrop: UIView {}

  private struct BackdropView: UIViewRepresentable {
    func makeUIView(context: Context) -> Backdrop { Backdrop() }
    func updateUIView(_ view: Backdrop, context: Context) {}
  }

  /// The buttons of the sheet, in a sheet that comes when the test says so.
  private struct ButtonsInASheet: View {
    @Bindable var isShown: Switch

    var body: some View {
      Text(verbatim: "Start").sheet(isPresented: $isShown.isOn) {
        HistorySheetButtons(onTurnOn: {}, onClose: {})
          .padding(.horizontal, 20)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(BackdropView())
      }
    }
  }

  /// The second half of a double tap on "Keep this letter" must not turn saving on: nobody has read
  /// the promises by then (ruling P165). Asked is what a finger on each button would touch, from the
  /// first moment of the sheet on.
  ///
  /// The page of the real sheet scrolls, and in there UIKit gives the same view for a button and for
  /// the empty paper beside it. So the buttons stand on a view of the test's own here.
  @Test(
    arguments: [
      UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityExtraLarge,
    ], [true, false])
  func theSheetsButtonsTakeNoTapAtFirst(
    textSize: UIContentSizeCategory, isSmall: Bool
  ) async throws {
    let isShown = Switch()
    let view = try await HostedView(textSize: textSize, on: isSmall ? Self.smallPhone : .iPhone17) {
      ButtonsInASheet(isShown: isShown)
    }
    /// Whether a finger reaches the two buttons. Empty until they are there.
    func open() -> [Bool] {
      guard view.sheet != nil else { return [] }
      return view.elements.filter { $0.traits.contains(.button) }.map(\.frame).filter {
        // The paper beside it is never anything else.
        view.touched(x: $0.minX / 2, y: $0.midY) is Backdrop
      }.map { !(view.touched(x: $0.midX, y: $0.midY) is Backdrop) }
    }

    isShown.isOn = true
    try await HostedView.wait(for: "the buttons") { open().count == 2 }
    let clock = ContinuousClock()
    let start = clock.now
    var looks: [[Bool]] = []
    while clock.now - start < .milliseconds(480) {
      looks.append(open())
      try await Task.sleep(for: .milliseconds(4))
    }
    #expect(looks.count > 3, "\(looks.count)")
    #expect(looks.allSatisfy { $0 == [false, false] }, "\(looks)")
    try await HostedView.wait(for: "taps") { open() == [true, true] }
  }

  // MARK: "Delete this"

  private func openAlert(_ view: HostedView) async throws {
    try element(.resultDelete, in: view).activate()
    try await HostedView.wait(for: "the alert") { isAlertShown(view) }
  }

  private func press(_ key: L10nKey, in view: HostedView) throws {
    try view.element(l10n.text(key)).activate()
  }

  @Test(arguments: Answer.allCases)
  func deleteAsksFirst(answer: Answer) async throws {
    let model = try await finished(answer, history: true)
    let view = try await app(model)
    try await openAlert(view)
    let alert = try #require(view.sheet as? UIAlertController)
    #expect(alert.preferredStyle == .alert)
    #expect(alert.title == l10n.text(.confirmDeleteOneTitle))
    // As they are declared. The system decides where each of them stands.
    #expect(alert.actions.map(\.title) == [.confirmDelete, .confirmCancel].map { l10n.text($0) })
    #expect(alert.actions.map(\.style) == [.destructive, .cancel])
    #expect(alert.preferredAction?.style != .destructive)
    #expect(try file.records().count == 1)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the list") { model.path == [.history] && !isMoving(view) }
    #expect(view.sheet == nil)
    #expect(model.session == nil)
    #expect(try file.records().isEmpty)
    #expect(model.history.rows.isEmpty)
    #expect(counts(model) == [1, 1, 0])
  }

  /// Only the letter on the screen goes.
  @Test(arguments: Answer.allCases)
  func anOlderLetterStays(answer: Answer) async throws {
    let model = try await model(history: true)
    let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter + "\nAnnet brev"))
    let older = try #require(await model.history.save(letter, ModelDriver.result))
    driver.test.now += 60
    try await bring(answer, to: model)
    await model.saving?.value
    #expect(try file.records().count == 2)
    let view = try await app(model)
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    #expect(try file.records() == [older])
    #expect(model.history.rows.map(\.id) == [older])
    #expect(await model.history.load(older).record?.letterText == letter.text.value)
  }

  /// The copy is gone a moment before the result is. That moment is held here: the copy goes while
  /// the question is open, and then the disk is busy with the deletion that the user asked for.
  @Test func aDeletedLetterIsNotKept() async throws {
    let model = try await finished(history: true)
    let view = try await app(model)
    let id = try #require(model.savedID)
    try await openAlert(view)
    #expect(await model.history.delete(id))
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the button") { view.sheet == nil && has(.resultKeep, view) }
    try element(.resultKeep, in: view).activate()
    await disk.settle()
    #expect(model.saving == nil)
    disk.release()
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    await settled(model)
    #expect(try file.records().isEmpty)
    #expect(counts(model) == [1, 1, 0])
  }

  /// A letter that waits was never saved, and is never written.
  @Test func aWaitingLetterIsDeleted() async throws {
    let model = try await model(history: true)
    try file.lock()
    try await bring(.sure, to: model)
    await model.saving?.value
    let view = try await app(model)
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    try file.unlock()
    model.becameActive()
    await settled(model)
    #expect(try file.records().isEmpty)
    #expect(counts(model) == [0, 0, 0])
  }

  /// Cancel, "Delete this" at every moment after it, and Delete.
  @Test(arguments: [0, 1, 50, 150, 250, 350, 450, 600, 900])
  func theAlertOpensAgainRightAfterCancel(milliseconds: Int) async throws {
    let model = try await finished(history: true)
    let view = try await app(model)
    let button = try element(.resultDelete, in: view)
    for _ in 1...2 {
      try await openAlert(view)
      // Nobody reads the question in less than the half second in which a double tap is one tap.
      try await Task.sleep(for: .milliseconds(600))
      let first = view.sheet
      try press(.confirmCancel, in: view)
      if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
      button.activate()
      try await HostedView.wait(for: "the alert again") {
        view.sheet !== first && isAlertShown(view)
      }
      // A late word about the first closing must not close it.
      try await Task.sleep(for: .milliseconds(1200))
      #expect(isAlertShown(view))
      try press(.confirmCancel, in: view)
      try await HostedView.wait(for: "its end") { view.sheet == nil }
      // Nor open a third.
      try await Task.sleep(for: .milliseconds(700))
      #expect(view.sheet == nil)
    }
    #expect(counts(model) == [1, 0, 0])
    #expect(shown(view) == [true, true, false])
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    #expect(counts(model) == [1, 1, 0])
  }

  @Test func aDoubleTapAsksOnce() async throws {
    let model = try await finished(history: true)
    let view = try await app(model)
    let button = try element(.resultDelete, in: view)
    button.activate()
    try await Task.sleep(for: .milliseconds(150))
    button.activate()
    try await HostedView.wait(for: "the alert") { isAlertShown(view) }
    try press(.confirmCancel, in: view)
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await Task.sleep(for: .milliseconds(1200))
    #expect(view.sheet == nil)
    #expect(model.path == [.result])
  }

  @Test(arguments: Answer.allCases)
  func aFailedDeletionChangesNothing(answer: Answer) async throws {
    let model = try await finished(answer, history: true)
    let view = try await app(model)
    let before = names(view)
    let id = try #require(model.savedID)
    try file.lock()
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await Task.sleep(for: .milliseconds(300))
    await settled(model)
    #expect(model.path == [.result])
    #expect(names(view) == before)
    #expect(shown(view) == [true, true, false])
    #expect(try file.records() == [id])
    #expect(counts(model) == [1, 0, 0])
    #expect(told.notices.isEmpty)
    // And it can be tried again.
    try file.unlock()
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "the list") { model.path == [.history] }
    #expect(try file.records().isEmpty)
  }

  /// Done while the disk is busy: the deletion goes on, and leads nowhere. Nothing is asked twice.
  @Test func doneDuringTheDeletion() async throws {
    let model = try await finished(history: true)
    let view = try await app(model)
    let (delete, done) = try (element(.resultDelete, in: view), element(.resultDone, in: view))
    let disk = await HeldDisk(model.history)
    defer { disk.release() }
    try await openAlert(view)
    try await view.agree(l10n.text(.confirmDelete))
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    delete.activate()
    try await Task.sleep(for: .milliseconds(700))
    #expect(view.sheet == nil)
    done.activate()
    #expect(model.session == nil)
    disk.release()
    await settled(model)
    try await HostedView.wait(for: "the start screen") { isAtStart(view) }
    #expect(model.path == [])
    #expect(try file.records().isEmpty)
  }

  // MARK: The letter ends

  enum Over: CaseIterable { case sheet, alert, alertOnUnsure }

  /// Also while the sheet or the alert still comes in.
  @Test(arguments: Over.allCases, [true, false])
  func nothingStaysWhenTheLetterEnds(over: Over, isAtRest: Bool) async throws {
    let answer = over == .alertOnUnsure ? Answer.unsure : .sure
    let model = try await finished(answer, history: over != .sheet)
    let view = try await app(model)
    try element(over == .sheet ? .resultKeep : .resultDelete, in: view).activate()
    try await HostedView.wait(for: "the \(over)") {
      isAtRest ? view.sheet != nil && !isMoving(view) : view.sheet != nil
    }
    let lines = ModelDriver.letter.components(separatedBy: "\n").filter(\.hasWords)
    model.endSession()
    try await Task.sleep(for: .milliseconds(1))
    var read: [Bool] = []
    let end = ContinuousClock.now + .seconds(10)
    while !isAtStart(view), ContinuousClock.now < end {
      read.append(view.elements.contains { row in lines.contains { row.label.contains($0) } })
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(isAtStart(view))
    #expect(!read.contains(true), "\(read.count { $0 }) of \(read.count)")
    await settled(model)
    #expect(model.settings.historyEnabled == (over != .sheet))
    #expect(try file.records().count == (over == .sheet ? 0 : 1))
    // It does not come with the next letter.
    try await bringNext(answer, to: model, in: view)
    try await Task.sleep(for: .milliseconds(700))
    #expect(view.sheet == nil)
  }

  /// "Delete this" and "Scan again" with two fingers: the first counts. The scanner could not come
  /// over an alert that is still on its way.
  @Test(arguments: [true, false])
  func scanAgainWaitsForTheQuestion(isAtRest: Bool) async throws {
    let model = try await finished(.unsure, history: true)
    let view = try await app(model)
    let session = try #require(model.session)
    let again = try element(.lowScanAgain, in: view)
    try element(.resultDelete, in: view).activate()
    if isAtRest { try await HostedView.wait(for: "the alert") { isAlertShown(view) } }
    again.activate()
    #expect(model.session === session && session.step == .finished)
    try await HostedView.wait(for: "the alert") { isAlertShown(view) }
    try press(.confirmCancel, in: view)
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try element(.lowScanAgain, in: view).activate()
    try await HostedView.wait(for: "the scanner") {
      !isMoving(view) && view.elements.contains { $0.label == TestScanner.label }
    }
    #expect(try file.records().count == 1)
  }

  /// `scanAgain()` ends one letter and begins the next in one call, so there is a letter all the
  /// time. The app would put another screen here; this one stays, to be asked.
  @Test func theQuestionEndsWithItsLetter() async throws {
    let model = try await finished(.unsure, history: true)
    let view = try await HostedView { LowConfidenceView(model: model) }
    try await openAlert(view)
    model.scanAgain()
    #expect(model.session?.step == .scanning)
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    #expect(try file.records().count == 1)
  }

  // MARK: The pages and the sheet alone

  private static let noContact = Contact(phone: nil, email: nil, sourceQuote: nil)
  private static let noLink = OfficialLink(domain: nil, url: nil)

  /// A result that is saved, or has another last button.
  private struct Page: View {
    let explanation: LetterExplanation?
    var letter = "NAV"
    var lastButton: ResultPage.LastButton? = .delete {}
    @State var language: AppLanguage
    @Environment(LocalizationController.self) private var l10n

    var body: some View {
      let result = LetterResult(alreadyGuarded: explanation)
      let savedOn = Date(timeIntervalSince1970: 1_797_163_200)
      if result.variant == .result, let explanation {
        ResultPage(
          explanation: explanation, letterText: letter, savedOn: savedOn, language: $language,
          question: .hidden, lastButton: lastButton, isAISheetDue: false, onAISheetClosed: {},
          onLetterText: {}, onAnswer: { _ in }, onDone: {})
      } else {
        LowConfidencePage(
          content: .make(result, explanationLanguage: language, l10n: l10n), letterText: letter,
          savedOn: savedOn, language: $language, isAISheetDue: false, onAISheetClosed: {},
          onLetterText: {}, onContact: {}, onScanAgain: {}, onDone: {}, onDelete: {})
      }
    }
  }

  private static func screen(height: CGFloat) -> HostedView.Screen {
    HostedView.Screen(size: CGSize(width: 402, height: height), top: 20, bottom: 0)
  }

  /// The controls that are filled with the colour of a primary button.
  private func filled(_ view: HostedView) -> [String] {
    var (red, green, blue) = (CGFloat(0), CGFloat(0), CGFloat(0))
    UIColor(Color(.primary)).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
      .getRed(&red, green: &green, blue: &blue, alpha: nil)
    let wanted = [red, green, blue].map { Int(($0 * 255).rounded()) }
    let controls = view.elements.filter {
      !$0.traits.isDisjoint(with: [.button, .link]) && !$0.traits.contains(.selected)
    }
    return controls.filter { control in
      let pixel = view.pixel(x: control.frame.minX + 6, y: control.frame.midY)
      return zip(pixel, wanted).allSatisfy { abs(Int($0) - $1) <= 3 }
    }.map { $0.identifier ?? "" }
  }

  @Test func thereIsOneFilledButton() async throws {
    func nothing(_ draft: inout RunningExample.Draft) {
      draft.contact = Self.noContact
      draft.officialLink = Self.noLink
    }
    let pages: [(LetterExplanation?, ResultPage.LastButton?, String)] = [
      (Answer.sure.explanation, .delete {}, "result.done"),
      (Answer.sure.explanation, .keep {}, "result.done"),
      (Answer.sure.explanation, nil, "result.done"),
      (Answer.unsure.explanation, nil, "contact.call"),
      (Answer.partial.explanation, nil, "contact.call"),
      (nil, nil, "result.done"),
      (
        RunningExample.with {
          $0.deadline = nil
          nothing(&$0)
        }, nil, "result.done"
      ),
    ]
    for (explanation, lastButton, expected) in pages {
      let view = try await HostedView(on: Self.screen(height: 2600)) {
        Page(explanation: explanation, lastButton: lastButton, language: .so)
      }
      #expect(filled(view) == [expected])
    }
    let sheet = try await HostedView(on: Self.screen(height: 1000)) {
      HistorySheetView(onTurnOn: {}, onClose: {})
    }
    #expect(filled(sheet) == ["hsheet.cta"])
  }

  /// The line comes right after the disclosure, and "Delete this" is the last button. Only the
  /// letter itself stands below it.
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func theLineIsReadEarlyAndDeleteLast(textSize: UIContentSizeCategory) async throws {
    let orders: [(LetterExplanation?, String, [String])] = [
      (Answer.sure.explanation, "original.pill", ["result.done"]),
      (Answer.unsure.explanation, "low.heading.a", ["low.scan_again", "result.done"]),
      (nil, "low.heading.a", ["result.done", "low.scan_again"]),
      (Answer.partial.explanation, "low.heading.b", ["result.done"]),
    ]
    for (explanation, third, buttons) in orders {
      let view = try await HostedView(
        language: .en, textSize: textSize,
        on: Self.screen(height: textSize == .large ? 4000 : 24_000)
      ) {
        Page(explanation: explanation, language: .en)
      }
      let read = names(view)
      #expect(Array(read.prefix(3)) == ["result.disclosure", "Saved on 13 December 2026", third])
      let end = buttons + ["result.delete", "original.heading", "NAV"]
      #expect(Array(read.suffix(end.count)) == end)
      #expect(try element(.resultDelete, in: view).label == "Delete this")
    }
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func theSheetSaysFourThings(textSize: UIContentSizeCategory) async throws {
    var calls: [String] = []
    let view = try await HostedView(
      language: .en, textSize: textSize, on: Self.screen(height: 4000)
    ) {
      HistorySheetView(onTurnOn: { calls.append("on") }, onClose: { calls.append("close") })
    }
    #expect(
      view.elements.map(\.label) == [
        "Keep letters on this phone?", "Close",
        "Saved letters stay on this phone only. We cannot see them.",
        """
        We save the explanation and the letter text with ID numbers removed. We never save the \
        photo.
        """,
        "You can delete one letter or all of them at any time.",
        """
        Saved letters are not included in your phone's backup. A new phone starts with no saved \
        letters.
        """,
        "Turn on history", "Not now",
      ])
    #expect(try element(.hsheetHeading, in: view).traits.contains(.header))
    for key in [L10nKey.sheetClose, .hsheetCta, .hsheetNotNow] {
      try element(key, in: view).activate()
    }
    #expect(calls == ["close", "on", "close"])
  }

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  @available(iOS 18, *)
  @Test(arguments: [375, 402] as [CGFloat], DynamicTypeSize.allCases)
  func nothingIsCut(width: CGFloat, textSize: DynamicTypeSize) async throws {
    let screen = HostedView.Screen(size: CGSize(width: width, height: 2000), top: 20, bottom: 0)
    for language in AppLanguage.allCases {
      let states: [(String, AnyView)] = [
        ("sheet", AnyView(HistorySheetView(onTurnOn: {}, onClose: {}))),
        ("sure", AnyView(Page(explanation: Answer.sure.explanation, language: language))),
        (
          "keep",
          AnyView(
            Page(explanation: Answer.sure.explanation, lastButton: .keep {}, language: language))
        ),
        ("A", AnyView(Page(explanation: Answer.unsure.explanation, language: language))),
        ("B", AnyView(Page(explanation: Answer.partial.explanation, language: language))),
      ]
      for (name, state) in states {
        let shown = ShownLayouts()
        let view = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          state.overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            let _ = shown.store(layouts.map(\.layout))
            Color.clear.allowsHitTesting(false)
          }
        }
        #expect(shown.layouts.count > 5, "\(name)")
        #expect(!shown.layouts.contains { $0.isTruncated }, "\(name), \(language)")
        for element in view.elements {
          #expect(
            element.frame.minX >= 0 && element.frame.maxX <= width,
            "\(name), \(language): \(element.label)")
        }
      }
    }
  }
}
