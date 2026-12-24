import ExplainClient
import Foundation
import LetterPipeline
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The wait for the explanation, Stop, and the one failure there is (screens.md 2.8).
@MainActor @Suite(.timeLimit(.minutes(2)))
struct ProcessingTests {
  private static let sending = "Qoraalka ayaa la dirayaa…"
  private nonisolated static let withoutID = "Waa la diray, lambarkaaga aqoonsi la'aantiis."
  private nonisolated static let noID = "Waa la diray. Warqaddan lambar aqoonsi lagama helin."
  private static let stop = "Jooji oo dib u noqo"
  private static let bar = "Warqadda ayaa la sharxayaa"
  private static let wait = "Tani badanaa waxay qaadataa wax ka yar hal daqiiqo."
  private static let stopped = "Waa la joojiyay. Waxba lama kaydin."
  private static let failure = [
    "Adeegga lama gaari karin.", "Waxba lama kaydin.",
    "\"Isku day mar kale\" wuxuu mar kale dirayaa isla qoraalkii.", "Isku day mar kale",
    "Ku noqo warqadda",
  ]
  /// Fails the checksum: it is removed because of its label.
  private nonisolated static let withID = RunningExample.letterWithoutID.replacing(
    "\n\nVedtak om dagpenger", with: "\nFødselsnummer: 010203 12345\n\nVedtak om dagpenger")

  /// What VoiceOver was given to say.
  @MainActor final class Spoken {
    private(set) var all: [NSAttributedString] = []
    var words: [String] { all.map(\.string) }
    func hear(_ words: NSAttributedString) { all.append(words) }
  }

  /// The letter's screens as the app has them, with a clock and an ear of the test's own.
  private struct Flow: View {
    @Bindable var model: AppModel
    let clock: HeldClock
    let spoken: Spoken

    var body: some View {
      NavigationStack(path: $model.path) {
        Text(verbatim: "Start").navigationDestination(for: Route.self) { route in
          switch route {
          case .review: TextReviewView(model: model)
          case .redaction: RedactionPreviewView(model: model)
          default: ProcessingView(model: model, clock: clock, announce: spoken.hear)
          }
        }
      }
    }
  }

  private let clock = HeldClock()
  private let spoken = Spoken()

  /// At the preview, on the screen.
  private func preview(
    _ page: String = RunningExample.letterWithoutID, language: AppLanguage = .so,
    explainer: (any LetterExplaining)? = nil, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = .iPhone17
  ) async throws -> LetterOnScreen {
    let letter = try await LetterOnScreen([page], language: language, explainer: explainer)
    try letter.session.confirmText()
    try await letter.show(textSize: textSize, on: screen) {
      Flow(model: $0, clock: clock, spoken: spoken)
    }
    return letter
  }

  private typealias Call = HeldCalls<HeldExplainer.Input, LetterOnScreen.HeldResult>.Call

  private func press(_ letter: LetterOnScreen) async throws -> Call {
    try await letter.tap(.redactCta)
    let call = try await letter.calls.next()
    try await letter.settled()
    return call
  }

  private func failed(_ letter: LetterOnScreen) async throws {
    try await press(letter).answer(.failure(.service))
    try await letter.wait(for: .failed)
    try await isShown(Self.failure, letter)
  }

  /// Until exactly these are on the screen, in this order.
  private func isShown(
    _ labels: [String], _ letter: LetterOnScreen,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: "\(labels)", sourceLocation: sourceLocation) {
      (try? letter.labels) == labels
    }
  }

  // MARK: While it is sent

  /// R-26: that it was sent is said when the system has reported it, and not before.
  @Test(arguments: [(withID, withoutID), (RunningExample.letterWithoutID, noID)])
  func statusLine(page: String, reassurance: String) async throws {
    let letter = try await preview(page)
    let call = try await press(letter)
    #expect(try letter.labels == [Self.bar, Self.sending, Self.stop])
    // One control and no way back but it.
    #expect(
      try letter.elements.filter { $0.traits.contains(.button) }.map(\.identifier)
        == ["processing.stop"])
    #expect(letter.model.session?.isBodySent == false)
    call.input.onBodySent()
    try await isShown([Self.bar, reassurance, Self.stop], letter)
    letter.end()
  }

  @Test func waitLineAfterFourSeconds() async throws {
    let letter = try await preview()
    let call = try await press(letter)
    try await HostedView.wait(for: "the timer") { clock.sleepers == 1 }
    clock.advance(by: .milliseconds(3_999))
    #expect(clock.sleepers == 1)
    #expect(try letter.labels == [Self.bar, Self.sending, Self.stop])
    clock.advance(by: .milliseconds(1))
    try await isShown([Self.bar, Self.sending, Self.stop, Self.wait], letter)
    call.input.onBodySent()
    try await isShown([Self.bar, Self.noID, Self.stop, Self.wait], letter)
    #expect(spoken.words == [Self.sending, Self.wait, Self.noID])
    letter.end()
  }

  /// Before that its room is empty, and not a sentence that only VoiceOver misses.
  @Test func theWaitLineIsNotDrawnBefore() throws {
    func part(_ isSlow: Bool) throws -> Drawing {
      try Drawing(width: 362) {
        SendingPart(isBodySent: false, removedCount: 0, isSlow: isSlow) {}
          .localized(by: LocalizationController(language: .so))
          .transaction { $0.animation = nil }
      }
    }
    let (early, late) = (try part(false), try part(true))
    #expect(early.size == late.size)
    #expect(early.rows(.black).count < late.rows(.black).count)
  }

  /// An announcement is not on the screen and gets no language from it. The last one may wait for
  /// what VoiceOver is reading; the others are about what happens now.
  @Test func announcementsHaveALanguageAndAnOrder() async throws {
    let letter = try await preview()
    let call = try await press(letter)
    #expect(spoken.words == [Self.sending])
    call.input.onBodySent()
    try await HostedView.wait(for: "the reassurance") { spoken.all.count == 2 }
    try await HostedView.wait(for: "the timer") { clock.sleepers == 1 }
    clock.advance(by: .seconds(4))
    try await HostedView.wait(for: "the wait line") { spoken.all.count == 3 }
    try await letter.tap(.processingStop)
    #expect(spoken.words == [Self.sending, Self.noID, Self.wait, Self.stopped])
    #expect(spoken.all.flatMap(\.spokenLanguages) == ["so", "so", "so", "so"])
    let priorities = spoken.all.map {
      $0.attribute(.accessibilitySpeechAnnouncementPriority, at: 0, effectiveRange: nil)
        as? UIAccessibilityPriority
    }
    #expect(priorities == [.high, .high, .low, .high])
    try await letter.settled()
    // Nothing more, also not from the timer.
    clock.advance(by: .seconds(60))
    try await Task.sleep(for: .milliseconds(100))
    #expect(spoken.all.count == 4)
    letter.end()
  }

  // MARK: Where Stop is

  private func topOfStop(_ letter: LetterOnScreen) async throws -> CGFloat {
    try await letter.element(.processingStop).frame.minY
  }

  /// A finger on its way to Stop must find it there, whatever comes in the meantime.
  @Test(
    arguments: AppLanguage.allCases,
    [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func stopNeverMoves(language: AppLanguage, textSize: UIContentSizeCategory) async throws {
    for page in [Self.withID, RunningExample.letterWithoutID] {
      let clock = HeldClock()
      let letter = try await LetterOnScreen([page], language: language)
      try letter.session.confirmText()
      try await letter.show(textSize: textSize) { Flow(model: $0, clock: clock, spoken: spoken) }
      let call = try await press(letter)
      let top = try await topOfStop(letter)
      // P33, with the sizes iOS itself has at AX5.
      #expect(top < 600, "\(top)")
      call.input.onBodySent()
      try await HostedView.wait(for: "the reassurance") {
        try! !letter.isShown(.processingSending)
      }
      #expect(try await topOfStop(letter) == top)
      try await HostedView.wait(for: "the timer") { clock.sleepers == 1 }
      clock.advance(by: .seconds(4))
      try await HostedView.wait(for: "the wait line") { try! letter.isShown(.processingWait) }
      #expect(try await topOfStop(letter) == top)
      let wait = try await letter.element(.processingWait)
      let stop = try await letter.element(.processingStop)
      #expect(wait.frame.minY >= stop.frame.maxY)
      letter.end()
    }
  }

  // MARK: Stop

  enum Moment: CaseIterable { case early, sent, slow }

  /// The button, or VoiceOver's two-finger scrub (P56).
  @Test(arguments: Moment.allCases, [true, false])
  func stopLeadsToThePreview(moment: Moment, isScrub: Bool) async throws {
    let letter = try await preview()
    let call = try await press(letter)
    if moment != .early {
      call.input.onBodySent()
      try await HostedView.wait(for: "the reassurance") { spoken.words.last == Self.noID }
    }
    if moment == .slow {
      try await HostedView.wait(for: "the timer") { clock.sleepers == 1 }
      clock.advance(by: .seconds(4))
      try await HostedView.wait(for: "the wait line") { spoken.words.last == Self.wait }
    }
    if isScrub {
      let first = try #require(try letter.elements.first)
      #expect(first.escape())
    } else {
      let stop = try await letter.element(.processingStop)
      stop.activate()
      stop.activate()
    }
    #expect(try letter.session.step == .redaction)
    #expect(spoken.words.filter { $0 == Self.stopped }.count == 1)
    #expect(spoken.words.last == Self.stopped)
    try await letter.settled()
    #expect(letter.model.path == [.review, .redaction])
    #expect(try letter.isShown(.redactCta))
    // The answer comes too late.
    call.answer(.success(ModelDriver.result))
    try await Task.sleep(for: .milliseconds(100))
    #expect(try letter.session.step == .redaction)
    #expect(letter.calls.count == 1 && letter.calls.cancelled == 1)
    #expect(spoken.words.last == Self.stopped)
  }

  /// Not even while the screen slides out: nothing is being sent any more.
  @Test(arguments: [true, false])
  func afterStopNothingSaysThatItIsSent(isSent: Bool) async throws {
    let letter = try await preview()
    let call = try await press(letter)
    if isSent {
      call.input.onBodySent()
      try await HostedView.wait(for: "the reassurance") { spoken.words.last == Self.noID }
    }
    try await letter.tap(.processingStop)
    try await Task.sleep(for: .milliseconds(1))
    var seen: Set<String> = []
    while try letter.host.navigation?.transitionCoordinator != nil {
      seen.formUnion(try letter.labels)
      try await Task.sleep(for: .milliseconds(5))
    }
    try await letter.settled()
    #expect(seen.isDisjoint(with: [Self.bar, Self.sending, Self.noID, Self.stop]), "\(seen)")
    #expect(try letter.isShown(.redactCta))
    letter.end()
  }

  /// The swipe would leave without saying that the request was cancelled.
  @Test func thereIsNoOtherWayBack() async throws {
    let letter = try await preview()
    _ = try await press(letter)
    #expect(try letter.elements.count == 3)
    let navigation = try #require(try letter.host.navigation)
    #expect(navigation.isNavigationBarHidden)
    let swipe = try #require(navigation.interactivePopGestureRecognizer)
    #expect(swipe.delegate?.gestureRecognizerShouldBegin?(swipe) == false)
    letter.end()
  }

  /// P93: when the system takes the screen away, the model stops the send. The screen adds nothing
  /// to it, and sends nothing.
  @Test func takenAwayByTheSystemItDoesNothing() async throws {
    let letter = try await preview()
    _ = try await press(letter)
    try #require(try letter.host.navigation).popViewController(animated: false)
    try await letter.wait(for: .redaction)
    try await letter.settled()
    try await Task.sleep(for: .milliseconds(200))
    #expect(letter.calls.count == 1)
    #expect(spoken.words == [Self.sending])
    letter.end()
  }

  // MARK: The failure

  /// There is one sentence for every failure. That nothing has left the phone is never said, since
  /// the app does not know it.
  @Test(arguments: [ExplainFailure.service, .cancelled], AppLanguage.allCases)
  func failureShowsServiceCopyOnly(cause: ExplainFailure, language: AppLanguage) async throws {
    let letter = try await preview(language: language)
    try await press(letter).answer(.failure(cause))
    let keys: [L10nKey] = [
      .processingErrorServerTitle, .processingErrorServerBody, .processingErrorRetryNote,
      .processingErrorRetry, .processingErrorBack,
    ]
    try await isShown(keys.map { letter.text($0) }, letter)
    let shown = try letter.elements
    #expect(shown.first?.identifier == "processing.error.server_title")
    #expect(shown.first?.traits.contains(.header) == true)
    #expect(try letter.host.sheet == nil)
  }

  @Test func theBarGoesWithTheFailure() async throws {
    let letter = try await preview()
    try await failed(letter)
    // The wait line of a send that is over does not come.
    clock.advance(by: .seconds(60))
    try await Task.sleep(for: .milliseconds(100))
    #expect(try letter.labels == Self.failure)
    #expect(spoken.words == [Self.sending])
    #expect(letter.calls.count == 1)
  }

  /// The same bytes again, once for two presses, and the wait begins anew.
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func tryAgainSendsTheSameOnce(textSize: UIContentSizeCategory) async throws {
    let letter = try await preview(Self.withID, textSize: textSize)
    let first = try await press(letter)
    first.input.onBodySent()
    try await HostedView.wait(for: "the reassurance") { spoken.all.count == 2 }
    first.answer(.failure(.service))
    try await isShown(Self.failure, letter)
    #expect((try letter.host.sheet != nil) == (textSize == .accessibilityMedium))
    let again = try await letter.element(.processingErrorRetry)
    again.activate()
    again.activate()
    let second = try await letter.calls.next()
    #expect(second.input.letter.request.body == first.input.letter.request.body)
    // It has not been sent a second time yet, and nothing says so.
    try await isShown([Self.bar, Self.sending, Self.stop], letter)
    #expect(spoken.words == [Self.sending, Self.withoutID, Self.sending])
    // A sheet that has closed must not lead back to the letter.
    try await HostedView.wait(for: "the sheet to go") { (try? letter.host.sheet) == nil }
    try await Task.sleep(for: .milliseconds(700))
    #expect(try letter.session.step == .sending)
    #expect(letter.calls.count == 2)
    try await HostedView.wait(for: "the timer") { clock.sleepers == 1 }
    clock.advance(by: .seconds(4))
    try await isShown([Self.bar, Self.sending, Self.stop, Self.wait], letter)
    second.answer(.success(ModelDriver.result))
    try await letter.wait(for: .finished)
  }

  /// It fails before anything is drawn. The card is there again, two or three presses in one update
  /// were one send, and what is left of the old sheet leads nowhere.
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium], [2, 3])
  func tryAgainThatFailsAtOnceIsOneSend(
    textSize: UIContentSizeCategory, presses: Int
  ) async throws {
    let explainer = FailingAtOnce()
    let letter = try await preview(explainer: explainer, textSize: textSize)
    try await letter.tap(.redactCta)
    try await isShown(Self.failure, letter)
    try await letter.settled()
    for round in 2...4 {
      let again = try await letter.element(.processingErrorRetry)
      for _ in 0..<presses { again.activate() }
      try await letter.wait(for: .failed)
      try await Task.sleep(for: .milliseconds(900))
      #expect(explainer.bodies.withLock { $0.count } == round)
      #expect(try letter.session.step == .failed)
      try await isShown(Self.failure, letter)
    }
    #expect(Set(explainer.bodies.withLock { $0 }).count == 1)
  }

  enum OldPress: CaseIterable { case again, back, scrub }

  /// The sheet of the first failure slides out while the second one is there already. Nothing on it
  /// counts any more: it does not send, and it does not lead away from a failure that nobody has
  /// seen yet. The slide is slowed down here, so that the press comes in the middle of it.
  @Test(arguments: OldPress.allCases)
  func theOldSheetDoesNothing(press old: OldPress) async throws {
    let letter = try await preview(textSize: .accessibilityMedium)
    try await failed(letter)
    let host = try letter.host
    let sheet = try #require(host.sheet)
    let window = try #require(sheet.view.window)
    let again = try await letter.element(.processingErrorRetry)
    let back = try await letter.element(.processingErrorBack)
    let title = try await letter.element(.processingErrorServerTitle)

    // A sheet that has not come in yet does not slide out.
    try await HostedView.wait(for: "the first sheet") { !sheet.isBeingPresented }
    // The time of the layer goes on from now, only slower.
    let now = CACurrentMediaTime()
    (window.layer.beginTime, window.layer.timeOffset, window.layer.speed) = (now, now, 0.05)
    func endSlowMotion() {
      (window.layer.beginTime, window.layer.timeOffset, window.layer.speed) = (0, 0, 1)
    }
    defer { endSlowMotion() }
    again.activate()
    let second = try await letter.calls.next()
    try await HostedView.wait(for: "the slide") { sheet.isBeingDismissed }
    second.answer(.failure(.service))
    try await letter.wait(for: .failed)
    for _ in 0..<3 {
      switch old {
      case .again: again.activate()
      case .back: back.activate()
      case .scrub: _ = title.escape()
      }
      try await Task.sleep(for: .milliseconds(50))
    }
    #expect(host.sheet === sheet && sheet.isBeingDismissed)
    #expect(letter.calls.count == 2)
    #expect(try letter.session.step == .failed)
    #expect(letter.model.path == [.review, .redaction, .processing])

    endSlowMotion()
    try await HostedView.wait(for: "the new sheet") { host.sheet.map { $0 !== sheet } ?? false }
    try await isShown(Self.failure, letter)
    // The new one sends, and once.
    let next = try await letter.element(.processingErrorRetry)
    next.activate()
    next.activate()
    _ = try await letter.calls.next()
    try await Task.sleep(for: .milliseconds(700))
    #expect(letter.calls.count == 3)
    #expect(try letter.session.step == .sending)
    letter.end()
  }

  /// A second tap of a finger lands where the card was, or on a card that has just come.
  @Test func aNewCardTakesNoTapAtOnce() async throws {
    let letter = try await preview(explainer: FailingAtOnce())
    try await letter.tap(.redactCta)
    try await isShown(Self.failure, letter)
    try await letter.settled()
    let again = try await letter.element(.processingErrorRetry)
    let page = try #require(try letter.host.navigation?.topViewController?.view)
    /// Whether a finger there reaches what is in the page.
    func isTouched() throws -> Bool {
      let view = try letter.host.touched(x: again.frame.midX, y: again.frame.midY)
      return view.map { $0 !== page && $0.isDescendant(of: page) } ?? false
    }
    try await HostedView.wait(for: "taps") { (try? isTouched()) == true }
    again.activate()
    try await letter.wait(for: .failed)
    try await HostedView.wait(for: "the lock") { (try? isTouched()) == false }
    #expect(try letter.labels == Self.failure)
    try await HostedView.wait(for: "taps again") { (try? isTouched()) == true }
  }

  /// The lock of the screen does not reach a sheet, so the sheet has its own: when it comes, and
  /// again after "Try again" has failed at once. The old sheet then slides away and another comes.
  /// A finger may still reach the old one, which can miss the lock. What it presses sends nothing.
  @Test func aCardInASheetTakesNoTapAtOnce() async throws {
    let explainer = FailingAtOnce()
    let letter = try await preview(explainer: explainer, textSize: .accessibilityMedium)
    let host = try letter.host
    let clock = ContinuousClock()
    /// Looked up each time: the one of a sheet that has gone no longer says where it is.
    func button() -> HostedView.Element? {
      host.elements.first { $0.identifier == L10nKey.processingErrorRetry.rawValue }
    }
    /// Whether a finger on it reaches the page of the sheet. While it is locked the system gives
    /// what is around the page.
    func isTouched() -> Bool {
      guard let place = button()?.frame, let sheet = host.sheet?.view else { return false }
      var view = host.touched(x: place.midX, y: place.midY)
      while let current = view {
        if current is UIScrollView { return current.isDescendant(of: sheet) }
        view = current.superview
      }
      return false
    }

    // Other tests run in between and can hold this one up, so what is counted here are the looks at
    // the sheet, and not the time since it came.
    try await letter.tap(.redactCta)
    _ = try await letter.element(.processingErrorRetry)
    var looks = 0
    while !isTouched(), looks < 1_000 {
      looks += 1
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect((10..<1_000).contains(looks))
    try await isShown(Self.failure, letter)
    let again = try await letter.element(.processingErrorRetry)
    let pressed = clock.now
    again.activate()
    // Tap after tap from the first look after the press, through both sheets.
    try await Task.sleep(for: .milliseconds(1))
    while clock.now - pressed < .milliseconds(480) {
      if isTouched() { button()?.activate() }
      try await Task.sleep(for: .milliseconds(10))
    }
    try await HostedView.wait(for: "taps", until: isTouched)
    #expect(explainer.bodies.withLock { $0.count } == 2)
    #expect(try letter.session.step == .failed)
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium], ["button", "scrub"])
  func backToTheLetter(textSize: UIContentSizeCategory, way: String) async throws {
    let letter = try await preview(textSize: textSize)
    try await failed(letter)
    if way == "button" {
      try await letter.tap(.processingErrorBack)
    } else {
      // On a sheet this is the way of the swipe.
      try await letter.scrub(.processingErrorServerTitle)
    }
    try await letter.wait(for: .redaction)
    // Nothing is sent, and the screen does not say so on its way out.
    for _ in 0..<60 {
      #expect(try !letter.isShown(.processingSending))
      try await Task.sleep(for: .milliseconds(10))
    }
    try await letter.settled()
    try await HostedView.wait(for: "the sheet to go") { (try? letter.host.sheet) == nil }
    #expect(letter.model.path == [.review, .redaction])
    try await Task.sleep(for: .milliseconds(700))
    #expect(letter.model.path == [.review, .redaction])
    #expect(letter.calls.count == 1)
    // Nothing was stopped, and nothing is being sent.
    #expect(spoken.words == [Self.sending])
    // The letter can be sent.
    _ = try await press(letter)
    #expect(letter.calls.count == 2)
    letter.end()
  }

  /// Nobody presses, and nothing is sent.
  @Test func aFailureNeverSendsByItself() async throws {
    let letter = try await preview()
    try await failed(letter)
    letter.model.becameActive()
    clock.advance(by: .seconds(600))
    try await Task.sleep(for: .milliseconds(500))
    #expect(letter.calls.count == 1)
    #expect(try letter.session.step == .failed)
  }

  // MARK: The end of it

  /// The result takes its place, and nothing of it is said.
  @Test func theAnswerLeadsToTheResult() async throws {
    let letter = try await preview()
    try await press(letter).answer(.success(ModelDriver.result))
    try await letter.wait(for: .finished)
    #expect(letter.model.path == [.result])
    try await letter.settled()
    #expect(spoken.words == [Self.sending])
  }

  @Test(
    arguments: [ScanSession.Step.sending, .failed],
    [
      UIContentSizeCategory.large, .accessibilityMedium,
    ])
  func nothingStaysWhenTheLetterEnds(
    step: ScanSession.Step, textSize: UIContentSizeCategory
  ) async throws {
    let letter = try await preview(textSize: textSize)
    let call = try await press(letter)
    if step == .failed {
      call.answer(.failure(.service))
      try await isShown(Self.failure, letter)
    }
    letter.model.endSession()
    let host = try letter.host
    try await HostedView.wait(for: "the start screen") {
      host.sheet == nil && host.elements.map(\.label) == ["Start"]
    }
    #expect(letter.calls.count == 1)
    letter.end()
  }

  /// In the app itself.
  @Test func theAppShowsThisScreen() async throws {
    let letter = try await LetterOnScreen()
    try letter.session.confirmText()
    try await letter.show()
    _ = try await press(letter)
    #expect(try letter.labels == [Self.bar, Self.sending, Self.stop])
    letter.end()
  }

  // MARK: Every size

  /// The sentences that only keep room for others are at the same place, so what is seen is asked.
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func everyLineHasItsPlace(size: DynamicTypeSize, language: AppLanguage) async throws {
    for isBodySent in [false, true] {
      let part = try await HostedView(
        language: language, textSize: UIContentSizeCategory(size), on: .small
      ) {
        ScrollView {
          SendingPart(isBodySent: isBodySent, removedCount: 1, isSlow: true) {}
            .padding(.horizontal, 20)
        }
      }
      let frames = part.elements.map(\.frame)
      #expect(frames.count == 4)
      #expect(frames.allSatisfy { $0.minX >= 19.5 && $0.maxX <= 355.5 }, "\(frames)")
      for (upper, lower) in zip(frames, frames.dropFirst()) {
        #expect(upper.maxY < lower.minY, "\(upper) \(lower)")
      }
      if #available(iOS 18, *) {
        let cut = cutTexts(width: 335) {
          SendingPart(isBodySent: isBodySent, removedCount: 1, isSlow: true) {}
            .dynamicTypeSize(size).localized(by: LocalizationController(language: language))
        }
        #expect(!cut.isEmpty && !cut.contains(true))
      }
    }
  }
}
