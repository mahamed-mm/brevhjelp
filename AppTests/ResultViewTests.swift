import Capture
import Foundation
import LetterPipeline
import LetterSchema
import Recognition
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The result screen (2.9), and what it tells the model.
@MainActor @Suite(.serialized, .timeLimit(.minutes(2)))
struct ResultViewTests {
  /// High enough for all of a result.
  private static let tall = HostedView.Screen(
    size: CGSize(width: 402, height: 6000), top: 62, bottom: 34)
  /// The same at every text size.
  private static let tallest = HostedView.Screen(
    size: CGSize(width: 402, height: 24_000), top: 62, bottom: 34)

  private let driver: ModelDriver

  init() throws { driver = try ModelDriver() }

  /// A result as `ResultPage` shows it, with a language of its own.
  private struct Page: View {
    var explanation = RunningExample.explanation
    @State var language: AppLanguage
    var savedOn: Date?
    var question = ResultPage.Question.hidden
    var lastButton = ResultPage.LastButton.keep {}
    var isNothingSaved = false
    var onDone: () -> Void = {}

    var body: some View {
      ResultPage(
        explanation: explanation, letterText: RunningExample.letter, savedOn: savedOn,
        language: $language, question: question, lastButton: lastButton,
        isNothingSaved: isNothingSaved,
        isAISheetDue: false,
        onAISheetClosed: {}, onLetterText: {}, onAnswer: { _ in }, onDone: onDone)
    }
  }

  private func labels(_ view: HostedView) -> [String] { view.elements.map(\.label) }

  private func languages(_ element: HostedView.Element) -> [String] {
    element.spokenLanguages.map { String($0.prefix(2)) }
  }

  /// The last of what is read before the letter's own text, which ends the page.
  private func lastBeforeTheLetter(_ read: [String], _ count: Int) -> [String] {
    Array(read.prefix { $0 != "Letter text, as we read it" }.suffix(count))
  }

  // MARK: What is read, in its order

  @Test func theBlocksAreReadInTheirOrder() async throws {
    let page = Page(
      explanation: RunningExample.explanation, language: .en, question: .asked,
      isNothingSaved: true)
    let view = try await HostedView(language: .en, on: Self.tall) { page }
    let explanation = RunningExample.explanation
    let read = labels(view)
    let summary = explanation.summaryEn.components(separatedBy: "\n\n")
    let quote = "Klagefristen er 6 uker fra datoen på dette brevet."
    let nothingSaved = LocalizationController(language: .en).text(.settingsHistoryOffLine)
    let expected =
      [
        "Made by AI. It can be wrong. Compare it with the letter text below.", "Letter text",
        "Language of the explanation", "Soomaali", "Norsk", "English",
        "From NAV. This is a decision (vedtak).", "Explanation, made by AI",
      ] + summary + [
        "Deadline, 23 January 2027. From the letter: \(quote) The letter's date: Dato: 12.12.2026",
        "What the letter says",
      ]
      + explanation.whatToDo.map { "\($0.textEn) From the letter: \($0.sourceQuote)" } + [
        "Contact NAV", "Call 12 34 56 78",
        "From the letter: Har du spørsmål, kan du ringe oss på 12 34 56 78.", "Open nav.no",
        "Did this help you understand the letter?", "Yes", "Partly", "No", "Not now",
        nothingSaved, "Done", "Keep this letter", "Letter text, as we read it",
      ]
    #expect(Array(read.prefix(expected.count)) == expected)
    // All of the letter comes next, and it ends the page (P206).
    let letter = RunningExample.letter.replacing("[ID number removed]", with: "ID number removed")
    #expect(Array(read.dropFirst(expected.count)) == letter.components(separatedBy: "\n\n"))
    #expect(view.elements.first?.traits.contains(.button) == true)
  }

  /// What is seen and what is read have one order. Only at the accessibility sizes the deadline
  /// stands before the explanation (P191).
  @Test(
    arguments: [
      UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityMedium,
      .accessibilityExtraExtraExtraLarge,
    ], [false, true])
  func theBlocksStandInTheOrderTheyAreRead(
    textSize: UIContentSizeCategory, isSaved: Bool
  ) async throws {
    let page = Page(
      language: .so, savedOn: isSaved ? .now : nil, question: isSaved ? .hidden : .asked,
      lastButton: isSaved ? .delete({}) : .keep({}), isNothingSaved: !isSaved)
    let view = try await HostedView(textSize: textSize, on: Self.tallest) { page }
    var blocks: [L10nKey] = [.resultDisclosure, .originalPill]
    blocks +=
      textSize.isAccessibilityCategory
      ? [.deadlineLabel, .resultSummaryLabel] : [.resultSummaryLabel, .deadlineLabel]
    blocks += [.resultAsksLabel, .contactLabel, .contactCall, .linkRow]
    blocks +=
      isSaved
      ? [.resultDone, .resultDelete]
      : [.feedbackQuestion, .settingsHistoryOffLine, .resultDone, .resultKeep]
    blocks.append(.originalHeading)
    let shown = view.elements.filter { element in
      blocks.contains { $0.rawValue == element.identifier }
    }
    #expect(shown.map(\.identifier) == blocks.map(\.rawValue))
    let tops = shown.map(\.frame.minY)
    #expect(zip(tops, tops.dropFirst()).allSatisfy { $0 < $1 }, "\(tops)")
  }

  @Test func onlyWhatIsThereIsShown() async throws {
    let page = Page(
      explanation: RunningExample.with {
        $0.officialLink = OfficialLink(domain: nil, url: nil)
        $0.contact = Contact(phone: nil, email: nil, sourceQuote: nil)
        $0.whatToDo = []
        $0.deadlineSourceQuote = nil
      }, language: .en, savedOn: Date(timeIntervalSince1970: 1_797_163_200),
      lastButton: .delete {})
    let read = labels(try await HostedView(language: .en, on: Self.tall) { page })
    #expect(read[1] == "Saved on 13 December 2026")
    #expect(read[2] == "Letter text")
    #expect(!read.contains { $0.hasPrefix("Open ") || $0.hasPrefix("Call ") })
    #expect(!read.contains { $0.contains("23 January 2027") })
    #expect(read.contains("We found no request in this letter."))
    #expect(
      read.contains("Deadline. We did not find a deadline in this letter. Check the letter."))
    #expect(!read.contains("Did this help you understand the letter?"))
    #expect(lastBeforeTheLetter(read, 2) == ["Done", "Delete this"])
  }

  /// P207: at every text size, on a sure result and on the other one.
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func theParagraphsStand24PtApart(textSize: UIContentSizeCategory) async throws {
    let explanation = RunningExample.explanation
    let l10n = LocalizationController(language: .en)
    let unsure = LowConfidenceContent.make(
      LetterResult(alreadyGuarded: RunningExample.with { $0.deadline = nil }),
      explanationLanguage: .en, l10n: l10n)
    let pages: [AnyView] = [
      AnyView(Page(explanation: explanation, language: .en)),
      AnyView(
        LowConfidencePage(
          content: unsure, letterText: "NAV", language: .constant(.en), isAISheetDue: false,
          onAISheetClosed: {}, onLetterText: {}, onContact: {}, onScanAgain: {}, onDone: {})),
    ]
    let paragraphs = explanation.summaryEn.components(separatedBy: "\n\n")
    try #require(paragraphs.count == 3)
    for page in pages {
      let view = try await HostedView(language: .en, textSize: textSize, on: Self.tallest) { page }
      let frames = try paragraphs.map { try view.element($0).frame }
      for (upper, lower) in zip(frames, frames.dropFirst()) {
        #expect(abs(lower.minY - upper.maxY - 24) < 0.5, "\(frames)")
      }
    }
  }

  /// P149: the number stays, because the letter has it.
  @Test func anUnprovenSenderHasNoWebsite() async throws {
    let page = Page(
      explanation: RunningExample.with {
        $0.confidence = .medium
        $0.senderSourceQuote = nil
        $0.uncertainFields = [.sender]
      }, language: .en)
    let read = labels(try await HostedView(language: .en, on: Self.tall) { page })
    #expect(read.contains("Call 12 34 56 78"))
    // P158: the name is not shown either.
    #expect(read.contains("Letter type: a decision (vedtak)"))
    #expect(read.contains("From: Not found"))
    #expect(!read.contains { $0.contains("From: NAV") || $0.hasPrefix("Contact ") })
    #expect(!read.contains { $0.hasPrefix("Open ") })
  }

  /// P158: nowhere in what is read or drawn. With its sentence the same name is in both, which
  /// shows that the two can find it, and its mark stays with it.
  @Test(arguments: AppLanguage.allCases)
  func anUnprovenNameIsNowhereOnTheScreen(language: AppLanguage) async throws {
    let l10n = LocalizationController(language: language)
    let canary = "CANARY-7Q4Z-NOT-LETTER"
    let screen = HostedView.Screen(size: CGSize(width: 402, height: 2600), top: 62, bottom: 34)
    for isProven in [false, true] {
      let page = Page(
        explanation: RunningExample.with {
          $0.sender = canary
          if !isProven { $0.senderSourceQuote = nil }
          $0.uncertainFields = [.sender]
          $0.confidence = .medium
        }, language: language)
      let view = try await HostedView(language: language, on: screen) { page }
      let picture = try #require(UIImage(data: view.picture)?.cgImage)
      let drawn = try await TextRecognizer().recognize([CapturedPage(number: 1, image: picture)])
        .joinedText
      let read = labels(view)
      #expect(read.contains { $0.contains(canary) } == isProven, "\(read)")
      #expect(drawn.contains("CANARY") == isProven, "\(drawn)")
      #expect(read.contains(l10n.text(.contactLabel, canary)) == isProven)
      #expect(
        read.contains {
          $0.contains(canary) && $0.contains(l10n.text(ConfidenceBadge.Kind.checkThis.key))
        } == isProven)
    }
  }

  /// The words of the AI in the language of the explanation, a word or a sentence of the letter in
  /// Norwegian, and the rest in the app's language.
  @Test func eachPartIsSpokenInItsLanguage() async throws {
    let page = Page(explanation: RunningExample.mediumExplanation, language: .en)
    let view = try await HostedView(language: .so, on: Self.tall) { page }
    let explanation = RunningExample.mediumExplanation
    func element(_ start: String) throws -> HostedView.Element {
      try #require(view.elements.first { $0.label.hasPrefix(start) }, "\(labels(view))")
    }
    #expect(try languages(element("This letter is from NAV.")) == ["en"])
    let item = try element(explanation.whatToDo[1].textEn)
    #expect(languages(item) == ["en", "so", "nb"])
    #expect(
      item.label
        == "\(explanation.whatToDo[1].textEn) Hubi tan. Warqadda waxaa ku qoran: "
        + explanation.whatToDo[1].sourceQuote)
    let type = try element("Nooca warqadda: go'aan (vedtak)")
    #expect(type.label == "Nooca warqadda: go'aan (vedtak). Hubi tan")
    #expect(languages(type) == ["so", "nb", "so"])
    #expect(try element("Ka yimid").label == "Ka yimid: NAV. Hubi tan")

    let sure = try await HostedView(language: .so, on: Self.tall) { Page(language: .so) }
    let line = try sure.element("Waxaa soo diray NAV. Tani waa go'aan (vedtak).")
    #expect(languages(line) == ["so", "nb", "so"])
  }

  @Test func controlsAndHeadingsHaveTheirKeys() async throws {
    let page = Page(explanation: RunningExample.explanation, language: .so, question: .asked)
    let view = try await HostedView(on: Self.tall) { page }
    let named = view.elements.filter {
      $0.traits.contains(.button) || $0.traits.contains(.link) || $0.traits.contains(.header)
    }
    #expect(
      named.map(\.identifier) == [
        "result.disclosure", "original.pill", "result.lang.so", "result.lang.nb", "result.lang.en",
        "result.summary_label", "deadline.label", "result.asks.label", "contact.label",
        "contact.call", "link.row", "feedback.question", "feedback.yes", "feedback.partly",
        "feedback.no", "feedback.skip", "result.done", "result.keep", "original.heading",
      ])
    // Nothing of the letter is in one.
    let names = view.elements.compactMap(\.identifier).filter { !$0.isEmpty }
    #expect(names.allSatisfy { L10nKey(rawValue: $0) != nil }, "\(names)")
  }

  @Test func thanksTakeThePlaceOfTheQuestion() async throws {
    let page = Page(explanation: RunningExample.explanation, language: .en, question: .thanked)
    let read = labels(try await HostedView(language: .en, on: Self.tall) { page })
    #expect(lastBeforeTheLetter(read, 3) == ["Thank you.", "Done", "Keep this letter"])
    #expect(!read.contains("Did this help you understand the letter?"))
  }

  /// The two buttons call what they are given, and nothing else.
  @Test func theLastButtonsCallTheirClosures() async throws {
    var calls: [String] = []
    for lastButton in [
      ResultPage.LastButton.keep { calls.append("keep") }, .delete { calls.append("delete") },
    ] {
      let page = Page(
        explanation: RunningExample.explanation, language: .en, lastButton: lastButton,
        onDone: { calls.append("done") })
      let view = try await HostedView(language: .en, on: Self.tall) { page }
      let keys: [L10nKey] = [.resultDone, .resultKeep, .resultDelete]
      for button in view.elements where keys.contains(where: { $0.rawValue == button.identifier }) {
        button.activate()
      }
    }
    #expect(calls == ["done", "keep", "done", "delete"])
  }

  /// VoiceOver reads an item as one label, so only the picture tells that its proof and its
  /// warning are there for the eye too, under each of the items.
  @Test(arguments: [[false, false, false], [true, true, true], [false, true, true]])
  func theProofAndTheWarningOfEachItemAreDrawn(areUncertain: [Bool]) async throws {
    let asked = RunningExample.explanation.whatToDo
    try #require(asked.count == areUncertain.count)
    let items = zip(asked, areUncertain).map {
      ResultContent.Item(text: $0.textEn, quote: $0.sourceQuote, isUncertain: $1)
    }
    let screen = HostedView.Screen(size: CGSize(width: 402, height: 1400), top: 62, bottom: 34)
    let view = try await HostedView(language: .en, on: screen) {
      LetterItemsCard(items: items, language: .en)
    }
    let picture = try #require(UIImage(data: view.picture)?.cgImage)
    let read = try await TextRecognizer().recognize([CapturedPage(number: 1, image: picture)])
      .joinedText
    // Each item begins with these words, and the card's header with others.
    let drawn = read.components(separatedBy: "The letter says").dropFirst()
    try #require(drawn.count == items.count, "\(read)")
    let warning = LocalizationController(language: .en).text(.badgeCheckThis)
    for (item, drawn) in zip(items, drawn) {
      let words = item.quote.split(separator: " ")
      #expect(words.count > 5)
      #expect(words.filter { !drawn.contains($0) } == [], "\(read)")
      #expect(drawn.contains(warning) == item.isUncertain, "\(read)")
    }
  }

  // MARK: The letter in work

  /// With a result of `explanation`, on a phone where the AI sheet has been closed once.
  private func finishedModel(
    _ explanation: LetterExplanation = RunningExample.explanation, aiSheetSeen: Bool = true
  ) async throws -> AppModel {
    let model = driver.readyModel()
    model.settings.aiSheetSeen = aiSheetSeen
    try await bringResult(of: explanation, to: model)
    return model
  }

  private func bringResult(of explanation: LetterExplanation, to model: AppModel) async throws {
    model.startScan()
    try await driver.advance(model, to: .redaction)
    try await driver.send(model, answer: .success(LetterResult(alreadyGuarded: explanation)))
    #expect(model.path == [.result])
  }

  /// Until its result is on the way in, at the pace of a user, who sees each screen before the
  /// next tap.
  private func sendALetter(in app: ShownApp) async throws {
    app.model.startScan()
    try await app.settled()
    try await driver.advance(app.model, to: .review)
    try await app.settled()
    app.model.session?.confirmText()
    try await app.settled()
    try await driver.send(
      app.model, answer: .success(LetterResult(alreadyGuarded: RunningExample.explanation)))
    #expect(app.model.path == [.result])
  }

  private func element(_ key: L10nKey, in view: HostedView) throws -> HostedView.Element {
    try #require(
      view.elements.first { $0.identifier == key.rawValue },
      "\(key.rawValue): \(view.elements.map(\.identifier))")
  }

  /// Guardrail 4: the letter itself stands under what is said about it, all of it. Nobody has to
  /// pass it to get to Done.
  @Test func theLetterStandsUnderItsExplanation() async throws {
    let model = try await finishedModel()
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    let elements = view.elements
    let heading = try #require(
      elements.firstIndex { $0.identifier == L10nKey.originalHeading.rawValue })
    let done = try #require(elements.firstIndex { $0.identifier == L10nKey.resultDone.rawValue })
    #expect(done < heading)
    let panel = elements[heading...].map(\.label).joined(separator: "\n")
    let lines = ModelDriver.letter.components(separatedBy: "\n")
    #expect(lines.count == 4)
    #expect(lines.filter { !panel.contains($0) } == [], "\(panel)")
  }

  /// "Keep this letter" while nothing is saved, "Delete this" while this letter is. What they do is
  /// in `FreshResultTests`.
  @Test(arguments: [false, true])
  func theLastButtonFollowsTheSavedCopy(savesLetters: Bool) async throws {
    AppSettings(defaults: driver.test.defaults).historyEnabled = savesLetters
    let model = try await finishedModel()
    await model.saving?.value
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    let (shown, absent): (L10nKey, L10nKey) =
      savesLetters ? (.resultDelete, .resultKeep) : (.resultKeep, .resultDelete)
    #expect(!view.elements.contains { $0.identifier == absent.rawValue })
    _ = try element(shown, in: view)
  }

  /// A test can end before the screen it has opened comes, and the screen asks for the time.
  @Test func theScreenMayComeAfterItsTest() async throws {
    var owner: ModelDriver? = try ModelDriver()
    let suite = try #require(owner).test.suite
    defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
    let model = try await #require(owner).model(in: .finished)
    weak let test = owner?.test
    owner = nil
    #expect(test == nil)
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    try await HostedView.wait(for: "the question") {
      labels(view).contains(questionLabels[0])
    }
  }

  /// It starts at the app's language with each letter, and the choice is kept nowhere.
  @Test func theExplanationStartsInTheAppsLanguage() async throws {
    let explanation = RunningExample.explanation
    let model = try await finishedModel()
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    #expect(labels(view).contains(explanation.summarySo.components(separatedBy: "\n\n")[0]))
    let before = labels(view)

    try element(.resultLangNb, in: view).activate()
    let first = explanation.summaryNbEasy.components(separatedBy: "\n\n")[0]
    try await HostedView.wait(for: "the Norwegian text") { labels(view).contains(first) }
    #expect(try element(.resultLangNb, in: view).traits.contains(.selected))
    #expect(model.counters.total(.switchedToNb) == 1)
    #expect(model.settings.language == .so)
    #expect(model.l10n.language == .so)
    // The summary and the claims, and nothing else.
    let changed = zip(before, labels(view)).filter { $0 != $1 }.count
    #expect(before.count == labels(view).count)
    #expect(changed == 3 + explanation.whatToDo.count)

    model.endSession()
    try await bringResult(of: explanation, to: model)
    let next = try await HostedView(on: Self.tall) { ResultView(model: model) }
    #expect(try element(.resultLangSo, in: next).traits.contains(.selected))
    #expect(labels(next) == before.filter { !questionLabels.contains($0) })
  }

  private var questionLabels: [String] {
    let l10n = LocalizationController(language: .so)
    return [.feedbackQuestion, .feedbackYes, .feedbackPartly, .feedbackNo, .feedbackSkip].map {
      l10n.text($0)
    }
  }

  private func isTextShown(in view: HostedView) -> Bool {
    view.sheet?.isBeingPresented == false
      && view.elements.contains { $0.identifier == L10nKey.fulltextHeading.rawValue }
  }

  @Test func thePillOpensTheLettersText() async throws {
    let model = try await finishedModel()
    let view = try await HostedView { ResultView(model: model) }
    #expect(model.counters.total(.letterTextViewed) == 0)
    for _ in 1...2 {
      try element(.originalPill, in: view).activate()
      try await HostedView.wait(for: "the letter's text") { isTextShown(in: view) }
      // Once for a letter, however often it is opened.
      #expect(model.counters.total(.letterTextViewed) == 1)
      try element(.fulltextClose, in: view).activate()
      try await HostedView.wait(for: "its end") { view.sheet == nil }
    }
    #expect(model.session != nil)
  }

  /// The result over the start screen, which it leaves when its letter ends.
  private struct Stack: View {
    @Bindable var model: AppModel

    var body: some View {
      NavigationStack(path: $model.path) {
        Text(verbatim: "Start").navigationDestination(for: Route.self) { _ in
          ResultView(model: model)
        }
      }
    }
  }

  /// Whether anything is on the screen in the sheet, on its way too.
  private func isDrawn(on sheet: UIViewController) throws -> Bool {
    let view = try #require(sheet.view)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    // Without the round corners and the edge that the system draws.
    let paper = view.bounds.insetBy(dx: 20, dy: 40).integral
    let image = UIGraphicsImageRenderer(bounds: paper, format: format).image { _ in
      // After the updates, it would keep UIKit from ever ending the slide.
      view.drawHierarchy(in: view.bounds, afterScreenUpdates: false)
    }
    // Blank paper has one colour, so a handful of different bytes.
    return Set(try #require(image.cgImage?.dataProvider?.data as Data?)).count > 16
  }

  /// The letter can end while its text is open. Its screen and the sheet still slide away.
  @Test func nothingOfTheLetterStaysInItsSheet() async throws {
    let model = try await finishedModel()
    #expect(model.path == [.result])
    let view = try await HostedView { Stack(model: model) }
    try element(.originalPill, in: view).activate()
    try await HostedView.wait(for: "the letter's text") { isTextShown(in: view) }
    let lines = ModelDriver.letter.components(separatedBy: "\n").filter(\.hasWords)
    func isRead() -> Bool {
      labels(view).contains { label in lines.contains { label.contains($0) } }
    }
    #expect(isRead())
    #expect(try isDrawn(on: #require(view.sheet)))

    model.endSession()
    let start = ContinuousClock.now
    // In one turn of the main queue, and not when the sheet has slid away.
    try await Task.sleep(for: .milliseconds(1))
    var (read, drawn) = ([Bool](), [Bool]())
    while let sheet = view.sheet, ContinuousClock.now < start + .seconds(10) {
      read.append(isRead())
      // The screen itself is some frames late, more on a busy Mac.
      if ContinuousClock.now > start + .milliseconds(120) { drawn.append(try isDrawn(on: sheet)) }
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(view.sheet == nil)
    #expect(!read.isEmpty && !drawn.isEmpty)
    #expect(!read.contains(true), "\(read.count { $0 }) of \(read.count)")
    #expect(!drawn.contains(true), "\(drawn.count { $0 }) of \(drawn.count)")
    try await HostedView.wait(for: "the start screen") { labels(view) == ["Start"] }
  }

  @Test func doneEndsTheLetter() async throws {
    let model = try await finishedModel()
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    try element(.resultDone, in: view).activate()
    #expect(model.session == nil)
    #expect(model.path == [])
  }

  /// The model lets go of the letter at once, and the screen still slides out for half a second.
  @Test func nothingOfTheLetterIsLeftWhileTheScreenSlidesOut() async throws {
    let model = try await finishedModel()
    let view = try await HostedView(on: Self.tall) {
      VStack {
        ResultView(model: model)
        Text(verbatim: "under it")
      }
    }
    #expect(view.elements.count > 10)
    model.endSession()
    try await HostedView.wait(for: "the empty screen") { labels(view) == ["under it"] }

    // And in the app, with the system's own slide.
    let app = try ShownApp(driver.readyModel())
    app.model.settings.aiSheetSeen = true
    try await sendALetter(in: app)
    try await app.settled()
    app.model.endSession()
    #expect(app.model.session == nil)
    try await HostedView.wait(for: "the slide") { app.isMoving }
    try await app.settled()
  }

  /// An answer the app is unsure of never looks like a sure one, whoever opens this screen.
  @Test(arguments: [ResultVariant.lowConfidenceA, .lowConfidenceB])
  func anUnsureAnswerIsNotShownHere(variant: ResultVariant) async throws {
    let model = try await finishedModel(
      RunningExample.with {
        if variant == .lowConfidenceA { $0.confidence = .low } else { $0.deadline = nil }
      }, aiSheetSeen: false)
    #expect(model.session?.result?.variant == variant)
    let view = try await HostedView(on: Self.tall) {
      VStack {
        ResultView(model: model)
        Text(verbatim: "under it")
      }
    }
    #expect(labels(view) == ["under it"])
    #expect(view.sheet == nil)
    #expect(model.counters.shouldAskUnderstanding)
  }

  // MARK: The question

  @Test func theQuestionComesOnceAWeek() async throws {
    let model = try await finishedModel()
    #expect(model.counters.shouldAskUnderstanding)
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    try await HostedView.wait(for: "the question") {
      labels(view).contains(questionLabels[0])
    }
    #expect(!model.counters.shouldAskUnderstanding)
    try element(.feedbackPartly, in: view).activate()
    let thanks = LocalizationController(language: .so).text(.feedbackThanks)
    try await HostedView.wait(for: "the thanks") { labels(view).contains(thanks) }
    #expect(!labels(view).contains(questionLabels[0]))
    #expect(model.counters.total(.understoodPartly) == 1)

    model.endSession()
    try await bringResult(of: RunningExample.explanation, to: model)
    let next = try await HostedView(on: Self.tall) { ResultView(model: model) }
    #expect(!labels(next).contains(questionLabels[0]))
    #expect(!labels(next).contains(thanks))
  }

  /// "Not now" is no answer: no thanks, and no count.
  @Test func notNowTakesTheQuestionAway() async throws {
    let model = try await finishedModel()
    let view = try await HostedView(on: Self.tall) { ResultView(model: model) }
    try await HostedView.wait(for: "the question") {
      labels(view).contains(questionLabels[0])
    }
    try element(.feedbackSkip, in: view).activate()
    try await HostedView.wait(for: "its end") { !labels(view).contains(questionLabels[0]) }
    #expect(!labels(view).contains(LocalizationController(language: .so).text(.feedbackThanks)))
    #expect(
      [.understoodYes, .understoodPartly, .understoodNo].allSatisfy {
        model.counters.total($0) == 0
      })
    #expect(!model.counters.shouldAskUnderstanding)
  }

  // MARK: The end of a result (P197, P192)

  /// What a finger touches where nothing above it takes the tap.
  private final class Backdrop: UIView {}

  private struct BackdropView: UIViewRepresentable {
    func makeUIView(context: Context) -> Backdrop { Backdrop() }
    func updateUIView(_ view: Backdrop, context: Context) {}
  }

  @MainActor @Observable fileprivate final class Asking {
    var question = ResultPage.Question.asked
  }

  /// The question, the last buttons under it and the letter's text, as they end a result. Not in a
  /// scroll view: in one, UIKit gives the same view for a button and for the empty paper beside it.
  private struct End: View {
    let asking: Asking
    @Environment(LocalizationController.self) private var localization

    var body: some View {
      VStack(spacing: Space.blockGap) {
        switch asking.question {
        case .hidden: EmptyView()
        case .asked: UnderstandingPrompt { _ in }
        case .thanked: Text(verbatim: localization.text(.feedbackThanks))
        }
        LastButtons(
          question: asking.question, isNothingSaved: true, lastButton: .keep {}, onDone: {})
        LetterText(text: RunningExample.letter, chipLabel: "", pageLabel: { "\($0)" })
        Spacer(minLength: 0)
      }
      .padding(.horizontal, Space.screenMargin)
      .background(BackdropView())
    }
  }

  /// The buttons move up where an answer was. The second half of a double tap must not press one.
  @Test(
    arguments: AppLanguage.allCases,
    [UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityLarge])
  func aFingerWhereAnAnswerWasReachesNoButtonAtFirst(
    language: AppLanguage, textSize: UIContentSizeCategory
  ) async throws {
    for after in [ResultPage.Question.thanked, .hidden] {
      let asking = Asking()
      let view = try await HostedView(language: language, textSize: textSize, on: Self.tall) {
        End(asking: asking)
      }
      func frame(_ key: L10nKey) throws -> CGRect { try element(key, in: view).frame }
      let answers = try [L10nKey.feedbackYes, .feedbackPartly, .feedbackNo, .feedbackSkip]
        .map(frame).reduce(CGRect.null) { $0.union($1) }
      let before = try [L10nKey.resultDone, .resultKeep].map(frame)

      asking.question = after
      let clock = ContinuousClock()
      let start = clock.now
      try await HostedView.wait(for: "the buttons to move") {
        view.elements.first { $0.identifier == L10nKey.resultDone.rawValue }
          .map { $0.frame.minY < before[0].minY } == true
      }
      let buttons = try [L10nKey.resultDone, .resultKeep].map(frame)
      #expect(buttons.contains { $0.intersects(answers) }, "\(answers) \(buttons)")
      /// Whether a finger reaches each of the two.
      func open() -> [Bool] {
        buttons.map { !(view.touched(x: $0.midX, y: $0.midY) is Backdrop) }
      }
      var looks: [[Bool]] = []
      while clock.now - start < .milliseconds(480) {
        looks.append(open())
        try await Task.sleep(for: .milliseconds(4))
      }
      #expect(looks.allSatisfy { $0 == [false, false] }, "\(after): \(looks)")
      try await HostedView.wait(for: "taps") { open() == [true, true] }
    }
  }

  /// A whole result whose question is answered while it is shown.
  private struct AskingPage: View {
    let asking: Asking
    let language: AppLanguage

    var body: some View {
      Page(language: language, question: asking.question, isNothingSaved: true)
    }
  }

  private static let answers: [L10nKey] = [
    .feedbackYes, .feedbackPartly, .feedbackNo, .feedbackSkip,
  ]

  /// The page loses the question, and what is under it moves up to where the answers were. Of that
  /// only the last buttons can be pressed, and they are locked. Where they lie, where the deadline
  /// begins and where the page ends is printed for the report.
  @Test(
    arguments: AppLanguage.allCases,
    [
      UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityLarge,
      .accessibilityExtraExtraExtraLarge,
    ])
  func onlyTheLastButtonsComeWhereAnAnswerWas(
    language: AppLanguage, textSize: UIContentSizeCategory
  ) async throws {
    for after in [ResultPage.Question.thanked, .hidden] {
      let asking = Asking()
      let view = try await HostedView(language: language, textSize: textSize, on: Self.tallest) {
        AskingPage(asking: asking, language: language)
      }
      func frame(_ key: L10nKey) throws -> CGRect { try element(key, in: view).frame }
      func span(_ key: L10nKey) throws -> String {
        let frame = try frame(key)
        return "\(Int(frame.minY))-\(Int(frame.maxY))"
      }
      func measures() throws -> String {
        let end = view.elements.map(\.frame.maxY).max() ?? 0
        return try "deadline \(span(.deadlineLabel)), Done \(span(.resultDone)), "
          + "Keep \(span(.resultKeep)), end \(Int(end))"
      }
      let answers = try Self.answers.map(frame).reduce(CGRect.null) { $0.union($1) }
      let done = try frame(.resultDone)
      let name = "\(language.rawValue) \(textSize.rawValue)"
      let asked = try measures()
      print("F6 \(name) asked: answers \(Int(answers.minY))-\(Int(answers.maxY)), \(asked)")

      asking.question = after
      try await HostedView.wait(for: "the buttons to move") {
        view.elements.first { $0.identifier == L10nKey.resultDone.rawValue }
          .map { $0.frame.minY < done.minY } == true
      }
      let answered = try measures()
      print("F6 \(name) \(after): \(answered)")
      let under = view.elements.filter {
        !$0.traits.isDisjoint(with: [.button, .link]) && $0.frame.intersects(answers)
      }
      let locked: [L10nKey] = [.resultDone, .resultKeep]
      #expect(!under.isEmpty)
      #expect(
        under.allSatisfy { button in locked.contains { $0.rawValue == button.identifier } },
        "\(under.map(\.identifier))")
    }
  }

  /// With the letter below the buttons the page is long enough to stay where it is after an answer,
  /// so on a phone too it is the last buttons that come to the finger.
  @Test(
    arguments: AppLanguage.allCases,
    [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func thePageStaysUnderTheFingerAfterAnAnswer(
    language: AppLanguage, textSize: UIContentSizeCategory
  ) async throws {
    let asking = Asking()
    let view = try await HostedView(language: language, textSize: textSize) {
      NavigationStack { AskingPage(asking: asking, language: language) }
    }
    let page = try #require(view.page)
    func frame(_ key: L10nKey) throws -> CGRect { try element(key, in: view).frame }
    let middle = HostedView.size.height / 2
    page.contentOffset.y += try frame(.feedbackNo).midY - middle
    try await HostedView.wait(for: "the answer under the finger") {
      (try? frame(.feedbackNo)).map { abs($0.midY - middle) < 1 } == true
    }
    let (offset, done) = (page.contentOffset.y, try frame(.resultDone))

    asking.question = .thanked
    try await HostedView.wait(for: "the buttons to move") {
      (try? frame(.resultDone)).map { $0.minY < done.minY } == true
    }
    #expect(abs(page.contentOffset.y - offset) < 1)
  }

  // MARK: The AI sheet

  @Test func theSheetSaysFourThings() async throws {
    var closed = 0
    let view = try await HostedView(language: .en) { AISheetView { closed += 1 } }
    #expect(
      labels(view) == [
        "About the explanation", "Close",
        "1, The explanation is made by a computer program (AI), not by a person.",
        "2, It can misread the letter or get something wrong.",
        """
        3, It is not legal advice. The letter itself and the sender decide what the letter means.
        """,
        "4, Compare the explanation with the letter text. You can open it at any time.",
        "I understand",
      ])
    try view.element("Close").activate()
    try view.element("I understand").activate()
    #expect(closed == 2)
    #expect(try view.element("I understand").identifier == "aisheet.cta")
  }

  /// It comes by itself and only once: a quick tap meant for the screen before closes nothing.
  @Test func theSheetTakesNoTapWhenItComes() async throws {
    let model = try await finishedModel(aiSheetSeen: false)
    let view = try await HostedView { ResultView(model: model) }
    func isReached(_ key: L10nKey) -> Bool {
      guard let place = view.elements.first(where: { $0.identifier == key.rawValue })?.frame
      else { return false }
      return view.reachesPage(view.sheet, at: place)
    }
    while view.sheet == nil { try await Task.sleep(for: .milliseconds(1)) }
    let start = ContinuousClock.now
    var early: [L10nKey] = []
    while ContinuousClock.now - start < .milliseconds(1_000) {
      early += [L10nKey.sheetClose, .aisheetCta].filter(isReached)
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(early.isEmpty, "\(early.count) times")
    try await HostedView.wait(for: "taps") { isReached(.sheetClose) && isReached(.aisheetCta) }
  }

  @Test func theSheetIsAsHighAsItsText() async throws {
    let view = try await HostedView {
      Color.clear.sheet(isPresented: .constant(true)) { AISheetView {} }
    }
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    try await HostedView.wait(for: "the sheet") { view.sheet?.isBeingPresented == false }
    try await Task.sleep(for: .seconds(1))
    let page = try #require(view.sheet?.view.flatMap(find))
    let insets = page.adjustedContentInset
    #expect(abs(page.bounds.height - insets.top - insets.bottom - page.contentSize.height) < 1)
  }

  private func isAISheetShown(in view: HostedView) -> Bool {
    view.sheet?.isBeingPresented == false
      && view.elements.contains { $0.identifier == "aisheet.cta" }
  }

  /// With the first result of a phone, before anything is read, and never by itself again. A
  /// swipe or a scrub closes it as well as its buttons do.
  @Test func theSheetComesWithTheFirstResultOnly() async throws {
    let model = try await finishedModel(aiSheetSeen: false)
    let view = try await HostedView { ResultView(model: model) }
    try await HostedView.wait(for: "the sheet") { isAISheetShown(in: view) }
    // Not before it is closed: the app may end while it is there.
    #expect(!model.settings.aiSheetSeen)
    #expect(try element(.aisheetHeading, in: view).escape())
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await HostedView.wait(for: "the note of it") { model.settings.aiSheetSeen }

    let next = try await HostedView { ResultView(model: model) }
    try await Task.sleep(for: .seconds(1))
    #expect(next.sheet == nil)
  }

  /// The system may drop a sheet that comes while a screen slides in.
  @Test func theSheetComesWhileTheResultSlidesIn() async throws {
    let app = try ShownApp(driver.readyModel())
    try await sendALetter(in: app)
    try await HostedView.wait(for: "the sheet") {
      !app.isMoving && app.presented?.isBeingPresented == false
    }
    try await Task.sleep(for: .seconds(1))
    #expect(app.presented != nil)
  }

  @Test func theDisclosureOpensTheSheetAtAnyTime() async throws {
    let model = try await finishedModel()
    let view = try await HostedView { ResultView(model: model) }
    #expect(view.sheet == nil)
    for _ in 1...2 {
      try element(.resultDisclosure, in: view).activate()
      try await HostedView.wait(for: "the sheet") { isAISheetShown(in: view) }
      try element(.aisheetCta, in: view).activate()
      try await HostedView.wait(for: "its end") { view.sheet == nil }
    }
  }

  // MARK: Every size

  @available(iOS 18, *)
  private final class ShownLayouts {
    private(set) var layouts: [Text.Layout] = []
    func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
  }

  /// Nothing ends in "…" and nothing is wider than the screen, from the narrowest phone to the
  /// widest and at every text size.
  @available(iOS 18, *)
  @Test(arguments: [375, 402, 440] as [CGFloat], DynamicTypeSize.allCases)
  func nothingIsCut(width: CGFloat, textSize: DynamicTypeSize) async throws {
    let screen = HostedView.Screen(size: CGSize(width: width, height: 2000), top: 20, bottom: 0)
    let unsure = RunningExample.mediumExplanation
    let empty = RunningExample.with {
      $0.whatToDo = []
      $0.contact = Contact(phone: nil, email: nil, sourceQuote: nil)
      $0.deadline = nil
    }
    let states: [(String, AnyView)] = [
      ("unsure", AnyView(Page(explanation: unsure, language: .so, question: .asked))),
      ("sure", AnyView(Page(language: .nb, savedOn: .now, lastButton: .delete {}))),
      ("empty", AnyView(Page(explanation: empty, language: .en, question: .thanked))),
      ("sheet", AnyView(AISheetView {})),
    ]
    for (name, state) in states {
      let shown = ShownLayouts()
      let view = try await HostedView(
        textSize: UIContentSizeCategory(textSize), on: screen
      ) {
        state.overlayPreferenceValue(Text.LayoutKey.self) { layouts in
          let _ = shown.store(layouts.map(\.layout))
          Color.clear.allowsHitTesting(false)
        }
      }
      #expect(shown.layouts.count > 5, "\(name)")
      #expect(!shown.layouts.contains { $0.isTruncated }, "\(name)")
      for element in view.elements {
        #expect(
          element.frame.minX >= 0 && element.frame.maxX <= width, "\(name): \(element.label)")
      }
    }
  }
}
