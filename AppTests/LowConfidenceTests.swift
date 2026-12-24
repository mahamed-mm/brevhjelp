import Capture
import Foundation
import LetterPipeline
import LetterSchema
import Recognition
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// What Result Low Confidence (2.10) shows for an answer, as values.
@MainActor
struct LowConfidenceContentTests {
  private func content(
    _ explanation: LetterExplanation?, app: AppLanguage = .en, in language: AppLanguage? = nil
  ) -> LowConfidenceContent {
    LowConfidenceContent.make(
      LetterResult(alreadyGuarded: explanation), explanationLanguage: language ?? app,
      l10n: LocalizationController(language: app))
  }

  private func unsure(
    _ explanation: LetterExplanation?, app: AppLanguage = .en
  ) throws -> UnsureContent {
    guard case .unsure(let content) = content(explanation, app: app) else {
      throw NotShown()
    }
    return content
  }

  private struct NotShown: Error {}

  /// "From: Not found", in the app's language (P186).
  private static func noSender(_ app: AppLanguage = .en) -> UnsureContent.Fact {
    let l10n = LocalizationController(language: app)
    return .init(
      sentence: l10n.text(.reviewLabelSender) + ": " + l10n.text(.reviewNotFound),
      isUncertain: false)
  }

  private static let found = ContactBlock.State.found(
    sender: "NAV", phone: "12 34 56 78", tel: URL(string: "tel:12345678")!,
    quote: "Har du spørsmål, kan du ringe oss på 12 34 56 78.", isUncertain: false)

  // MARK: A

  /// The answer has a summary, a type, a deadline and three items. None of it is in the values,
  /// which are compared whole.
  @Test(arguments: [
    (AppLanguage.en, "Contact NAV to be sure.", "From NAV.", "Letter date: "),
    (.nb, "Kontakt NAV for å være sikker.", "Fra NAV.", "Brevets dato: "),
    (.so, "La xiriir NAV si aad u hubiso.", "Waxaa soo diray NAV.", "Taariikhda warqadda: "),
  ])
  func variantAShowsNoExplanation(
    app: AppLanguage, subline: String, sender: String, dateLabel: String
  ) throws {
    let date =
      try dateLabel + #require(LocalizationController(language: app).date(iso: "2026-12-12"))
    for change in [
      { $0.confidence = .low }, { $0.needsHumanHelp = true },
    ] as [(inout RunningExample.Draft) -> Void] {
      #expect(
        try unsure(RunningExample.with(change), app: app)
          == UnsureContent(
            subline: subline, sender: .init(sentence: sender, isUncertain: false),
            letterDate: .init(sentence: date, isUncertain: false),
            ways: WaysToSender(contact: Self.found, link: .navNo)))
    }
  }

  /// All that is in the values of A, for every answer key made unsure, is a sentence of ours with
  /// something the letter proves in it.
  @Test func noLetterExplainsItselfInVariantA() throws {
    for id in LetterFixtures.ids {
      let answer = try JSONDecoder().decode(
        LetterExplanation.self, from: LetterFixtures.load(id).json)
      var draft = RunningExample.Draft(answer)
      draft.confidence = .low
      for app in AppLanguage.allCases {
        let l10n = LocalizationController(language: app)
        let content = try unsure(draft.explanation, app: app)
        let sender = answer.senderSourceQuote == nil ? nil : answer.sender
        #expect(
          content.subline == sender.map { l10n.text(.lowSublineA, $0) }
            ?? l10n.text(.lowSublineAUnknown), "\(id)")
        #expect(
          content.sender?.sentence
            == sender.map { l10n.text(.lowFrom, $0) } ?? Self.noSender(app).sentence, "\(id)")
        let date = answer.letterDateSourceQuote == nil ? nil : answer.letterDate
        #expect(
          content.letterDate?.sentence
            == date.flatMap(l10n.date(iso:)).map { l10n.text(.lowDate, $0) }, "\(id)")
        #expect(content.ways.link == (sender == nil ? nil : answer.officialLink.domain), "\(id)")
        if case .found(_, let phone, _, _, _) = content.ways.contact {
          #expect(phone == answer.contact.phone, "\(id)")
        }
      }
    }
  }

  /// P143: a website names an office as well as a name does. No answer key has a website and no
  /// sender, so the letters above cannot show this.
  @Test func aWebsiteNeedsAProvenSender() throws {
    func link(_ change: (inout RunningExample.Draft) -> Void) throws -> DomainKey? {
      let explanation = RunningExample.with {
        $0.confidence = .low
        change(&$0)
      }
      #expect(explanation.officialLink.domain == .navNo)
      return try unsure(explanation).ways.link
    }
    #expect(try link { _ in } == .navNo)
    #expect(try link { $0.uncertainFields = [.sender] } == .navNo)
    #expect(try link { $0.sender = nil } == nil)
    #expect(try link { $0.senderSourceQuote = nil } == nil)
  }

  @Test(arguments: [nil, "", " \n"] as [String?])
  func aFactWithoutItsLineOfTheLetterIsNotThere(quote: String?) throws {
    let content = try unsure(
      RunningExample.with {
        $0.confidence = .low
        $0.senderSourceQuote = quote
        $0.letterDateSourceQuote = quote
      })
    #expect(content.sender == Self.noSender())
    #expect(content.letterDate == nil)
    #expect(content.subline == "Contact the sender to be sure.")
    #expect(content.ways.link == nil)
    guard case .found(nil, _, _, _, _) = content.ways.contact else {
      Issue.record("the contact block names a sender")
      return
    }
  }

  @Test(arguments: [nil, "2026-02-30", "12.12.2026"] as [String?])
  func noRealDayIsNoLetterDate(date: String?) throws {
    let content = try unsure(
      RunningExample.with {
        $0.confidence = .low
        $0.letterDate = date
      })
    #expect(content.letterDate == nil)
    #expect(content.sender != nil)
  }

  @Test func anUnsureFactIsMarked() throws {
    func marks(_ fields: [UncertainField]) throws -> [Bool?] {
      let content = try unsure(
        RunningExample.with {
          $0.confidence = .low
          $0.uncertainFields = fields
        })
      return [content.sender?.isUncertain, content.letterDate?.isUncertain]
    }
    #expect(try marks([]) == [false, false])
    #expect(try marks([.sender]) == [true, false])
    #expect(try marks([.letterDate]) == [false, true])
    #expect(try marks([.letterType, .contact]) == [false, false])
  }

  @Test(arguments: [
    (AppLanguage.en, "Contact the sender to be sure."),
    (.nb, "Kontakt avsenderen for å være sikker."),
    (.so, "La xiriir cidda soo dirtay si aad u hubiso."),
  ])
  func schemaInvalidUsesUnknownSender(app: AppLanguage, subline: String) throws {
    #expect(
      try unsure(nil, app: app)
        == UnsureContent(
          subline: subline, sender: Self.noSender(app), letterDate: nil,
          ways: WaysToSender(contact: .notFound(sender: nil), link: nil)))
  }

  /// The row is never the name in a sentence of ours: no "Contact Not found", no "From Not
  /// found." (P186). Also from B, which without a proven sender is A.
  @Test(arguments: [
    (AppLanguage.en, "From: Not found", "Contact the sender to be sure."),
    (.nb, "Fra: Ikke funnet", "Kontakt avsenderen for å være sikker."),
    (.so, "Ka yimid: Lama helin", "La xiriir cidda soo dirtay si aad u hubiso."),
  ])
  func anUnprovenSenderSaysNotFoundInVariantA(
    app: AppLanguage, row: String, subline: String
  ) throws {
    for change in [
      { $0.confidence = .low }, { $0.deadline = nil },
    ] as [(inout RunningExample.Draft) -> Void] {
      let content = try unsure(
        RunningExample.with {
          change(&$0)
          $0.sender = "CANARY-7Q4Z-NOT-LETTER"
          $0.senderSourceQuote = nil
          $0.uncertainFields = [.sender]
        }, app: app)
      #expect(content.sender == .init(sentence: row, isUncertain: false))
      #expect(content.subline == subline)
      #expect(content.ways.contact != Self.found)
    }
  }

  // MARK: The one filled button

  private static let noPhone = Contact(phone: nil, email: nil, sourceQuote: nil)
  private static let deadPhone = Contact(
    phone: "*21*12345678#", email: nil, sourceQuote: "Ring *21*12345678#.")

  @Test func variantAPrimary() throws {
    func primary(
      _ contact: Contact?, _ domain: DomainKey?,
      _ sender: (inout RunningExample.Draft) -> Void = { _ in }
    ) throws -> WaysToSender.Primary {
      try unsure(
        RunningExample.with {
          $0.confidence = .low
          sender(&$0)
          if let contact { $0.contact = contact }
          $0.officialLink = OfficialLink(domain: domain, url: nil)
        }
      ).ways.primary
    }
    #expect(try primary(nil, .navNo) == .call)
    #expect(try primary(nil, nil) == .call)
    // A number that is in the letter but cannot be dialled counts as none.
    for contact in [Self.noPhone, Self.deadPhone] {
      #expect(try primary(contact, .navNo) == .link)
      #expect(try primary(contact, nil) == .done)
    }
    // Without a proven sender there is no website to open (P143).
    for unproven in [
      { $0.sender = nil }, { $0.senderSourceQuote = nil },
    ] as [(inout RunningExample.Draft) -> Void] {
      #expect(try primary(nil, .navNo, unproven) == .call)
      for contact in [Self.noPhone, Self.deadPhone] {
        #expect(try primary(contact, .navNo, unproven) == .done)
      }
    }
    #expect(try unsure(nil).ways.primary == .done)
  }

  // MARK: B

  private static let partial = RunningExample.with {
    $0.deadline = nil
    $0.deadlineSourceQuote = "Klagefristen er 6 uker fra du mottok vedtaket."
    $0.deadlineBasis = .relativeUnanchored
  }

  @Test func variantBNamesNoDate() {
    guard case .partial(let content, let type) = content(Self.partial) else {
      Issue.record("not B")
      return
    }
    #expect(content.banner == .uncertain(sender: "NAV"))
    #expect(type == .vedtak)
    #expect(content.senderLine == .sentence("From NAV. This is a decision (vedtak)."))
    #expect(content.summary == Self.partial.summaryEn)
    #expect(content.items.count == 3)
  }

  @Test(arguments: AppLanguage.allCases)
  func variantBHasTheExplanationInItsOwnLanguage(language: AppLanguage) {
    let explanation = RunningExample.with {
      $0.deadline = nil
      $0.summarySo = "SO [number removed]"
      $0.summaryNbEasy = "NB [number removed]"
      $0.summaryEn = "EN [number removed]"
    }
    let marks = [
      AppLanguage.so: "SO [lambar waa la saaray]", .nb: "NB [nummer fjernet]",
      .en: "EN [number removed]",
    ]
    for app in AppLanguage.allCases {
      guard case .partial(let content, _) = content(explanation, app: app, in: language) else {
        Issue.record("not B")
        return
      }
      #expect(content.summary == marks[language])
    }
  }

  /// "We understood who sent this" would not be true.
  @Test(arguments: ["", " \n", "«»."])
  func aSenderWithoutWordsIsVariantA(sender: String) throws {
    let explanation = RunningExample.with {
      $0.deadline = nil
      $0.sender = sender
    }
    #expect(LetterResult(alreadyGuarded: explanation).variant == .lowConfidenceB)
    let content = try unsure(explanation)
    #expect(content.sender == Self.noSender())
    #expect(content.subline == "Contact the sender to be sure.")
    #expect(content.ways.link == nil)
  }

  /// Nothing about the letter in a log, a crash report or a dump.
  @Test func itNamesNothingOfTheLetter() throws {
    var written = ""
    let low = RunningExample.with { $0.confidence = .low }
    let values: [Any] = [
      content(low), content(Self.partial), try unsure(low), try unsure(low).sender as Any,
      try unsure(low).letterDate as Any, try unsure(low).ways,
    ]
    for value in values {
      dump(value, to: &written)
      written += "\(value)" + String(reflecting: value)
    }
    for word in ["NAV", "vedtak", "Klagefristen", "12 34", "nav", "2026"] {
      #expect(!written.contains(word), "\(word)")
    }
  }
}

/// The screen, and what it tells the model.
@MainActor @Suite(.serialized, .timeLimit(.minutes(3)))
struct LowConfidenceViewTests {
  /// High enough for all of it, at the size of the text that is given.
  private static func tall(_ textSize: UIContentSizeCategory = .large) -> HostedView.Screen {
    HostedView.Screen(
      size: CGSize(width: 402, height: textSize == .large ? 4000 : 24_000), top: 62, bottom: 34)
  }

  /// High enough for a short letter. The system draws nothing of a view higher than 2,730 pt.
  private static let drawable = HostedView.Screen(
    size: CGSize(width: 402, height: 2600), top: 62, bottom: 34)

  private let driver: ModelDriver

  init() throws { driver = try ModelDriver() }

  // MARK: The answers

  private static let noContact = Contact(phone: nil, email: nil, sourceQuote: nil)
  private static let noLink = OfficialLink(domain: nil, url: nil)

  private static func low(
    _ change: (inout RunningExample.Draft) -> Void = { _ in }
  ) -> LetterExplanation {
    RunningExample.with {
      $0.confidence = .low
      change(&$0)
    }
  }

  /// All of the letter but its deadline.
  private static func partial(
    _ change: (inout RunningExample.Draft) -> Void = { _ in }
  ) -> LetterExplanation {
    RunningExample.with {
      $0.deadline = nil
      $0.deadlineSourceQuote = nil
      $0.deadlineBasis = nil
      change(&$0)
    }
  }

  // MARK: The page alone

  private struct Page: View {
    let explanation: LetterExplanation?
    var letter = RunningExample.letter
    var savedOn: Date?
    var isNothingSaved = false
    @State var language: AppLanguage
    @Environment(LocalizationController.self) private var l10n

    var body: some View {
      LowConfidencePage(
        content: .make(
          LetterResult(alreadyGuarded: explanation), explanationLanguage: language, l10n: l10n),
        letterText: letter, savedOn: savedOn, isNothingSaved: isNothingSaved,
        language: $language, isAISheetDue: false,
        onAISheetClosed: {}, onLetterText: {}, onContact: {}, onScanAgain: {}, onDone: {})
    }
  }

  private func labels(_ view: HostedView) -> [String] { view.elements.map(\.label) }

  /// The identifier where there is one, else the words.
  private func names(_ view: HostedView) -> [String] {
    view.elements.map { element in
      // Of these two the words count: a deadline or none, and the day.
      let said: [L10nKey] = [.deadlineLabel, .resultSavedOn]
      if said.contains(where: { $0.rawValue == element.identifier }) { return element.label }
      return element.identifier.flatMap { $0.isEmpty ? nil : $0 } ?? element.label
    }
  }

  private func element(
    _ key: L10nKey, in view: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) throws -> HostedView.Element {
    try #require(
      view.elements.first { $0.identifier == key.rawValue }, "\(key.rawValue): \(names(view))",
      sourceLocation: sourceLocation)
  }

  // MARK: What is read, in its order (ruling P130)

  private static let quote = "From the letter: Har du spørsmål, kan du ringe oss på 12 34 56 78."
  private static let called = ["contact.label", "contact.call", quote]
  private static let notFound =
    "We did not find a phone number in this letter. It is usually printed at the top of the letter."

  /// The rest of the letter, after "Letter text, as we read it".
  private static let letter: [String] = {
    let paragraphs = RunningExample.letter.components(separatedBy: "\n\n")
    return paragraphs.map {
      $0.replacing("[ID number removed]", with: "ID number removed")
    }
  }()

  private func order(
    _ explanation: LetterExplanation?, _ textSize: UIContentSizeCategory, savedOn: Date? = nil,
    isNothingSaved: Bool = false
  ) async throws -> [String] {
    let view = try await HostedView(
      language: .en, textSize: textSize, on: Self.tall(textSize)
    ) {
      Page(
        explanation: explanation, savedOn: savedOn, isNothingSaved: isNothingSaved, language: .en)
    }
    return names(view)
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func variantAIsReadInItsOrder(textSize: UIContentSizeCategory) async throws {
    let start = ["result.disclosure", "low.heading.a"]
    let known = [
      "Contact NAV to be sure.", "low.understood_label", "From NAV.",
      "Letter date: 12 December 2026",
    ]
    let unknown = ["Contact the sender to be sure.", "low.understood_label", "From: Not found"]
    // The letter ends the page (P206).
    let letter = ["original.heading"] + Self.letter
    let buttons = ["low.scan_again", "result.done"]
    let doneFirst = ["result.done", "low.scan_again"]
    let end = ["original.pill"] + buttons + letter
    let endWithoutAWay = ["original.pill"] + doneFirst + letter
    let askingWho = ["low.no_contact", "low.pick_sender"]

    #expect(
      try await order(Self.low(), textSize)
        == start + known + Self.called + ["link.row"] + end)
    #expect(
      try await order(Self.low { $0.contact = Self.noContact }, textSize)
        == start + known + ["contact.label", Self.notFound, "link.row"] + end)
    #expect(
      try await order(
        Self.low {
          $0.contact = Self.noContact
          $0.officialLink = Self.noLink
        }, textSize) == start + known + askingWho + endWithoutAWay)
    #expect(
      try await order(nil, textSize)
        == start + unknown + askingWho + endWithoutAWay)
    // That nothing is saved is said above all the buttons, whichever comes first.
    let line = ["original.pill", "settings.history.off_line"]
    let (unsaved, unsavedWithoutAWay) = (line + buttons + letter, line + doneFirst + letter)
    #expect(
      try await order(Self.low(), textSize, isNothingSaved: true)
        == start + known + Self.called + ["link.row"] + unsaved)
    #expect(
      try await order(nil, textSize, isNothingSaved: true)
        == start + unknown + askingWho + unsavedWithoutAWay)
    // The day it was saved on belongs to the disclosure.
    #expect(
      try await order(
        Self.low(), textSize, savedOn: Date(timeIntervalSince1970: 1_797_163_200))
        == ["result.disclosure", "Saved on 13 December 2026", "low.heading.a"] + known
        + Self.called + ["link.row"] + end)
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func variantBIsReadInItsOrder(textSize: UIContentSizeCategory) async throws {
    let explanation = Self.partial()
    let switcher =
      textSize == .large
      ? ["result.lang.header", "result.lang.so", "result.lang.nb", "result.lang.en"]
      : ["result.lang.header"]
    let summary =
      ["result.summary_label"] + explanation.summaryEn.components(separatedBy: "\n\n")
    let deadline = [
      """
      Deadline. We could not find a deadline sentence. Letters like this often have one. Check \
      the letter or ask NAV.
      """
    ]
    let start =
      ["result.disclosure", "low.heading.b"] + switcher
      + ["From NAV. This is a decision (vedtak)."]
      + (textSize == .large ? summary + deadline : deadline + summary)
    let items =
      ["original.pill", "result.asks.label"]
      + explanation.whatToDo.map { "\($0.textEn) From the letter: \($0.sourceQuote)" }
    let end = items + ["result.done", "original.heading"] + Self.letter
    let line = ["settings.history.off_line"]
    let unsaved = items + line + ["result.done", "original.heading"] + Self.letter
    #expect(
      try await order(explanation, textSize) == start + Self.called + ["link.row"] + end)
    #expect(
      try await order(explanation, textSize, isNothingSaved: true)
        == start + Self.called + ["link.row"] + unsaved)
    #expect(
      try await order(Self.partial { $0.contact = Self.noContact }, textSize)
        == start + ["contact.label", Self.notFound, "link.row"] + end)
    #expect(
      try await order(
        Self.partial {
          $0.contact = Self.noContact
          $0.officialLink = Self.noLink
        }, textSize) == start + ["low.no_contact", "low.pick_sender"] + end)
  }

  /// What is seen has the order of the design: the pill and the switcher stand above the heading,
  /// and under it at the accessibility sizes (P191). There the deadline stands before the
  /// explanation (P220). Where they stand is printed for the report.
  @Test(
    arguments: [
      UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityMedium,
      .accessibilityExtraExtraExtraLarge,
    ])
  func whatIsSeenHasTheOrderOfTheDesign(textSize: UIContentSizeCategory) async throws {
    let isLarge = textSize.isAccessibilityCategory
    let restOfA: [L10nKey] = [
      .lowUnderstoodLabel, .contactCall, .linkRow, .settingsHistoryOffLine, .lowScanAgain,
      .resultDone, .originalHeading,
    ]
    var restOfB: [L10nKey] =
      isLarge ? [.deadlineLabel, .resultSummaryLabel] : [.resultSummaryLabel, .deadlineLabel]
    restOfB += [
      .contactCall, .linkRow, .resultAsksLabel, .settingsHistoryOffLine, .resultDone,
      .originalHeading,
    ]
    let variants: [(LetterExplanation, L10nKey, [L10nKey])] = [
      (Self.low(), .lowHeadingA, restOfA), (Self.partial(), .lowHeadingB, restOfB),
    ]
    for (explanation, heading, rest) in variants {
      let view = try await HostedView(textSize: textSize, on: Self.tall(textSize)) {
        Page(explanation: explanation, isNothingSaved: true, language: .so)
      }
      // Where the names have no room beside each other, only the header is left of the switcher.
      let switcher = [L10nKey.resultLangSo, .resultLangHeader].first { key in
        view.elements.contains { $0.identifier == key.rawValue }
      }
      #expect((switcher == nil) == (heading == .lowHeadingA))
      var top: [L10nKey] = [.originalPill]
      if let switcher { top.append(switcher) }
      top.insert(heading, at: isLarge ? 0 : top.count)
      let keys: [L10nKey] = [.resultDisclosure] + top + rest
      let tops = try keys.map { try element($0, in: view).frame.minY }
      let places = zip(keys, tops).map { "\($0.rawValue) \(Int($1))" }.joined(separator: ", ")
      print("F6 low so \(textSize.rawValue): \(places)")
      #expect(zip(tops, tops.dropFirst()).allSatisfy { $0 < $1 }, "\(tops)")
    }
  }

  @Test func controlsAndHeadingsHaveTheirKeys() async throws {
    for explanation in [Self.low(), Self.partial(), nil] {
      let view = try await HostedView(on: Self.tall()) {
        Page(explanation: explanation, language: .so)
      }
      let named = view.elements.filter {
        !$0.traits.isDisjoint(with: [.button, .link, .header])
      }
      #expect(named.count > 5)
      #expect(named.allSatisfy { L10nKey(rawValue: $0.identifier ?? "") != nil }, "\(names(view))")
      // Nothing of the letter is in one.
      let used = view.elements.compactMap(\.identifier).filter { !$0.isEmpty }
      #expect(used.allSatisfy { L10nKey(rawValue: $0) != nil }, "\(used)")
      let controls = named.filter { !$0.traits.contains(.header) }
      #expect(controls.allSatisfy { $0.frame.height >= 47.9 }, "\(controls.map(\.frame))")
    }
  }

  @Test func anUnsureFactIsHeardAndSeen() async throws {
    let sentence = "From NAV. Check this"
    let explanation = Self.low { $0.uncertainFields = [.sender, .letterDate] }
    let view = try await HostedView(language: .en, on: .iPhone17) {
      Page(explanation: explanation, language: .en)
    }
    #expect(labels(view).contains(sentence))
    #expect(labels(view).contains("Letter date: 12 December 2026. Check this"))
    let words = try await drawnWords(view)
    #expect(words.components(separatedBy: "Check this").count == 3, "\(words)")
  }

  // MARK: Exactly one filled button

  /// The controls that are filled with the colour of a primary button. A chosen segment of the
  /// language switcher has it too, and is no button to press.
  private func filled(_ view: HostedView) -> [String] {
    var (red, green, blue) = (CGFloat(0), CGFloat(0), CGFloat(0))
    UIColor(Color(.primary)).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
      .getRed(&red, green: &green, blue: &blue, alpha: nil)
    let wanted = [red, green, blue].map { Int(($0 * 255).rounded()) }
    let controls = view.elements.filter {
      !$0.traits.isDisjoint(with: [.button, .link]) && !$0.traits.contains(.selected)
    }
    #expect(controls.count > 3)
    return controls.filter { control in
      let pixel = view.pixel(x: control.frame.minX + 6, y: control.frame.midY)
      return zip(pixel, wanted).allSatisfy { abs(Int($0) - $1) <= 3 }
    }.map { $0.identifier ?? "" }
  }

  private struct Combination: CustomStringConvertible {
    let description: String
    let explanation: LetterExplanation?
    let expected: L10nKey
    var hasWebsite = false
  }

  /// Every variant with every kind of number, e-mail address, link and sender.
  private static var combinations: [Combination] {
    let phones: [(String, String?, String?)] = [
      ("number", "12 34 56 78", "Ring oss på 12 34 56 78 eller skriv til post@example.com."),
      ("dead number", "*21*12345678#", "Ring *21*12345678# eller skriv til post@example.com."),
      ("number without its line", "12 34 56 78", nil),
      ("no number", nil, "Skriv til post@example.com."),
    ]
    let senders: [(String, isProven: Bool, (inout RunningExample.Draft) -> Void)] = [
      ("sender", true, { _ in }),
      (
        "unsure sender", true,
        { $0.uncertainFields = [.sender, .letterType, .contact, .letterDate] }
      ),
      ("sender without its line", false, { $0.senderSourceQuote = nil }),
      ("no sender", false, { $0.sender = nil }),
    ]
    var all = [Combination(description: "no answer", explanation: nil, expected: .resultDone)]
    for isPartial in [false, true] {
      for (phoneName, phone, quote) in phones {
        for email in [nil, "post@example.com"] {
          for domain in [DomainKey.navNo, nil] {
            for (senderName, isProven, change) in senders {
              let hasWebsite = domain != nil && isProven
              let explanation = RunningExample.with {
                $0.deadline = nil
                if !isPartial { $0.confidence = .low }
                $0.contact = Contact(phone: phone, email: email, sourceQuote: quote)
                $0.officialLink = OfficialLink(domain: domain, url: nil)
                $0.whatToDo = []
                change(&$0)
              }
              all.append(
                Combination(
                  description: [
                    isPartial ? "B" : "A", phoneName, email ?? "no address",
                    domain == nil ? "no link" : "link", senderName,
                  ].joined(separator: ", "),
                  explanation: explanation,
                  expected: phoneName == "number"
                    ? .contactCall : hasWebsite ? .linkRow : .resultDone,
                  hasWebsite: hasWebsite))
            }
          }
        }
      }
    }
    return all
  }

  @Test func exactlyOnePrimary() async throws {
    let size = CGSize(width: 402, height: 2400)
    let all = Self.combinations
    #expect(all.count == 129)
    var seen: Set<String> = []
    for combination in all {
      let view = try await HostedView(on: .init(size: size, top: 20, bottom: 0)) {
        Page(explanation: combination.explanation, letter: "NAV", language: .so)
      }
      #expect(
        filled(view) == [combination.expected.rawValue],
        "\(combination.description)")
      // P143: also beside a number, where it is not the filled button.
      #expect(
        names(view).contains(L10nKey.linkRow.rawValue) == combination.hasWebsite,
        "\(combination.description)")
      // Somebody without a number and a link is asked who sent the letter, and nobody else is.
      let asks = names(view).contains(L10nKey.lowPickSender.rawValue)
      #expect(asks == (combination.expected == .resultDone), "\(combination.description)")
      // An address stands in the line of the letter that has the number, and nowhere else (R11).
      let addresses = labels(view).filter { $0.contains("example.com") }
      #expect(
        addresses.count == (combination.expected == .contactCall ? 1 : 0),
        "\(combination.description)")
      seen.insert(names(view).contains("low.heading.b") ? "B" : "A")
      seen.insert(combination.expected.rawValue)
    }
    #expect(seen.count == 5)
  }

  // MARK: The letter in work

  /// With the result of `explanation`, on a phone where the AI sheet has been closed once.
  private func finishedModel(
    _ explanation: LetterExplanation?, aiSheetSeen: Bool = true, language: AppLanguage = .so
  ) async throws -> AppModel {
    let model = driver.readyModel()
    model.l10n.setLanguage(language)
    model.settings.aiSheetSeen = aiSheetSeen
    try await bringResult(of: explanation, to: model)
    return model
  }

  private func bringResult(of explanation: LetterExplanation?, to model: AppModel) async throws {
    model.startScan()
    try await driver.advance(model, to: .redaction)
    try await driver.send(model, answer: .success(LetterResult(alreadyGuarded: explanation)))
    #expect(model.path == [.result])
    #expect(model.session?.result?.variant != .result)
  }

  private func shown(_ model: AppModel) async throws -> HostedView {
    try await HostedView(language: model.l10n.language, on: Self.drawable) {
      LowConfidenceView(model: model)
    }
  }

  /// The words in the picture of what is on the screen. It is read in parts: Vision makes a high
  /// picture smaller first, and then misreads the words. The parts overlap, so that each line is
  /// whole in one of them.
  private func drawnWords(_ view: HostedView) async throws -> String {
    let picture = try #require(UIImage(data: view.picture)?.cgImage)
    let part = picture.width * 2
    var words: [String] = []
    for top in stride(from: 0, to: picture.height, by: part * 3 / 4) {
      let piece = try #require(
        picture.cropping(
          to: CGRect(
            x: 0, y: top, width: picture.width, height: min(part, picture.height - top))))
      words.append(
        try await TextRecognizer().recognize([CapturedPage(number: 1, image: piece)]).joinedText)
      if top + part >= picture.height { break }
    }
    return words.joined(separator: "\n")
  }

  /// A: the AI has written a word of its own into everything it can write. It is neither read nor
  /// drawn, in no language.
  @Test(arguments: AppLanguage.allCases)
  func variantANeverShowsWhatTheAIWrote(language: AppLanguage) async throws {
    let explanation = Self.low {
      $0.summarySo = "Giraffe so."
      $0.summaryNbEasy = "Giraffe nb."
      $0.summaryEn = "Giraffe en."
      $0.whatToDo = [
        WhatToDo(
          textSo: "Giraffe so", textNbEasy: "Giraffe nb", textEn: "Giraffe en",
          sourceQuote: "Giraffe quote", uncertain: true)
      ]
      $0.letterType = .krav
      $0.letterTypeSourceQuote = "Giraffe type"
      $0.deadlineSourceQuote = "Giraffe deadline"
      $0.contact = Contact(
        phone: "12 34 56 78", email: "giraffe@example.com", sourceQuote: "Ring 12 34 56 78.")
    }
    let model = try await finishedModel(explanation, language: language)
    let view = try await shown(model)
    let l10n = model.l10n
    let absent = [
      "Giraffe", "giraffe", l10n.text(.typeKrav), "krav",
      try #require(l10n.date(iso: "2027-01-23")),
      l10n.text(.deadlineLabel), l10n.text(.resultSummaryLabel), l10n.text(.resultAsksLabel),
    ]
    let spoken = view.elements.map { "\($0.label) \($0.value) \($0.hint)" }.joined(separator: "\n")
    let drawn = try await drawnWords(view)
    // Both ways of looking work.
    for words in [spoken, drawn] {
      #expect(words.contains("NAV"))
      #expect(words.contains("12 34 56 78"))
      for word in absent { #expect(!words.contains(word), "\(word): \(words)") }
    }
    #expect(!names(view).contains { $0.hasPrefix("result.lang") })
  }

  /// B: a date stands in the AI's words and in the letter only, never in ours.
  @Test(arguments: AppLanguage.allCases)
  func variantBNamesNoDateOfItsOwn(language: AppLanguage) async throws {
    let explanation = Self.partial {
      $0.deadlineSourceQuote = "Klagefristen er 6 uker fra du mottok vedtaket."
      $0.deadlineBasis = .relativeUnanchored
    }
    let model = try await finishedModel(explanation, language: language)
    let view = try await shown(model)
    let all = view.elements
    let letter = try #require(all.firstIndex { $0.identifier == L10nKey.originalHeading.rawValue })
    let summary = [explanation.summarySo, explanation.summaryNbEasy, explanation.summaryEn]
      .joined(separator: "\n")
    let items = explanation.whatToDo.flatMap { [$0.textSo, $0.textNbEasy, $0.textEn] }
    let ours = all[..<letter].map(\.label).filter { label in
      !summary.contains(label) && !items.contains { label.hasPrefix($0) }
    }
    #expect(ours.count > 10)
    let date = /[0-9]{1,2}[.\/][0-9]{1,2}|[0-9]{4}|6 uker/
    #expect(ours.filter { $0.replacing("12 34 56 78", with: "").contains(date) } == [])
    #expect(try element(.contactCall, in: view).label.contains("12 34 56 78"))
    // A date in the summary stays as the AI wrote it: the letter has it, or this would be A.
    #expect(all.contains { $0.label.contains("2026") && summary.contains($0.label) })
  }

  /// Guardrail 4, in both variants and also without an answer.
  @Test func theLetterStandsUnderIt() async throws {
    for explanation in [Self.low(), Self.partial(), nil] {
      let model = try await finishedModel(explanation)
      let view = try await shown(model)
      let heading = try #require(
        view.elements.firstIndex { $0.identifier == L10nKey.originalHeading.rawValue })
      let panel = view.elements[heading...].map(\.label).joined(separator: "\n")
      let lines = ModelDriver.letter.components(separatedBy: "\n")
      #expect(lines.filter { !panel.contains($0) } == [], "\(panel)")
    }
  }

  /// It starts at the app's language, and only the explanation changes.
  @Test func theSwitcherChangesTheExplanationOnly() async throws {
    let explanation = Self.partial()
    let model = try await finishedModel(explanation)
    let view = try await shown(model)
    let before = labels(view)
    #expect(try element(.resultLangSo, in: view).traits.contains(.selected))
    try element(.resultLangEn, in: view).activate()
    let first = explanation.summaryEn.components(separatedBy: "\n\n")[0]
    try await HostedView.wait(for: "the English text") { labels(view).contains(first) }
    #expect(before.count == labels(view).count)
    #expect(
      zip(before, labels(view)).filter { $0 != $1 }.count == 3 + explanation.whatToDo.count)
    #expect(model.counters.total(.switchedToEn) == 1)
    #expect(model.l10n.language == .so)
  }

  // MARK: The ways to the sender

  @MainActor private final class Opened {
    var numbers: [URL] = []
    var pages: [DomainKey] = []
  }

  private func shown(_ model: AppModel, _ opened: Opened) async throws -> HostedView {
    try await HostedView(on: Self.tall()) {
      LowConfidenceView(model: model)
        .environment(
          \.openURL,
          OpenURLAction {
            opened.numbers.append($0)
            return .handled
          }
        )
        .environment(\.officialPage) { domain in
          AnyView(Color.clear.onAppear { opened.pages.append(domain) })
        }
    }
  }

  /// The number is the letter's and the page is our list's. Both count as one use for a letter.
  @Test(arguments: [true, false])
  func eachWayToTheSenderIsCountedOnce(isPartial: Bool) async throws {
    let model = try await finishedModel(isPartial ? Self.partial() : Self.low())
    let opened = Opened()
    let view = try await shown(model, opened)
    #expect(model.counters.total(.contactTaps) == 0)
    try element(.contactCall, in: view).activate()
    #expect(opened.numbers == [URL(string: "tel:12345678")!])
    #expect(model.counters.total(.contactTaps) == 1)
    try element(.linkRow, in: view).activate()
    try await HostedView.wait(for: "the page") { opened.pages == [.navNo] }
    #expect(model.counters.total(.contactTaps) == 1)
  }

  @Test func theLinkAloneIsCounted() async throws {
    let model = try await finishedModel(Self.low { $0.contact = Self.noContact })
    let opened = Opened()
    let view = try await shown(model, opened)
    try element(.linkRow, in: view).activate()
    try await HostedView.wait(for: "the page") { opened.pages == [.navNo] }
    #expect(model.counters.total(.contactTaps) == 1)
  }

  // MARK: The sender picker, in the app itself

  private func app(_ model: AppModel) async throws -> HostedView {
    let scanner = TestScanner()
    let view = try await HostedView {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.documentScanner, scanner.view)
        .environment(\.officialPage) { _ in AnyView(Color.clear) }
    }
    try await atRest(view)
    return view
  }

  private func isMoving(_ view: HostedView) -> Bool {
    view.navigation?.transitionCoordinator != nil || view.sheet?.isBeingPresented == true
      || view.sheet?.isBeingDismissed == true
  }

  private func atRest(_ view: HostedView) async throws {
    try await HostedView.wait(for: "rest") { !isMoving(view) }
  }

  /// The next letter at the pace of a user, who sees each screen before the next tap.
  private func bringNextResult(
    of explanation: LetterExplanation?, to model: AppModel, in view: HostedView
  ) async throws {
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
    try await driver.send(model, answer: .success(LetterResult(alreadyGuarded: explanation)))
    #expect(model.path == [.result])
    try await settled(2)
  }

  private func isPickerShown(_ view: HostedView) -> Bool {
    view.sheet != nil && !isMoving(view)
      && view.elements.contains { $0.identifier == L10nKey.pickerHeading.rawValue }
  }

  private func openPicker(_ view: HostedView) async throws {
    try element(.lowPickSender, in: view).activate()
    try await HostedView.wait(for: "the picker") { isPickerShown(view) }
  }

  /// A page of a sender, Back to the list, the page again with its website, and Close. The letter
  /// is still there.
  @Test func thePickerLeadsToASenderAndBack() async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    try await openPicker(view)
    for isLast in [false, true] {
      try element(.pickerUdi, in: view).activate()
      try await HostedView.wait(for: "the sender") {
        view.elements.contains { $0.identifier == L10nKey.linkRow.rawValue }
      }
      #expect(try element(.linkRow, in: view).label.contains("udi.no"))
      if isLast { break }
      try element(.pickerBack, in: view).activate()
      try await HostedView.wait(for: "the list") {
        view.elements.contains { $0.identifier == L10nKey.pickerHeading.rawValue }
      }
    }
    #expect(model.counters.total(.contactTaps) == 0)
    try element(.linkRow, in: view).activate()
    #expect(model.counters.total(.contactTaps) == 1)
    try await HostedView.wait(for: "the page") { view.sheet?.presentedViewController != nil }
    view.sheet?.dismiss(animated: false)
    try await HostedView.wait(for: "the picker") {
      view.sheet != nil && view.sheet?.presentedViewController == nil
    }
    try element(.sheetClose, in: view).activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    #expect(model.path == [.result])
    #expect(names(view).contains("low.heading.a"))
  }

  /// The page dialog of the scanner (`PageChoice`) lost a tap that came while it was still going
  /// away. The button is pressed at every moment after Close.
  @Test(arguments: [0, 1, 50, 150, 250, 350, 450, 600, 900])
  func thePickerOpensAgainRightAfterClose(milliseconds: Int) async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    let button = try element(.lowPickSender, in: view)
    for _ in 1...2 {
      // A double tap opens one picker.
      button.activate()
      button.activate()
      try await HostedView.wait(for: "the picker") { isPickerShown(view) }
      try element(.sheetClose, in: view).activate()
      if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
      button.activate()
      try await staysOpenAndCloses(view)
    }
  }

  /// The system closes the sheet for a swipe and a scrub, and tells of it later than Close does.
  /// The button is pressed from the first moment in which a finger reaches it.
  @Test(arguments: [0, 10, 30, 60, 100, 200, 400])
  func thePickerOpensAgainRightAfterASwipe(milliseconds: Int) async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    let button = try element(.lowPickSender, in: view)
    let (x, y) = (button.frame.midX, button.frame.midY)
    func isReached() -> Bool {
      guard let screen = view.navigation?.view else { return false }
      return view.touched(x: x, y: y)?.isDescendant(of: screen) == true
    }
    #expect(isReached())
    for _ in 1...2 {
      button.activate()
      try await HostedView.wait(for: "the slide") { view.sheet != nil }
      // From here on the button cannot be pressed twice.
      #expect(!isReached())
      try await HostedView.wait(for: "the picker") { isPickerShown(view) }
      #expect(!isReached())
      #expect(try element(.pickerHeading, in: view).escape())
      while !isReached() { try await Task.sleep(for: .milliseconds(1)) }
      if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
      button.activate()
      try await staysOpenAndCloses(view)
    }
  }

  /// A late word about the first closing must not close the second picker, nor open a third.
  private func staysOpenAndCloses(_ view: HostedView) async throws {
    try await HostedView.wait(for: "the picker again") { isPickerShown(view) }
    try await Task.sleep(for: .milliseconds(1200))
    #expect(isPickerShown(view))
    try element(.sheetClose, in: view).activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await Task.sleep(for: .milliseconds(300))
    #expect(view.sheet == nil)
  }

  /// VoiceOver and code can press a button that a sheet covers. The picker that is closed after
  /// that stays closed.
  @Test func aTapUnderThePickerIsForgotten() async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    let button = try element(.lowPickSender, in: view)
    button.activate()
    try await HostedView.wait(for: "the picker") { isPickerShown(view) }
    button.activate()
    try await Task.sleep(for: .milliseconds(300))
    #expect(isPickerShown(view))
    try element(.sheetClose, in: view).activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil }
    try await Task.sleep(for: .milliseconds(1200))
    #expect(view.sheet == nil)
    // And it opens again on a tap.
    button.activate()
    try await staysOpenAndCloses(view)
  }

  @Test func aSheetIsAwaitedOnlyUntilItIsClosed() {
    var sheet = SheetOpening()
    sheet.open()
    sheet.hasCome = true
    sheet.open()
    sheet.close()
    sheet.hasGone()
    #expect(!sheet.isOpen)
    // Closed by the system, and pressed on its way out.
    sheet.open()
    sheet.hasCome = true
    sheet.open()
    sheet.isOpen = false
    sheet.hasGone()
    #expect(sheet.isOpen)
    // Closed by its button, and pressed on its way out.
    sheet.close()
    sheet.open()
    sheet.hasGone()
    #expect(sheet.isOpen)
  }

  /// Also while the sheet still slides in.
  @Test(arguments: [true, false])
  func thePickerEndsWithItsLetter(isOpen: Bool) async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    try element(.lowPickSender, in: view).activate()
    if isOpen {
      try await HostedView.wait(for: "the picker") { isPickerShown(view) }
    } else {
      try await HostedView.wait(for: "the slide") { view.sheet?.isBeingPresented == true }
    }
    model.endSession()
    try await HostedView.wait(for: "the start screen") {
      view.sheet == nil && view.navigation?.viewControllers.count == 1 && !isMoving(view)
    }
    // It does not come with the next letter.
    try await bringNextResult(of: nil, to: model, in: view)
    #expect(names(view).contains("low.pick_sender"))
    try await Task.sleep(for: .milliseconds(700))
    #expect(view.sheet == nil)
  }

  // MARK: The way out

  @Test func eachButtonIsOneStep() async throws {
    // Twice Done.
    var model = try await finishedModel(Self.low())
    var view = try await shown(model)
    var (scan, done) = try (element(.lowScanAgain, in: view), element(.resultDone, in: view))
    done.activate()
    done.activate()
    #expect(model.session == nil && model.path == [] && !model.showsScanner)

    // Done, then Scan again.
    model = try await finishedModel(Self.low())
    view = try await shown(model)
    (scan, done) = try (element(.lowScanAgain, in: view), element(.resultDone, in: view))
    let scans = model.counters.total(.scans)
    done.activate()
    scan.activate()
    #expect(model.session == nil && model.counters.total(.scans) == scans)

    // Twice Scan again: one new letter. Then Done, which was for the old one.
    model = try await finishedModel(Self.low())
    view = try await shown(model)
    (scan, done) = try (element(.lowScanAgain, in: view), element(.resultDone, in: view))
    let before = model.counters.total(.scans)
    scan.activate()
    let next = try #require(model.session)
    #expect(next.step == .scanning && next.pages.isEmpty && next.result == nil)
    scan.activate()
    done.activate()
    #expect(model.session === next && next.step == .scanning)
    #expect(model.counters.total(.scans) == before + 1)
  }

  @Test func scanAgainOpensTheScannerInTheApp() async throws {
    let model = try await finishedModel(Self.low())
    let view = try await app(model)
    let button = try element(.lowScanAgain, in: view)
    button.activate()
    button.activate()
    try await HostedView.wait(for: "the scanner") {
      labels(view).contains(TestScanner.label) && view.navigation?.viewControllers.count == 1
        && !isMoving(view)
    }
    #expect(model.showsScanner)
  }

  // MARK: The other sheets

  private func isShown(_ key: L10nKey, over view: HostedView) -> Bool {
    view.sheet != nil && !isMoving(view)
      && view.elements.contains { $0.identifier == key.rawValue }
  }

  /// By itself with the first result of a phone, sure or not, and at any time on a tap.
  @Test(arguments: [true, false])
  func theAISheetComesByItselfOnce(isPartial: Bool) async throws {
    let explanation = isPartial ? Self.partial() : Self.low()
    let model = try await finishedModel(explanation, aiSheetSeen: false)
    let view = try await app(model)
    try await HostedView.wait(for: "the sheet") { isShown(.aisheetCta, over: view) }
    #expect(!model.settings.aiSheetSeen)
    try element(.aisheetCta, in: view).activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil && model.settings.aiSheetSeen }
    try element(.resultDisclosure, in: view).activate()
    try await HostedView.wait(for: "the sheet on a tap") { isShown(.aisheetCta, over: view) }
    try element(.aisheetCta, in: view).activate()
    try await HostedView.wait(for: "its end") { view.sheet == nil }

    model.endSession()
    try await atRest(view)
    try await bringNextResult(of: explanation, to: model, in: view)
    try await Task.sleep(for: .milliseconds(1500))
    #expect(view.sheet == nil)
  }

  @Test(arguments: [true, false])
  func thePillOpensTheLettersText(isPartial: Bool) async throws {
    let model = try await finishedModel(isPartial ? Self.partial() : Self.low())
    let view = try await app(model)
    #expect(model.counters.total(.letterTextViewed) == 0)
    for _ in 1...2 {
      try element(.originalPill, in: view).activate()
      try await HostedView.wait(for: "the text") { isShown(.fulltextHeading, over: view) }
      #expect(model.counters.total(.letterTextViewed) == 1)
      try element(.fulltextClose, in: view).activate()
      try await HostedView.wait(for: "its end") { view.sheet == nil }
    }
  }

  /// Whether anything is on the paper of the sheet, on its way too.
  private func isDrawn(on sheet: UIViewController) throws -> Bool {
    let view = try #require(sheet.view)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    let paper = view.bounds.insetBy(dx: 20, dy: 40).integral
    let image = UIGraphicsImageRenderer(bounds: paper, format: format).image { _ in
      view.drawHierarchy(in: view.bounds, afterScreenUpdates: false)
    }
    return Set(try #require(image.cgImage?.dataProvider?.data as Data?)).count > 16
  }

  /// In the app the screen itself is another one as soon as the letter is gone, so the sheet loses
  /// the view that opened it.
  @Test(arguments: [true, false])
  func nothingOfTheLetterStaysInItsSheet(isPartial: Bool) async throws {
    let model = try await finishedModel(isPartial ? Self.partial() : Self.low())
    let view = try await app(model)
    try element(.originalPill, in: view).activate()
    try await HostedView.wait(for: "the text") { isShown(.fulltextHeading, over: view) }
    let lines = ModelDriver.letter.components(separatedBy: "\n").filter(\.hasWords)
    func isRead() -> Bool {
      labels(view).contains { label in lines.contains { label.contains($0) } }
    }
    #expect(isRead())
    #expect(try isDrawn(on: #require(view.sheet)))
    model.endSession()
    let start = ContinuousClock.now
    try await Task.sleep(for: .milliseconds(1))
    var (read, drawn) = ([Bool](), [Bool]())
    while let sheet = view.sheet, ContinuousClock.now < start + .seconds(10) {
      read.append(isRead())
      if ContinuousClock.now > start + .milliseconds(120) { drawn.append(try isDrawn(on: sheet)) }
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(view.sheet == nil)
    #expect(!read.isEmpty && !drawn.isEmpty)
    #expect(!read.contains(true), "\(read.count { $0 }) of \(read.count)")
    #expect(!drawn.contains(true), "\(drawn.count { $0 }) of \(drawn.count)")
    try await HostedView.wait(for: "the start screen") {
      view.navigation?.viewControllers.count == 1 && !isMoving(view)
    }
  }

  // MARK: Which screen, and none

  @Test func theAppShowsTheScreenOfTheAnswer() async throws {
    let model = try await finishedModel(nil)
    let view = try await app(model)
    #expect(names(view).contains("low.heading.a"))
    for (explanation, heading) in [
      (Self.partial(), "low.heading.b"), (RunningExample.explanation, nil),
      (Self.low(), "low.heading.a"),
    ] as [(LetterExplanation?, String?)] {
      model.endSession()
      try await HostedView.wait(for: "the start screen") {
        view.navigation?.viewControllers.count == 1 && !isMoving(view)
      }
      try await bringNextResult(of: explanation, to: model, in: view)
      #expect(names(view).contains("original.pill"))
      #expect(names(view).filter { $0.hasPrefix("low.heading") } == [heading].compactMap(\.self))
      // The question about the explanation belongs to a sure result.
      #expect(names(view).contains("feedback.question") == (heading == nil))
    }
  }

  /// The model lets go of the letter at once, and the screen still slides out for half a second. A
  /// sure answer is not for this screen.
  @Test func withoutALetterItIsBlank() async throws {
    let model = try await finishedModel(Self.low())
    let view = try await HostedView(on: Self.tall()) {
      VStack {
        LowConfidenceView(model: model)
        Text(verbatim: "under it")
      }
    }
    #expect(view.elements.count > 10)
    model.endSession()
    try await HostedView.wait(for: "the empty screen") { labels(view) == ["under it"] }

    model.startScan()
    try await driver.advance(model, to: .finished)
    #expect(model.session?.result?.variant == .result)
    let sure = try await HostedView(on: Self.tall()) {
      VStack {
        LowConfidenceView(model: model)
        Text(verbatim: "under it")
      }
    }
    #expect(labels(sure) == ["under it"])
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
    let unsure: [UncertainField] = [.sender, .letterType, .letterDate, .contact]
    let states: [(String, LetterExplanation?)] = [
      ("A", Self.low { $0.uncertainFields = unsure }),
      ("A, link", Self.low { $0.contact = Self.noContact }),
      ("A, nothing", nil),
      ("B", Self.partial { $0.uncertainFields = unsure }),
      (
        "B, nothing",
        Self.partial {
          $0.contact = Self.noContact
          $0.officialLink = Self.noLink
        }
      ),
    ]
    for (name, explanation) in states {
      for language in AppLanguage.allCases {
        let shown = ShownLayouts()
        let view = try await HostedView(
          language: language, textSize: UIContentSizeCategory(textSize), on: screen
        ) {
          Page(explanation: explanation, savedOn: .now, language: language)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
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
