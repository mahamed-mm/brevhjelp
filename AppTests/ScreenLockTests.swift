import LetterPipeline
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// A finger that taps a few times quickly must not press a button of the next screen, which slides
/// in under it (P127). Asked is what a finger would touch, all the time from the change on.
@MainActor @Suite(.serialized, .timeLimit(.minutes(2)))
struct ScreenLockTests {
  private let clock = ContinuousClock()

  /// `isOpen` is false for half a second from `start` on, and then true. The change is drawn in the
  /// next turn, and the system reports its own way back some frames late. No finger is as quick:
  /// 115 ms is the quickest measured.
  private func expectLock(
    from start: ContinuousClock.Instant, sourceLocation: SourceLocation = #_sourceLocation,
    _ isOpen: () -> Bool
  ) async throws {
    while isOpen(), clock.now - start < .milliseconds(100) {
      try await Task.sleep(for: .milliseconds(1))
    }
    var early: [Duration] = []
    while clock.now - start < .milliseconds(480) {
      if isOpen() { early.append(clock.now - start) }
      try await Task.sleep(for: .milliseconds(4))
    }
    #expect(
      early.isEmpty, "\(early.count) times, \(early.first as Any) to \(early.last as Any)",
      sourceLocation: sourceLocation)
    try await HostedView.wait(for: "taps again", sourceLocation: sourceLocation, until: isOpen)
  }

  // MARK: The preview, where a tap can send

  enum WayIn: CaseIterable {
    case yes, stop, scrubOnProcessing, backToLetter, backInTheSheet, scrubOnTheSheet
    case takenAway, takenAwayInSteps, takenAwayWhileItSlidesIn, failedAtOnce
  }

  /// Short, so that Send is on the first screen with the smallest text.
  private static let short = """
    NAV
    Vi har behandlet søknaden din om dagpenger. Du kan ringe oss hvis du har spørsmål om dette vedtaket.
    """

  @Test(arguments: WayIn.allCases)
  func thePreviewTakesNoTapWhenItComes(way: WayIn) async throws {
    let isSheet = way == .backInTheSheet || way == .scrubOnTheSheet
    let explainer = way == .failedAtOnce ? FailingAtOnce() : nil
    let letter = try await LetterOnScreen([Self.short], explainer: explainer)
    try letter.session.confirmText()
    try await letter.show(textSize: isSheet ? .accessibilityMedium : .extraSmall)
    let host = try letter.host
    if isSheet {
      try await letter.tap(.redactJump)
      try await HostedView.wait(for: "Send") {
        host.elements.contains {
          $0.identifier == "redact.cta" && HostedView.Screen.iPhone17.room.contains($0.frame)
        }
      }
      try await Task.sleep(for: .milliseconds(500))
    }
    let send = try await letter.element(.redactCta).frame
    try #require(HostedView.Screen.iPhone17.room.contains(send))
    /// Whether a finger at Send reaches the preview.
    func isOpen() -> Bool {
      guard let stack = host.navigation, stack.viewControllers.count > 2 else { return false }
      return host.touched(x: send.midX, y: send.midY)?
        .isDescendant(of: stack.viewControllers[2].view) == true
    }

    var start = clock.now
    var sends = 1
    if way == .yes {
      sends = 0
      letter.model.back(from: .redaction)
      try await letter.settled()
      let yes = try await letter.element(.reviewYes)
      start = clock.now
      yes.activate()
    } else {
      try await letter.tap(.redactCta)
      if way == .takenAwayWhileItSlidesIn {
        try await HostedView.wait(for: "the slide") {
          host.navigation?.transitionCoordinator != nil
            && host.navigation?.viewControllers.count == 4
        }
      } else if way != .failedAtOnce {
        try await letter.wait(for: .sending)
        try await letter.settled()
      }
      switch way {
      case .backToLetter, .backInTheSheet, .scrubOnTheSheet:
        try await letter.calls.next().answer(.failure(.service))
        try await letter.wait(for: .failed)
        _ = try await letter.element(.processingErrorBack)
        // The sheet has come to rest.
        try await Task.sleep(for: .milliseconds(700))
        #expect((host.sheet != nil) == isSheet)
      case .failedAtOnce: try await letter.wait(for: .failed)
      default: break
      }
      let button: L10nKey = way == .stop ? .processingStop : .processingErrorBack
      switch way {
      case .yes: break
      case .stop, .backToLetter, .backInTheSheet, .failedAtOnce:
        let element = try await letter.element(button)
        start = clock.now
        element.activate()
      case .scrubOnProcessing:
        try await letter.scrub(.processingStop)
        start = clock.now
      case .scrubOnTheSheet:
        let element = try await letter.element(.processingErrorServerTitle)
        start = clock.now
        #expect(element.escape())
      case .takenAway, .takenAwayWhileItSlidesIn:
        start = clock.now
        host.navigation?.popViewController(animated: true)
      case .takenAwayInSteps:
        start = clock.now
        letter.model.path = [.review, .redaction]
      }
    }
    try await expectLock(from: start, isOpen)
    try await letter.settled()
    #expect(letter.model.path == [.review, .redaction])
    #expect(try letter.session.step == .redaction)
    #expect((explainer?.bodies.withLock { $0.count } ?? letter.calls.count) == sends)
    letter.end()
  }

  // MARK: Every other screen

  /// Where it is and how it got there: one step, several at once, a screen that takes the place of
  /// another, and the system's own way back.
  @Test func everyScreenThatComesTakesNoTapAtFirst() async throws {
    let driver = try ModelDriver()
    let model = driver.readyModel()
    model.settings.historyEnabled = true
    // The sheet that comes with the first result lies over the stack until it is closed.
    model.settings.aiSheetSeen = true
    let app = try ShownApp(model)
    try await app.settled()
    #expect(app.takesTaps)
    let ways: [(AppModel) -> Void] = [
      { $0.open(.settings) }, { $0.open(.about) }, { $0.back(from: .about) },
      { $0.open(.language) }, { $0.path = [] }, { $0.open(.history) },
      { _ in app.stack?.popViewController(animated: true) },
      { _ in },
    ]
    for (number, way) in ways.dropLast().enumerated() {
      let before = model.path
      let start = clock.now
      way(model)
      try await expectLock(from: start) { app.takesTaps }
      #expect(model.path != before, "\(number)")
      try await app.settled()
    }

    model.startScan()
    try await app.settled()
    try await driver.advance(model, to: .review)
    try await app.settled()
    // From one screen of the letter to the next, and all of them at once.
    var start = clock.now
    model.session?.confirmText()
    try await expectLock(from: start) { app.takesTaps }
    try await app.settled()
    let sending = Task { await model.send() }
    let call = try await driver.explainer.calls.next()
    try await app.settled()
    start = clock.now
    call.answer(.success(ModelDriver.result))
    await sending.value
    #expect(model.path == [.result])
    try await expectLock(from: start) { app.takesTaps }
    try await app.settled()
    start = clock.now
    model.letterDeleted(from: .result)
    #expect(model.path == [.history])
    try await expectLock(from: start) { app.takesTaps }
  }

  enum SheetOfAResult: CaseIterable { case aiOnUnsure, aiOnSure, history }

  /// A finger reaches the page while its sheet still slides away. Of a letter that was not
  /// understood, Done stands on the first screen: the second half of a double tap on "I understand"
  /// would end it. Asked is whether a finger reaches the page where the sheet's button was. While
  /// the page is locked, UIKit still names the empty view around it.
  @Test(arguments: SheetOfAResult.allCases)
  func aResultTakesNoTapWhenItsSheetGoes(sheet: SheetOfAResult) async throws {
    let letter = try await LetterOnScreen()
    letter.model.settings.aiSheetSeen = sheet == .history
    try letter.session.confirmText()
    try await letter.show()
    try await letter.tap(.redactCta)
    try await letter.calls.next().answer(
      .success(
        LetterResult(alreadyGuarded: sheet == .aiOnUnsure ? nil : RunningExample.explanation)))
    try await HostedView.wait(for: "the result") { letter.model.path == [.result] }
    try await letter.settled()
    if sheet == .history { try await letter.tap(.resultKeep) }
    let host = try letter.host
    try await HostedView.wait(for: "the sheet") { host.sheet?.isBeingPresented == false }
    // By its identifier: the question on the page has a "Not now" too.
    func element(_ key: L10nKey) throws -> HostedView.Element {
      try #require(host.elements.first { $0.identifier == key.rawValue }, "\(key.rawValue)")
    }
    let button = try element(sheet == .history ? .hsheetNotNow : .aisheetCta)
    try await Task.sleep(for: .milliseconds(500))
    let place = button.frame
    try #require(HostedView.Screen.iPhone17.room.contains(place))
    let page = try #require(host.page)
    func isOpen() -> Bool {
      host.touched(x: place.midX, y: place.midY)?.isDescendant(of: page) == true
    }
    #expect(!isOpen())
    let done = try element(.resultDone).frame
    print("F6 \(sheet): the sheet's button \(place), Done \(done)")

    let start = clock.now
    #expect(button.activate())
    try await expectLock(from: start, isOpen)
    #expect(letter.model.path == [.result])
  }

  /// A finger in the middle of a tap on a screen that stays is not cut off.
  @Test func aScreenThatStaysTakesEveryTap() async throws {
    let letter = try await LetterOnScreen([Self.short])
    try letter.session.confirmText()
    try await letter.show()
    let host = try letter.host
    func isOpen() -> Bool {
      guard let stack = host.navigation else { return false }
      return host.touched(x: 201, y: 500)?.isDescendant(of: stack.view) == true
    }
    try await HostedView.wait(for: "taps", until: isOpen)
    let changes: [() throws -> Void] = [
      { letter.model.l10n.setLanguage(.nb) }, { host.setTextSize(.xLarge) },
      { letter.model.becameActive() }, { letter.model.path = letter.model.path },
      { letter.model.open(.settings) }, { letter.model.back(from: .review) },
    ]
    for (number, change) in changes.enumerated() {
      try change()
      for _ in 0..<20 {
        #expect(isOpen(), "\(number)")
        try await Task.sleep(for: .milliseconds(10))
      }
    }
    #expect(letter.model.path == [.review, .redaction])
    // On Processing too, when the letter has been handed over.
    try await letter.tap(.redactCta)
    let call = try await letter.calls.next()
    try await letter.settled()
    try await HostedView.wait(for: "taps", until: isOpen)
    call.input.onBodySent()
    for _ in 0..<20 {
      #expect(isOpen())
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(try letter.session.isBodySent)
    letter.end()
  }

  @MainActor @Observable final class Count {
    var value = 0
  }

  /// Counts on by itself, in the update that a change began.
  private struct CountsOn: View {
    let count: Count
    let limit: Int

    var body: some View {
      NavigationStack { Button(String("a")) {} }
        .tapLock(on: count.value)
        .onChange(of: count.value) { if count.value < limit { count.value += 1 } }
    }
  }

  /// SwiftUI does not tell of the third change in one update. The lock ends all the same, and not
  /// early: nobody could tap again otherwise.
  @Test(arguments: [2, 3, 20]) func theLockEndsAfterManyChangesInOneUpdate(limit: Int) async throws
  {
    let count = Count()
    let view = try await HostedView { CountsOn(count: count, limit: limit) }
    let stack = try #require(view.navigation)
    func isOpen() -> Bool { view.touched(x: 201, y: 437)?.isDescendant(of: stack.view) == true }
    #expect(isOpen())
    let start = clock.now
    count.value = 1
    try await expectLock(from: start, isOpen)
    #expect(count.value >= min(limit, 3))
    try await Task.sleep(for: .milliseconds(700))
    #expect(isOpen())
  }

  /// A long letter takes its time to be drawn, and the taps of that time come after it.
  @Test func timeInWhichTheAppIsBusyDoesNotCount() async throws {
    let app = try ShownApp(ModelDriver().readyModel())
    try await app.settled()
    app.model.open(.settings)
    try await HostedView.wait(for: "the lock") { !app.takesTaps }
    usleep(800_000)
    let start = clock.now
    var early = 0
    while clock.now - start < .milliseconds(300) {
      if app.takesTaps { early += 1 }
      try await Task.sleep(for: .milliseconds(4))
    }
    #expect(early == 0)
    try await HostedView.wait(for: "taps again") { app.takesTaps }
  }
}
