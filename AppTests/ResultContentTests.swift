import DocumentText
import Foundation
import LetterPipeline
import LetterSchema
import Redaction
import Testing

@testable import Brevhjelp

/// What the result shows for an answer. A deadline is shown as found only with the sentence it
/// comes from (guardrail 3), whatever the answer says.
@MainActor
struct ResultContentTests {
  private static let quote = RunningExample.explanation.deadlineSourceQuote!
  private static let dateLine = RunningExample.explanation.letterDateSourceQuote!
  nonisolated private static let blanks = ["", " \n", "\u{200B}\u{A0}", "«»."]

  /// With the variant that the answer itself leads to, unless one is given.
  private func content(
    _ explanation: LetterExplanation, _ variant: ResultVariant? = nil,
    in language: AppLanguage? = nil, app: AppLanguage = .en
  ) -> ResultContent {
    ResultContent.make(
      explanation, variant: variant ?? LetterPipeline.variant(of: explanation),
      explanationLanguage: language ?? app, l10n: LocalizationController(language: app))
  }

  private func content(
    app: AppLanguage = .en, _ change: (inout RunningExample.Draft) -> Void
  ) -> ResultContent {
    content(RunningExample.with(change), .result, app: app)
  }

  private func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    LocalizationController(language: .en).text(key, arguments: arguments)
  }

  private struct Answer {
    let id: String
    let explanation: LetterExplanation
    var variant: ResultVariant { LetterPipeline.variant(of: explanation) }
  }

  /// The expected answers of L01 to L20.
  private func answers() throws -> [Answer] {
    try LetterFixtures.ids.map { id in
      Answer(
        id: id,
        explanation: try JSONDecoder().decode(
          LetterExplanation.self, from: LetterFixtures.load(id).json))
    }
  }

  // MARK: The deadline

  @Test func foundDeadlineCarriesQuote() {
    #expect(
      content(RunningExample.explanation).banner
        == .found(date: "23 January 2027", quote: Self.quote, anchorQuote: Self.dateLine))
    let absolute = content {
      $0.deadlineBasis = .absolute
      $0.deadlineSourceQuote = "Fristen for å klage er 23.01.2027."
    }
    #expect(
      absolute.banner
        == .found(
          date: "23 January 2027", quote: "Fristen for å klage er 23.01.2027.", anchorQuote: nil))
  }

  @Test(arguments: ResultContentTests.blanks as [String?] + [nil])
  func dateWithoutQuoteIsNeverFound(quote: String?) {
    for basis in [DeadlineBasis.absolute, .relativeAnchored] {
      let content = content {
        $0.deadlineBasis = basis
        $0.deadlineSourceQuote = quote
      }
      #expect(content.banner == .notFound)
    }
  }

  /// The date was counted from a line that nobody can see.
  @Test(arguments: ResultContentTests.blanks as [String?] + [nil])
  func anchoredDateWithoutTheLettersDateIsNeverFound(anchor: String?) {
    #expect(content { $0.letterDateSourceQuote = anchor }.banner == .notFound)
  }

  /// Without one of these two nobody knows how the date follows from the sentence.
  @Test(arguments: [nil, .relativeUnanchored] as [DeadlineBasis?])
  func dateThatDoesNotFollowFromItsQuoteIsNeverFound(basis: DeadlineBasis?) {
    #expect(content { $0.deadlineBasis = basis }.banner == .notFound)
  }

  @Test(arguments: [nil, "", "2027-02-30", "23.01.2027", "2027-1-23", "snart"] as [String?])
  func noRealDayIsNotFound(deadline: String?) {
    #expect(content { $0.deadline = deadline }.banner == .notFound)
  }

  /// Guardrail 3 for every letter, whole and with each part of its proof taken away, in every
  /// variant and language.
  @Test func noLetterShowsADateWithoutItsSentence() throws {
    var found: [String] = []
    for answer in try answers() {
      let original = RunningExample.Draft(answer.explanation)
      var withoutQuote = original
      withoutQuote.deadlineSourceQuote = nil
      var withoutBasis = original
      withoutBasis.deadlineBasis = nil
      var withoutAnchor = original
      withoutAnchor.letterDateSourceQuote = nil
      for language in AppLanguage.allCases {
        let l10n = LocalizationController(language: language)
        for variant in [ResultVariant.result, .lowConfidenceA, .lowConfidenceB] {
          for draft in [original, withoutQuote, withoutBasis, withoutAnchor] {
            let explanation = draft.explanation
            let banner = content(explanation, variant, app: language).banner
            guard case .found(let date, let quote, let anchorQuote) = banner else { continue }
            #expect(variant == .result, "\(answer.id)")
            #expect(date == explanation.deadline.flatMap(l10n.date(iso:)), "\(answer.id)")
            #expect(quote.hasWords && quote == explanation.deadlineSourceQuote, "\(answer.id)")
            switch explanation.deadlineBasis {
            case .absolute: #expect(anchorQuote == nil, "\(answer.id)")
            case .relativeAnchored:
              #expect(
                anchorQuote?.hasWords == true && anchorQuote == explanation.letterDateSourceQuote,
                "\(answer.id)")
            case .relativeUnanchored, nil: Issue.record("\(answer.id) has no basis")
            }
          }
          for draft in [withoutQuote, withoutBasis] {
            #expect(!isFound(content(draft.explanation, variant, app: language)), "\(answer.id)")
          }
        }
      }
      if isFound(content(answer.explanation)) { found.append(answer.id) }
    }
    // The letters that have a deadline still show it.
    #expect(
      found == [
        "L02", "L03", "L04", "L06", "L07", "L08", "L10", "L11", "L12", "L14", "L15", "L16", "L19",
      ])
  }

  private func isFound(_ content: ResultContent) -> Bool {
    if case .found = content.banner { true } else { false }
  }

  // MARK: The languages

  @Test func switchingChangesOnlySummaryAndItems() {
    func shown(_ language: AppLanguage) -> ResultContent {
      content(RunningExample.mediumExplanation, in: language, app: .so)
    }
    func others(_ content: ResultContent) -> ResultContent {
      ResultContent(
        senderLine: content.senderLine, summary: "", banner: content.banner,
        items: content.items.map { .init(text: "", quote: $0.quote, isUncertain: $0.isUncertain) },
        contact: content.contact, link: content.link)
    }
    let explanation = RunningExample.mediumExplanation
    #expect(shown(.so).summary == explanation.summarySo)
    #expect(shown(.nb).summary == explanation.summaryNbEasy)
    #expect(shown(.en).summary == explanation.summaryEn)
    #expect(shown(.so).items.map(\.text) == explanation.whatToDo.map(\.textSo))
    #expect(shown(.nb).items.map(\.text) == explanation.whatToDo.map(\.textNbEasy))
    #expect(shown(.en).items.map(\.text) == explanation.whatToDo.map(\.textEn))
    #expect(others(shown(.so)) == others(shown(.nb)))
    #expect(others(shown(.so)) == others(shown(.en)))
    #expect(shown(.so).items.count == 3)
  }

  @Test(arguments: [
    (AppLanguage.so, "[lambar waa la saaray]"), (.nb, "[nummer fjernet]"),
    (.en, "[number removed]"),
  ])
  func numberRemovedIsLocalised(language: AppLanguage, mark: String) {
    let explanation = RunningExample.with {
      $0.summarySo = "Konto [number removed]."
      $0.summaryNbEasy = $0.summarySo
      $0.summaryEn = $0.summarySo
      $0.whatToDo = [
        WhatToDo(
          textSo: "KID [number removed]", textNbEasy: "KID [number removed]",
          textEn: "KID [number removed]", sourceQuote: "Bruk KID [number removed] når du betaler.",
          uncertain: false)
      ]
    }
    for app in AppLanguage.allCases {
      let content = content(explanation, in: language, app: app)
      #expect(content.summary == "Konto \(mark).")
      #expect(content.items.map(\.text) == ["KID \(mark)"])
      // A quote is the letter's own words.
      #expect(content.items.map(\.quote) == ["Bruk KID [number removed] når du betaler."])
    }
  }

  @Test func theSummaryIsReadParagraphByParagraph() {
    #expect(content(RunningExample.explanation, in: .nb).paragraphs.count == 3)
    #expect(
      content { $0.summaryEn = "\n One. \r\n\n \u{A0}\n Two.\nThree.\n" }.paragraphs
        == ["One.", "Two.", "Three."])
  }

  // MARK: Who sent it, and what it is

  @Test func aSureSenderAndTypeAreOneSentence() {
    #expect(
      content(RunningExample.explanation).senderLine
        == .sentence("From NAV. This is a decision (vedtak)."))
    #expect(
      content(RunningExample.explanation, in: .nb, app: .so).senderLine
        == .sentence("Waxaa soo diray NAV. Tani waa go'aan (vedtak)."))
  }

  @Test(
    arguments: [
      ([.sender], true, false), ([.letterType], false, true), ([.sender, .letterType], true, true),
    ] as [([UncertainField], Bool, Bool)])
  func uncertainSenderSplitsTheLine(fields: [UncertainField], sender: Bool, type: Bool) {
    #expect(
      content { $0.uncertainFields = fields }.senderLine
        == .rows([
          .init(label: "From", value: "NAV", isUncertain: sender),
          .init(label: "Letter type", value: "a decision (vedtak)", isUncertain: type),
        ]))
  }

  /// The line has nothing to say about these.
  @Test func otherUncertainFieldsLeaveTheLineWhole() {
    #expect(
      content { $0.uncertainFields = [.letterDate, .contact] }.senderLine
        == .sentence("From NAV. This is a decision (vedtak)."))
  }

  /// A claim without a sentence of the letter behind it is one to check, also when the answer
  /// does not say so.
  @Test func aClaimWithoutItsQuoteIsUncertain() {
    let type = content { $0.letterTypeSourceQuote = nil }
    #expect(
      type.senderLine
        == .rows([
          .init(label: "From", value: "NAV", isUncertain: false),
          .init(label: "Letter type", value: "a decision (vedtak)", isUncertain: true),
        ]))
    // "We are not sure of the type" claims nothing.
    let unknown = content {
      $0.letterType = .annet
      $0.letterTypeSourceQuote = nil
    }
    #expect(
      unknown.senderLine == .sentence("From NAV. This is a letter; we are not sure of the type."))
  }

  @Test(arguments: ResultContentTests.blanks as [String?] + [nil])
  func noSenderSaysNotFound(sender: String?) {
    let content = content {
      $0.sender = sender
      $0.uncertainFields = [.sender]
    }
    #expect(
      content.senderLine
        == .rows([
          .init(label: "From", value: nil, isUncertain: false),
          .init(label: "Letter type", value: "a decision (vedtak)", isUncertain: false),
        ]))
    // No "Contact ." either.
    guard case .found(nil, _, _, _, _) = content.contact else {
      Issue.record("the contact block has a heading")
      return
    }
  }

  /// P158: a name that no sentence of the letter proves is free text of the AI. The line is that
  /// of a letter without a sender, whether or not the answer marks the name: the row "From" stays
  /// and says that nothing was found (P186).
  @Test(arguments: ResultContentTests.blanks as [String?] + [nil])
  func anUnprovenNameIsNotShown(quote: String?) {
    for fields in [[], [.sender]] as [[UncertainField]] {
      let content = content {
        $0.sender = "CANARY-7Q4Z-NOT-LETTER"
        $0.senderSourceQuote = quote
        $0.uncertainFields = fields
      }
      #expect(
        content.senderLine
          == .rows([
            .init(label: "From", value: nil, isUncertain: false),
            .init(label: "Letter type", value: "a decision (vedtak)", isUncertain: false),
          ]))
      guard case .found(nil, _, _, _, _) = content.contact else {
        Issue.record("the contact block has a heading")
        return
      }
    }
  }

  @Test(arguments: AppLanguage.allCases)
  func theRowOfAnUnprovenSenderIsInTheAppsLanguage(language: AppLanguage) {
    let l10n = LocalizationController(language: language)
    let line = content(app: language) { $0.senderSourceQuote = nil }.senderLine
    guard case .rows(let rows) = line else {
      Issue.record("no rows")
      return
    }
    #expect(
      rows.first
        == .init(label: l10n.text(.reviewLabelSender), value: nil, isUncertain: false))
    #expect(rows.count == 2)
  }

  /// P158 takes nothing from these: each name in them has its sentence, also after the guard.
  @Test func everyLettersNameIsProven() throws {
    for id in LetterFixtures.ids {
      let letter = try LetterFixtures.load(id)
      let page = RecognizedPage(
        number: 1, lines: [TextLine(string: letter.text, boundingBox: .zero, confidence: 1)])
      let text = RedactionEngine(rules: [NorwegianIDRule()])
        .redact(try RecognizedDocument(pages: [page])).text
      let answer = QuoteGuard.apply(
        to: try JSONDecoder().decode(LetterExplanation.self, from: letter.json), text: text)
      #expect(answer.sender == nil || answer.senderSourceQuote?.hasWords == true, "\(id)")
    }
  }

  @Test func everyTypeHasItsWords() {
    let words = LetterType.allCases.map { type in
      content {
        $0.letterType = type
        $0.uncertainFields = [.letterType]
      }.senderLine
    }
    let labels = [
      "a decision (vedtak)", "a notice (varsel)", "a request for payment (krav)",
      "information (informasjon)", "an invitation to a meeting or appointment (innkalling)",
      "a letter; we are not sure of the type",
    ]
    #expect(
      words
        == labels.map {
          .rows([
            .init(label: "From", value: "NAV", isUncertain: false),
            .init(label: "Letter type", value: $0, isUncertain: true),
          ])
        })
  }

  // MARK: What the letter says

  @Test func itemBadge() {
    #expect(
      content(RunningExample.mediumExplanation).items.map(\.isUncertain) == [false, true, false])
    #expect(
      content(RunningExample.explanation).items.map(\.isUncertain) == [false, false, false])
  }

  /// The screen says `result.asks.none` when there are no items.
  @Test func noItemsShowsSentence() {
    #expect(content(RunningExample.informationExplanation).items == [])
    #expect(text(.resultAsksNone) == "We found no request in this letter.")
  }

  /// Nobody could check it against the letter.
  @Test(arguments: ResultContentTests.blanks)
  func aClaimAboutTheLetterNeedsItsQuote(quote: String) {
    let content = content {
      $0.whatToDo[1] = WhatToDo(
        textSo: "so", textNbEasy: "nb", textEn: "en", sourceQuote: quote, uncertain: false)
    }
    #expect(
      content.items.map(\.text)
        == [RunningExample.explanation.whatToDo[0], RunningExample.explanation.whatToDo[2]]
        .map(\.textEn))
  }

  // MARK: The ways to the sender

  @Test func theNumberHasItsSentence() {
    let sentence = "Har du spørsmål, kan du ringe oss på 12 34 56 78."
    #expect(
      content(RunningExample.explanation).contact
        == .found(
          sender: "NAV", phone: "12 34 56 78", tel: URL(string: "tel:12345678")!, quote: sentence,
          isUncertain: false))
    #expect(
      content(RunningExample.mediumExplanation).contact
        == .found(
          sender: "NAV", phone: "12 34 56 78", tel: URL(string: "tel:12345678")!, quote: sentence,
          isUncertain: true))
  }

  /// Nothing at all, only an e-mail address (R11), numbers that nothing can call, and a number
  /// without its sentence.
  @Test(arguments: [
    Contact(phone: nil, email: nil, sourceQuote: nil),
    Contact(phone: nil, email: "post@example.com", sourceQuote: "Skriv til post@example.com."),
    Contact(phone: "*21*12345678#", email: nil, sourceQuote: "Ring *21*12345678#."),
    Contact(phone: "12 34", email: nil, sourceQuote: "Ring 12 34 for hjelp."),
    Contact(phone: "", email: nil, sourceQuote: "Ring oss."),
    Contact(phone: "12 34 56 78", email: nil, sourceQuote: nil),
    Contact(phone: "12 34 56 78", email: nil, sourceQuote: " \n"),
  ])
  func noPhoneIsNotFound(contact: Contact) {
    #expect(content { $0.contact = contact }.contact == .notFound(sender: "NAV"))
  }

  /// R10 and P18: no "Contact NAV" when nothing in the letter says that it is from NAV.
  @Test(arguments: ResultContentTests.blanks as [String?] + [nil])
  func anUnprovenSenderIsNotInTheHeading(quote: String?) {
    let content = content {
      $0.senderSourceQuote = quote
      $0.contact = Contact(phone: nil, email: nil, sourceQuote: nil)
    }
    #expect(content.contact == .notFound(sender: nil))
  }

  @Test func theLinkIsAKeyOfTheList() {
    #expect(content(RunningExample.explanation).link == .navNo)
    #expect(content { $0.officialLink = OfficialLink(domain: nil, url: nil) }.link == nil)
  }

  /// P149: a website names an office, so it needs what a name needs, in every variant.
  @Test(arguments: [ResultVariant.result, .lowConfidenceA, .lowConfidenceB])
  func theLinkNeedsAProvenSender(variant: ResultVariant) {
    func link(_ change: (inout RunningExample.Draft) -> Void) -> DomainKey? {
      content(RunningExample.with(change), variant).link
    }
    #expect(link { _ in } == .navNo)
    #expect(link { $0.uncertainFields = [.sender] } == .navNo)
    for blank in Self.blanks as [String?] + [nil] {
      #expect(link { $0.sender = blank } == nil)
      #expect(link { $0.senderSourceQuote = blank } == nil)
    }
  }

  // MARK: Quotes

  /// As the lines of the letter break it: on the screen it has lines of its own.
  @Test func quotesAreShownOnTheirOwnLines() {
    let contact = "Har du spørsmål,\nkan du ringe  oss på\u{A0}12 34 56 78."
    let content = content {
      $0.sender = "NAV\nArbeid og  ytelser"
      $0.deadlineSourceQuote = " Klagefristen er 6 uker\n fra datoen\tpå dette brevet. "
      $0.letterDateSourceQuote = "Dato:\n12.12.2026"
      $0.contact = Contact(phone: "12 34 56 78", email: nil, sourceQuote: contact)
      $0.whatToDo[0] = WhatToDo(
        textSo: "so", textNbEasy: "nb", textEn: "en", sourceQuote: "Du har rett\r\ntil å klage",
        uncertain: false)
    }
    #expect(
      content.senderLine == .sentence("From NAV Arbeid og ytelser. This is a decision (vedtak)."))
    #expect(
      content.banner
        == .found(date: "23 January 2027", quote: Self.quote, anchorQuote: Self.dateLine))
    #expect(
      content.contact
        == .found(
          sender: "NAV Arbeid og ytelser", phone: "12 34 56 78",
          tel: URL(string: "tel:12345678")!,
          quote: "Har du spørsmål, kan du ringe oss på 12 34 56 78.", isUncertain: false))
    #expect(content.items[0].quote == "Du har rett til å klage")
  }

  // MARK: The other variants

  /// B: no date is known, whatever the answer says.
  @Test func lowConfidenceBNamesNoDate() {
    let explanation = RunningExample.explanation
    let content = content(explanation, .lowConfidenceB)
    #expect(content.banner == .uncertain(sender: "NAV"))
    #expect(content.senderLine == .sentence("From NAV. This is a decision (vedtak)."))
    #expect(content.summary == explanation.summaryEn)
    #expect(content.items.count == 3)
  }

  /// A: only what the letter itself proves. The answer was not understood.
  @Test func lowConfidenceAExplainsNothing() {
    let content = content(RunningExample.explanation, .lowConfidenceA)
    #expect(
      content.senderLine == .rows([.init(label: "From", value: "NAV", isUncertain: false)]))
    #expect(content.summary == "")
    #expect(content.paragraphs == [])
    #expect(content.items == [])
    #expect(content.banner == .notFound)
    #expect(content.link == .navNo)
    guard case .found = content.contact else {
      Issue.record("the number is in the letter")
      return
    }
    let unproven = RunningExample.with { $0.senderSourceQuote = nil }
    #expect(self.content(unproven, .lowConfidenceA).senderLine == .rows([]))
  }

  // MARK: All letters

  @Test func everyLetterRenders() throws {
    let results = try answers().filter { $0.variant == .result }
    #expect(results.count == 17)
    for answer in results {
      for language in AppLanguage.allCases {
        let content = content(answer.explanation, in: language, app: language)
        var texts = [content.summary] + content.items.flatMap { [$0.text, $0.quote] }
        #expect(!content.paragraphs.isEmpty, "\(answer.id)")
        #expect(content.items.count == answer.explanation.whatToDo.count, "\(answer.id)")
        switch content.senderLine {
        case .sentence(let sentence): texts.append(sentence)
        case .rows(let rows): texts += rows.flatMap { [$0.label, $0.value ?? ""] }
        }
        switch content.banner {
        case .found(let date, let quote, let anchorQuote):
          texts += [date, quote, anchorQuote ?? quote]
        case .notFound: #expect(answer.explanation.letterType == .informasjon, "\(answer.id)")
        case .uncertain: Issue.record("\(answer.id) is not a sure result")
        }
        switch content.contact {
        case .found(let sender, let phone, _, let quote, _):
          texts += [sender ?? "", phone, quote]
        case .notFound(let sender):
          texts.append(sender ?? "")
          #expect(answer.id == "L12")
        }
        #expect(texts.filter { !$0.hasWords } == [], "\(answer.id) \(language)")
      }
    }
  }

  /// Nothing about the letter in a log, a crash report or a dump.
  @Test func itNamesNothingOfTheLetter() {
    let content = content(RunningExample.mediumExplanation)
    var dumped = ""
    dump(content, to: &dumped)
    dump(content.items, to: &dumped)
    dump(content.senderLine, to: &dumped)
    guard case .rows(let rows) = content.senderLine else {
      Issue.record("no rows")
      return
    }
    dump(rows, to: &dumped)
    let written =
      [
        dumped, "\(content)", "\(content.items)", "\(content.senderLine)", "\(rows)",
        String(reflecting: content), String(reflecting: content.items),
        String(reflecting: content.senderLine), String(reflecting: rows),
      ].joined()
    for word in ["NAV", "vedtak", "letter says", "Klagefristen", "12 34", "nav.no", "2027"] {
      #expect(!written.contains(word), "\(word)")
    }
  }
}
