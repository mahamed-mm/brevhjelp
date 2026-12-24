import Capture
import DocumentText
import LetterPipeline
import LetterSchema
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The scanner, the page prompt, Error Unreadable and the sender picker (screens.md 2.5, 2.11).
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct ScanFlowTests {
  private let driver: ModelDriver

  init() throws { driver = try ModelDriver() }

  private func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    LocalizationController(language: .so).text(key, arguments: arguments)
  }

  private func pages(_ count: Int) -> [CapturedPage] {
    (0..<count).map { _ in driver.page() }
  }

  /// With a letter of `count` pages that waits on the page prompt.
  private func model(pages count: Int) throws -> AppModel {
    let model = driver.readyModel()
    model.startScan()
    try #require(model.session).scanned(pages(count))
    return model
  }

  /// With a letter in which no text was found in the pages of `poor`. All of them are blurry.
  private func unreadableModel(pages count: Int = 1, poor: Set<Int> = [1]) async throws -> AppModel
  {
    var dependencies = driver.test.dependencies(recognizer: driver.recognizer)
    dependencies.quality = { _ in .blurry }
    let settings = AppSettings(defaults: driver.test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    let model = AppModel(dependencies: dependencies)
    model.launch()
    model.startScan()
    let session = try #require(model.session)
    session.scanned(pages(count))
    try await read(session, poor: poor)
    #expect(session.step == .unreadable)
    return model
  }

  private func read(_ session: ScanSession, poor: Set<Int>) async throws {
    let reading = Task { await session.read() }
    let texts = session.pages.map { poor.contains($0.number) ? "" : ModelDriver.letter }
    try await driver.recognizer.calls.next().answer(
      .success(try RecognizedDocument(texts: texts)))
    await reading.value
  }

  // MARK: The page prompt

  private func prompt(
    _ model: AppModel, choice: PageChoice = PageChoice(), onAdd: @escaping () -> Void = {}
  ) async throws -> HostedView {
    let session = try #require(model.session)
    return try await HostedView {
      Prompt(model: model, session: session, choice: choice, onAdd: onAdd)
        .environment(\.tellVoiceOver) { [notices] in notices.all.append($0) }
    }
  }

  @MainActor private final class Notices { var all: [VoiceOverNotice] = [] }
  private let notices = Notices()

  /// Follows the letter, as the scan cover does.
  private struct Prompt: View {
    let model: AppModel
    let session: ScanSession
    let choice: PageChoice
    let onAdd: () -> Void
    var body: some View {
      PagesSheet(
        prompt: PagesPrompt(model: model, session: session, choice: choice, onAdd: onAdd))
    }
  }

  private func isEnabled(_ element: HostedView.Element) -> Bool {
    !element.traits.contains(.notEnabled)
  }

  @Test func thePromptIsReadInItsOrder() async throws {
    let shown = try await prompt(model(pages: 2))
    #expect(
      shown.elements.map(\.label) == [
        text(.multipageQuestion), text(.pageactionsCancel), text(.multipageCount, 2),
        text(.pageA11yThumb, "1", "2"), text(.pageA11yThumb, "2", "2"),
        text(.multipageInstruction), text(.multipageDone), text(.multipageAdd),
        text(.multipageStartOver),
      ])
    #expect(
      shown.elements.map(\.identifier).prefix(2) == ["multipage.question", "pageactions.cancel"])
    #expect(
      shown.elements.map(\.identifier).suffix(3) == [
        "multipage.done", "multipage.add", "multipage.start_over",
      ])
    #expect(shown.elements.first?.traits.contains(.header) == true)
  }

  @Test(arguments: [6, 7, 10])
  func softCapLineAfterSixPages(count: Int) async throws {
    let shown = try await prompt(model(pages: count))
    #expect(shown.elements.contains { $0.label == text(.multipageSoftcap) } == (count > 6))
    #expect(try isEnabled(shown.element(text(.multipageDone))))
    #expect(try isEnabled(shown.element(text(.multipageAdd))))
  }

  @Test func startOverReplacesTakeAgainFromTwoPages() async throws {
    let one = try model(pages: 1)
    let first = try await prompt(one)
    #expect(!first.elements.contains { $0.label == text(.multipageStartOver) })
    try first.element(text(.multipageRetake)).activate()
    #expect(one.session?.step == .scanning)
    #expect(one.session?.pages.count == 1)
    #expect(one.counters.total(.retakes) == 1)

    let two = try model(pages: 2)
    let second = try await prompt(two)
    #expect(!second.elements.contains { $0.label == text(.multipageRetake) })
    let session = two.session
    // What Apple's scanner may have left of the pages.
    let photo = driver.test.scratch.appending(path: "photo.jpg")
    try Data("x".utf8).write(to: photo)
    try second.element(text(.multipageStartOver)).activate()
    #expect(two.session === session)
    #expect(session?.step == .scanning)
    #expect(session?.pages.isEmpty == true)
    #expect(!FileManager.default.fileExists(atPath: photo.path))

    // The sheet slides away now, and nothing is read.
    try await Task.sleep(for: .milliseconds(300))
    #expect(notices.all.isEmpty)
    #expect(!second.elements.contains { $0.label == text(.ocrReading) })
  }

  @Test func buttonsDisabledWhileReading() async throws {
    let model = try model(pages: 2)
    let shown = try await prompt(model)
    let before = try shown.element(text(.pageactionsCancel)).frame
    #expect(!shown.elements.contains { $0.label == text(.ocrReading) })
    #expect(shown.elements.allSatisfy(isEnabled))
    try shown.element(text(.multipageDone)).activate()
    let call = try await driver.recognizer.calls.next()
    try await HostedView.wait(for: "the wait") {
      shown.elements.contains { $0.label == text(.ocrReading) }
    }
    #expect(call.input.map(\.number) == [1, 2])
    let buttons = shown.elements.filter { $0.traits.contains(.button) }
    #expect(
      buttons.filter(isEnabled).map(\.label) == [text(.pageactionsCancel)])
    #expect(buttons.count == 6)
    let cancel = try shown.element(text(.pageactionsCancel))
    #expect(cancel.frame == before)

    // The reading that ends late touches nothing, also when there is a new letter.
    cancel.activate()
    #expect(model.session == nil)
    #expect(model.path == [] && !model.showsScanner)
    model.startScan()
    call.answer(.success(try RecognizedDocument(texts: [ModelDriver.letter, ""])))
    for _ in 0..<20 { await Task.yield() }
    #expect(model.session?.step == .scanning)
    #expect(model.session?.pages.isEmpty == true)
  }

  @Test func cancelBeforeReadingLeavesTheLetter() async throws {
    let model = try model(pages: 3)
    let session = try #require(model.session)
    try await prompt(model).element(text(.pageactionsCancel)).activate()
    #expect(model.session == nil)
    #expect(session.pages.isEmpty)
    #expect(model.counters.total(.unreadable) == 0)
  }

  /// A page that waits for its dialog, and one that has it but is not on the screen yet.
  @Test(
    arguments: [
      (L10nKey.multipageDone, 2), (.multipageAdd, 2), (.multipageStartOver, 2),
      (.pageactionsCancel, 2), (.multipageRetake, 1),
    ], [true, false])
  func noTapOutlivesThePrompt(button: (key: L10nKey, pages: Int), isWaiting: Bool) async throws {
    let model = try model(pages: button.pages)
    let choice = PageChoice()
    var added = 0
    let shown = try await prompt(model, choice: choice) { added += 1 }
    let control = try shown.element(text(button.key))
    choice.open(1)
    if isWaiting { choice.open(button.pages) }
    control.activate()
    #expect(choice.page == nil)
    // SwiftUI tells late that the first dialog has closed.
    choice.close(choice.dialog)
    #expect(choice.page == nil)
    #expect(added == (button.key == .multipageAdd ? 1 : 0))
    driver.answerAll()
  }

  @Test(arguments: AppLanguage.allCases)
  func theWaitIsSaidInTheAppsLanguage(language: AppLanguage) {
    let l10n = LocalizationController(language: language)
    let words = PagesSheet.readingWords(in: l10n)
    #expect(words.string == l10n.text(.ocrReading))
    #expect(words.spokenLanguages == [language.rawValue])
  }

  @Test func theWaitIsAnnouncedOnce() async throws {
    let model = try model(pages: 2)
    let shown = try await prompt(model)
    #expect(notices.all.isEmpty)
    try shown.element(text(.multipageDone)).activate()
    try await driver.recognizer.calls.arrived()
    try await HostedView.wait(for: "the wait") {
      shown.elements.contains { $0.label == text(.ocrReading) }
    }
    let words = PagesSheet.readingWords(in: LocalizationController(language: .so))
    #expect(notices.all == [.announcement(words)])
    driver.answerAll()
  }

  @MainActor @Observable final class Switch {
    var isOn = false
  }

  /// What a finger touches where nothing above it takes the tap.
  private final class Backdrop: UIView {}

  private struct BackdropView: UIViewRepresentable {
    func makeUIView(context: Context) -> Backdrop { Backdrop() }
    func updateUIView(_ view: Backdrop, context: Context) {}
  }

  /// The buttons of the prompt, in a sheet that comes when the test says so.
  private struct ButtonsInASheet: View {
    @Bindable var isShown: Switch
    let pages: Int

    var body: some View {
      Text(verbatim: "Start").sheet(isPresented: $isShown.isOn) {
        PagePromptButtons(
          pages: pages, isReading: false, onDone: {}, onAdd: {}, onStartOver: {}, onRetake: {}
        )
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BackdropView())
      }
    }
  }

  /// P198: the buttons slide in under the finger that saved the photos. The page of the real sheet
  /// scrolls, and in there UIKit gives the same view for a button and for the paper beside it, so
  /// the buttons stand on a view of the test's own here. Cancel is not among them.
  @Test(arguments: [1, 2])
  func theButtonsOfThePromptTakeNoTapAtFirst(pages: Int) async throws {
    let isShown = Switch()
    let view = try await HostedView { ButtonsInASheet(isShown: isShown, pages: pages) }
    /// Whether a finger reaches the three buttons. Empty until they are there.
    func open() -> [Bool] {
      guard view.sheet != nil else { return [] }
      return view.elements.filter { $0.traits.contains(.button) }.map(\.frame).filter {
        // The paper beside it is never anything else.
        view.touched(x: $0.minX / 2, y: $0.midY) is Backdrop
      }.map { !(view.touched(x: $0.midX, y: $0.midY) is Backdrop) }
    }

    isShown.isOn = true
    try await HostedView.wait(for: "the buttons") { open().count == 3 }
    let clock = ContinuousClock()
    let start = clock.now
    var looks: [[Bool]] = []
    while clock.now - start < .milliseconds(480) {
      looks.append(open())
      try await Task.sleep(for: .milliseconds(4))
    }
    #expect(looks.count > 3, "\(looks.count)")
    #expect(looks.allSatisfy { $0 == [false, false, false] }, "\(looks)")
    try await HostedView.wait(for: "taps") { open() == [true, true, true] }
  }

  /// P196 m3: only the number on the screen tells that a page has gone.
  @Test(arguments: [1, 2])
  func theCountIsSaidAfterARemoval(count: Int) async throws {
    let model = try model(pages: count)
    let shown = try await prompt(model)
    try shown.element(text(.pageA11yThumb, "1", String(count))).activate()
    try await HostedView.wait(for: "the dialog") {
      shown.elements.contains { $0.label == text(.pageactionsRemove) }
    }
    try await Task.sleep(for: .milliseconds(1100))
    #expect(notices.all.isEmpty)
    try shown.element(text(.pageactionsRemove)).activate()
    try await HostedView.wait(for: "the removal") { model.session?.pages.count == count - 1 }
    let words = NSAttributedString(
      string: text(.multipageCount, count - 1),
      attributes: [.accessibilitySpeechLanguage: "so"])
    // With no page left the scanner opens, and nothing is said: nothing is read either.
    try await Task.sleep(for: .milliseconds(300))
    #expect(notices.all == (count > 1 ? [.announcement(words)] : []))
  }

  // MARK: Error Unreadable

  private func card(_ model: AppModel) async throws -> HostedView {
    let session = try #require(model.session)
    return try await HostedView { UnreadableView(model: model, session: session) }
  }

  private func labels(of host: HostedView) -> [String] {
    host.elements.map(\.label).filter { $0 != "Sheet Grabber" }
  }

  private var tips: [String] { [.unreadTip1, .unreadTip2, .unreadTip3].map { text($0) } }
  private var waysOut: [String] { [.unreadRetry, .unreadCant, .unreadClose].map { text($0) } }

  @Test func fourthTipOnSecondFailure() async throws {
    let model = try await unreadableModel()
    #expect(try await labels(of: card(model)) == [text(.unreadHeading)] + tips + waysOut)
    model.retryUnreadable()
    let session = try #require(model.session)
    session.scanned(pages(1))
    try await read(session, poor: [1])
    #expect(session.failedReads == 2)
    #expect(
      try await labels(of: card(model))
        == [text(.unreadHeading)] + tips + [text(.unreadTip4)] + waysOut)
  }

  /// P79: which page it was, when there are more.
  @Test(arguments: [([1], 1, []), ([2], 2, [2]), ([1, 3], 4, [1, 3])])
  func theCardNamesThePages(poor: [Int], count: Int, named: [Int]) async throws {
    let model = try await unreadableModel(pages: count, poor: Set(poor))
    #expect(
      try await labels(of: card(model))
        == [text(.unreadHeading)] + named.map { text(.pageMarker, String($0)) } + tips + waysOut)
  }

  @Test func nobodyKnowsThePageWhenTheCameraFailed() async throws {
    let model = try model(pages: 2)
    model.session?.scannerFailed()
    #expect(try await labels(of: card(model)) == [text(.unreadHeading)] + tips + waysOut)
  }

  @Test func theCardLeadsOnAndIsLeftOnce() async throws {
    let model = try await unreadableModel()
    try await card(model).element(text(.unreadRetry)).activate()
    #expect(model.session?.step == .scanning)
    #expect(model.counters.total(.retakes) == 1)

    let other = try await unreadableModel()
    let shown = try await card(other)
    let close = try shown.element(text(.unreadClose))
    close.activate()
    close.activate()
    #expect(other.session == nil)
    #expect(other.counters.total(.unreadable) == 1)
  }

  /// The system can tell of a swipe late, and more than once.
  @Test func aLateSwipeTouchesNothing() async throws {
    // Twice.
    let model = try await unreadableModel()
    let card = WayOut()
    var letter = try #require(model.session)
    card.swipedAway(from: letter, in: model)
    #expect(model.session == nil)
    #expect(model.counters.total(.unreadable) == 1)
    model.startScan()
    let next = try #require(model.session)
    next.scannerFailed()
    card.swipedAway(from: letter, in: model)
    #expect(model.session === next && next.step == .unreadable)
    #expect(model.counters.total(.unreadable) == 1)

    // After Try again, when the same letter is on this step again.
    let second = WayOut()
    second.take(model.retryUnreadable)
    next.scannerFailed()
    second.swipedAway(from: next, in: model)
    #expect(model.session === next && next.step == .unreadable)

    // When this letter, or this step, ended without the card.
    let third = WayOut()
    model.retryUnreadable()
    third.swipedAway(from: next, in: model)
    #expect(model.session === next && next.step == .scanning)
    next.scannerFailed()
    letter = next
    model.endSession()
    #expect(model.counters.total(.unreadable) == 2)
    model.startScan()
    letter.scannerFailed()
    #expect(letter.step == .unreadable)
    third.swipedAway(from: letter, in: model)
    #expect(model.session != nil && model.session !== letter)
    #expect(model.counters.total(.unreadable) == 2)
  }

  @Test func theWebsiteTapIsCounted() async throws {
    let model = try await unreadableModel()
    let session = try #require(model.session)
    let shown = try await HostedView {
      UnreadableView(model: model, session: session)
        .environment(\.officialPage) { _ in AnyView(Color.clear) }
    }
    try shown.element(text(.unreadCant)).activate()
    try await HostedView.wait(for: "the picker") {
      shown.elements.contains { $0.label == text(.pickerNav) }
    }
    try shown.element(text(.pickerNav)).activate()
    let link = text(.linkRow, DomainKey.navNo.rawValue)
    try await HostedView.wait(for: "NAV") { shown.elements.contains { $0.label == link } }
    #expect(model.counters.total(.contactTaps) == 0)
    try shown.element(link).activate()
    #expect(model.counters.total(.contactTaps) == 1)
  }

  /// The press comes while the picker that was swiped away is still on its way out.
  @Test func thePickerOpensAgainRightAfterASwipe() async throws {
    let shown = try await card(unreadableModel())
    let button = try shown.element(text(.unreadCant))
    func isUp() -> Bool {
      shown.sheet?.isBeingPresented == false && shown.sheet?.isBeingDismissed == false
        && shown.elements.contains { $0.label == text(.pickerNav) }
    }
    button.activate()
    button.activate()
    try await HostedView.wait(for: "the picker", until: isUp)
    #expect(try shown.element(text(.pickerHeading)).escape())
    try await Task.sleep(for: .milliseconds(100))
    button.activate()
    try await Task.sleep(for: .milliseconds(1200))
    try await HostedView.wait(for: "the picker again", until: isUp)
    try #require(shown.elements.first { $0.identifier == L10nKey.sheetClose.rawValue }).activate()
    try await HostedView.wait(for: "its end") { shown.sheet == nil }
    try await Task.sleep(for: .milliseconds(1200))
    #expect(shown.sheet == nil)
  }

  @MainActor @Observable fileprivate final class Arrival {
    var hasCome = false
  }

  // MARK: The sender picker

  private typealias Sender = SenderPage.Sender

  @MainActor private final class Taps {
    var contacts = 0
    var closes = 0
    var opened: [DomainKey] = []
  }

  private func picker(_ taps: Taps) async throws -> HostedView {
    try await HostedView {
      SenderPickerView(onContact: { taps.contacts += 1 }, onClose: { taps.closes += 1 })
        .environment(\.officialPage) { domain in
          AnyView(Color.clear.onAppear { taps.opened.append(domain) })
        }
        .environment(\.tellVoiceOver) { [notices] in notices.all.append($0) }
    }
  }

  /// The picker as the sheet it is.
  private func pickerSheet(textSize: UIContentSizeCategory) async throws -> HostedView {
    let shown = try await HostedView(textSize: textSize) {
      Color.clear.sheet(isPresented: .constant(true)) {
        SenderPickerView(onContact: {}, onClose: {})
      }
    }
    try await settled(shown)
    return shown
  }

  /// Until the sheet has stopped moving and growing.
  private func settled(_ host: HostedView) async throws {
    var (last, since) = ("", ContinuousClock.now)
    try await HostedView.wait(for: "a sheet at rest") {
      let current = "\(host.elements.map { "\($0.label) \($0.frame)" }) \(sheetFrame(host))"
      if current != last { (last, since) = (current, .now) }
      return host.sheet?.isBeingPresented == false && since.duration(to: .now) > .milliseconds(300)
    }
  }

  private func sheetFrame(_ host: HostedView) -> CGRect {
    host.sheet.map { $0.view.convert($0.view.bounds, to: nil) } ?? .null
  }

  private func scrollView(_ host: HostedView) throws -> UIScrollView {
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    return try #require(host.sheet?.view.flatMap(find))
  }

  /// The list, and then the short page of one sender: each has the room it needs and no more.
  @Test func theSheetIsAsHighAsItsContent() async throws {
    let shown = try await pickerSheet(textSize: .large)
    func spare() throws -> CGFloat {
      let page = try scrollView(shown)
      let insets = page.adjustedContentInset
      return page.bounds.height - insets.top - insets.bottom - page.contentSize.height
    }
    let list = sheetFrame(shown).height
    #expect(try abs(spare()) < 1)
    try shown.element(text(.pickerNav)).activate()
    try await settled(shown)
    #expect(try abs(spare()) < 1)
    #expect(sheetFrame(shown).height < list - 100)
  }

  /// A row at the end of a long list leads to the start of the sender's page, and Back to the
  /// start of the list.
  @Test func eachPageOfThePickerStartsAtItsTitle() async throws {
    let shown = try await pickerSheet(textSize: .accessibilityExtraExtraExtraLarge)
    let page = try scrollView(shown)
    let start = page.contentOffset.y
    for (row, title) in [
      (L10nKey.pickerBank, L10nKey.pickerBank), (.pickerBack, .pickerHeading),
    ] {
      try shown.scrollSheet(toEnd: true)
      #expect(page.contentOffset.y > start + 100)
      try #require(shown.elements.first { $0.identifier == row.rawValue }).activate()
      try await HostedView.wait(for: title.rawValue) {
        shown.elements.contains { $0.traits.contains(.header) && $0.label == text(title) }
      }
      try await settled(shown)
      #expect(abs(page.contentOffset.y - start) < 1)
    }
  }

  private struct BarePicker: View {
    @State private var picked: SenderPage.Sender?

    var body: some View {
      SenderPage(picked: $picked, onContact: {}, onClose: {})
        .frame(maxHeight: .infinity, alignment: .top)
    }
  }

  @Test func voiceOverIsToldOfEachPageOfThePicker() async throws {
    let shown = try await picker(Taps())
    #expect(notices.all.isEmpty)
    try shown.element(text(.pickerBank)).activate()
    try await shows(shown, .pickerBank)
    #expect(notices.all == [.screenChanged])
    try shown.element(text(.pickerBack)).activate()
    try await shows(shown, .pickerHeading)
    #expect(notices.all == [.screenChanged, .screenChanged])
  }

  private func shows(_ host: HostedView, _ key: L10nKey) async throws {
    try await HostedView.wait(for: key.rawValue) {
      host.elements.first?.label == text(key)
    }
  }

  @Test func theListHasTheSendersInTheirOrder() async throws {
    let taps = Taps()
    let shown = try await picker(taps)
    #expect(
      shown.elements.map(\.identifier) == [
        "picker.heading", "sheet.close", "picker.hint", "picker.nav", "picker.skatt",
        "picker.udi", "picker.helfo", "picker.kommune", "picker.bank", "picker.unknown",
      ])
    #expect(
      shown.elements.dropFirst(3).map { $0.spokenLanguages.map { $0.prefix(2) } }
        == [["nb"], ["nb"], ["nb"], ["nb"], ["so"], ["so"], ["so"]])
    #expect(shown.elements.dropFirst(3).allSatisfy { $0.frame.height >= 56 })
    try shown.element(text(.sheetClose)).activate()
    #expect(taps.closes == 1)
  }

  /// R5: our list has no phone numbers yet, so there is no call and no sentence about one.
  @Test(arguments: [
    (SenderPage.Sender.nav, DomainKey.navNo), (.skatteetaten, .skatteetatenNo), (.udi, .udiNo),
    (.helfo, .helfoNo),
  ])
  func pickerContact(sender: SenderPage.Sender, domain: DomainKey) async throws {
    #expect(SenderKey.allCases.allSatisfy { Allowlist.mainPhone(for: $0) == nil })
    let taps = Taps()
    let shown = try await picker(taps)
    try shown.element(text(sender.name)).activate()
    let link = text(.linkRow, domain.rawValue)
    try await HostedView.wait(for: "\(sender)") { shown.elements.contains { $0.label == link } }
    #expect(
      shown.elements.map(\.label) == [
        text(sender.name), text(.sheetClose), link, text(.pickerBack),
      ])
    // The name is Norwegian here too, and Close is not.
    #expect(
      shown.elements.prefix(2).map { $0.spokenLanguages.map { $0.prefix(2) } } == [["nb"], ["so"]])
    // The one filled button of the page.
    let frame = try shown.element(link).frame
    #expect(shown.pixel(x: frame.minX + 20, y: frame.minY + 6) == hex(.primary))
    try shown.element(link).activate()
    #expect(taps.contacts == 1)
    try await HostedView.wait(for: "the page") { !taps.opened.isEmpty }
    #expect(taps.opened == [domain])
    #expect(taps.closes == 0)
  }

  private func hex(_ token: ColorToken) -> [UInt8] {
    var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
    UIColor(named: token.rawValue)!
      .resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
      .getRed(&red, green: &green, blue: &blue, alpha: nil)
    return [red, green, blue, 1].map { UInt8(($0 * 255).rounded()) }
  }

  @Test(arguments: [SenderPage.Sender.kommune, .bank, .unknown])
  func pickerFallback(sender: SenderPage.Sender) async throws {
    let shown = try await picker(Taps())
    try shown.element(text(sender.name)).activate()
    try await HostedView.wait(for: "\(sender)") {
      shown.elements.contains { $0.label == text(.pickerFallback) }
    }
    #expect(
      shown.elements.map(\.label) == [
        text(sender.name), text(.sheetClose), text(.pickerFallback), text(.pickerBack),
      ])
    #expect(shown.elements.first?.spokenLanguages.map { $0.prefix(2) } == ["so"])
    #expect(shown.elements.allSatisfy { !$0.traits.contains(.link) })
    try shown.element(text(.pickerBack)).activate()
    try await shows(shown, .pickerHeading)
    #expect(shown.elements.count == 10)
  }

  // MARK: Nothing is cut

  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases)
  func nothingIsCut(size: DynamicTypeSize) async throws {
    let prompt = try model(pages: 7)
    let promptSession = try #require(prompt.session)
    let unreadable = try await unreadableModel(pages: 3, poor: [1, 2, 3])
    unreadable.retryUnreadable()
    let session = try #require(unreadable.session)
    session.scanned(pages(3))
    try await read(session, poor: [1, 2, 3])
    let reading = try model(pages: 2)
    let readingSession = try #require(reading.session)
    let task = Task { await readingSession.read() }
    try await driver.recognizer.calls.arrived()
    for width in [CGFloat(335), 362] {
      let parts: [(String, AnyView)] = [
        ("pages", AnyView(PagesPrompt(model: prompt, session: promptSession) {})),
        ("reading", AnyView(PagesPrompt(model: reading, session: readingSession) {})),
        ("list", page(nil)), ("contact", page(.skatteetaten)), ("fallback", page(.bank)),
        (
          "unreadable",
          AnyView(
            UnreadableView(model: unreadable, session: session)
              .card(LocalizationController(language: .so)).parts)
        ),
      ]
      for (name, part) in parts {
        let cut = try cutTexts(height: nil, textSize: size) { part.frame(width: width) }
        #expect(!cut.isEmpty && !cut.contains(true), "\(name) at \(width)")
      }
    }
    driver.answerAll()
    await task.value
  }

  private func page(_ sender: SenderPage.Sender?) -> AnyView {
    AnyView(SenderPage(picked: .constant(sender), onContact: {}, onClose: {}))
  }
}

extension HostedView {
  /// Whether a finger in the middle of `place` reaches what is in the page of `sheet`. Where that is
  /// locked, the system gives the scroll view or what is around it.
  func reachesPage(_ sheet: UIViewController?, at place: CGRect) -> Bool {
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    guard let page = sheet?.view.flatMap(find),
      let view = touched(x: place.midX, y: place.midY)
    else { return false }
    return view !== page && view.isDescendant(of: page)
  }
}

extension RecognizedDocument {
  /// One page for each text.
  init(texts: [String]) throws {
    try self.init(
      pages: texts.enumerated().map { index, text in
        RecognizedPage(
          number: index + 1,
          lines: text.split(separator: "\n").map {
            TextLine(string: String($0), boundingBox: .zero, confidence: 1)
          })
      })
  }
}
