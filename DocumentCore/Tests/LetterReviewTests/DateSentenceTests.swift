import CoreGraphics
import DocumentText
import Foundation
import Testing

@testable import LetterReview

/// Pages from the top down. An empty string is a paragraph gap: it is seen in the positions, and
/// no line of its own, as Vision reads a page.
private func document(_ pages: [[String]], hasPositions: Bool) throws -> RecognizedDocument {
  try RecognizedDocument(
    pages: pages.enumerated().map { index, lines in
      let step = 0.9 / CGFloat(lines.count + 1)
      return RecognizedPage(
        number: index + 1,
        lines: lines.enumerated().filter { !$0.element.isEmpty }.map { row, text in
          let box = CGRect(
            x: 0.1, y: 0.95 - step * CGFloat(row + 1), width: 0.8, height: step * 0.8)
          return TextLine(
            string: text, boundingBox: hasPositions ? box : .zero, confidence: 1)
        })
    })
}

private func sentence(_ pages: [[String]], hasPositions: Bool = false) throws -> Found<String>? {
  LetterReader.readBack(try document(pages, hasPositions: hasPositions)).dateSentence
}

/// The one sentence with a date that Text Review shows (P121).
@Suite struct DateSentenceTests {
  /// What the reader finds in each test letter, and whether it is sure; nil is "Not found".
  static let expected: [(id: String, sentence: String?, isSure: Bool)] = [
    ("L01", "Klagefristen er 6 uker fra du mottok vedtaket.", true),
    (
      "L02", "Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet.",
      true
    ),
    ("L03", "Tid: mandag 11. januar 2027 klokken 10.00", false),
    ("L04", "Betalingsfrist: 15.01.2027", true),
    ("L05", "Fra 1. februar 2027 går NAV over til en ny løsning for meldekort.", false),
    ("L06", "Fristen for å klage er 15. februar 2027.", true),
    ("L07", "Svarfrist: 12.01.2027", true),
    ("L08", "Forfall: 20.01.2027", false),
    ("L09", nil, false),
    ("L10", "Svarfrist for å takke ja: 05.01.2027.", true),
    ("L11", "Forfallsdato: 05.02.2027", false),
    ("L12", "Oppstartssamtalen er tirsdag 19. januar 2027 kl. 10.00.", false),
    ("L13", "Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket.", true),
    ("L14", "Du kan uttale deg innen 14 dager fra datoen på dette brevet.", true),
    ("L15", "Oppmøte: mandag 11. januar 2027 kl. 09.30", false),
    ("L16", "Klagefristen er 31.01.2027.", true),
    ("L17", "Fra 1. januar 2027 begynner opptellingen av egenandeler på nytt.", false),
    ("L18", "Endringene gjelder fra 1. mars 2027.", false),
    (
      "L19",
      "Beløpet må betales innen 14 dager fra brevets dato til kontonummer 4506 07 10133 med KID "
        + "31129912477.", true
    ),
    ("L20", "Tilbudet gjelder til 31.01.2027 og kan ikke kombineres med andre tilbud.", false),
  ]

  @Test(arguments: expected.indices, [false, true])
  func everyTestLetter(index: Int, hasPositions: Bool) throws {
    let (id, wanted, isSure) = Self.expected[index]
    let found = try sentence(Self.letter(id), hasPositions: hasPositions)
    #expect(found?.value == wanted, "\(id)")
    #expect(found?.isSure ?? false == isSure, "\(id)")
  }

  /// The pages of a letter in `LetterSchemaTests`, with its empty lines.
  private static func letter(_ id: String) throws -> [[String]] {
    let folder = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../LetterSchemaTests/Letters")
    let file = try #require(
      try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .first { $0.lastPathComponent.hasPrefix(id + "-") })
    let text = try String(contentsOf: file, encoding: .utf8)
    let start = try #require(text.range(of: "## Letter text (as recognised)\n"))
    let end = try #require(
      text.range(of: "\n## Expected output", range: start.upperBound..<text.endIndex))
    var pages: [[String]] = [[]]
    for line in text[start.upperBound..<end.lowerBound].components(separatedBy: "\n") {
      if line == PageMarker.literal(page: pages.count + 1) {
        pages.append([])
      } else {
        pages[pages.count - 1].append(line)
      }
    }
    return pages
  }

  // MARK: Hard cases

  static let head = [
    "NAV", "Postboks 1001, 0001 Oslo", "", "Hodan", "Eksempelveien 1", "0001 Oslo", "",
    "Dato: 10.12.2026", "Saksnummer: SAK-2026-TEST-01", "",
  ]

  @Test(arguments: [false, true])
  func aTableOfPayments(hasPositions: Bool) throws {
    let table = [
      "Nedbetalingsplan", "Termin Forfall Beløp", "Termin 1 15.01.2027 1 000 kr",
      "Termin 2 15.02.2027 1 000 kr", "Termin 3 15.03.2027 1 000 kr",
    ]
    // Without a sentence about a time limit, the first row.
    #expect(
      try sentence([Self.head + table], hasPositions: hasPositions)?.value
        == "Termin 1 15.01.2027 1 000 kr")
    let after = ["", "Du må betale første termin innen 15.01.2027. Bruk KID-nummeret."]
    #expect(
      try sentence([Self.head + table + after], hasPositions: hasPositions)?.value
        == "Du må betale første termin innen 15.01.2027.")
  }

  @Test(arguments: [false, true])
  func aDeadlineOnPageTwo(hasPositions: Bool) throws {
    let found = try sentence(
      [
        Self.head + ["Vedtak om dagpenger", "", "Du får dagpenger fra 01.12.2026.", "Side 1 av 2"],
        [
          "Vår dato: 10.12.2026", "Klage", "Fristen for å klage er", "15. februar 2027. Hilsen NAV",
        ],
      ], hasPositions: hasPositions)
    #expect(found?.value == "Fristen for å klage er 15. februar 2027.")
    #expect(found?.isSure == true)
  }

  @Test(arguments: [false, true])
  func anAppointment(hasPositions: Bool) throws {
    let found = try sentence(
      [
        Self.head + [
          "Innkalling til time", "Time: 05.12.2026 kl. 12.00", "Sted: NAV Eksempel, 2. etasje",
          "Ta med legitimasjon.",
        ]
      ], hasPositions: hasPositions)
    #expect(found?.value == "Time: 05.12.2026 kl. 12.00")
    #expect(found?.isSure == false)
  }

  // MARK: Where a sentence ends

  @Test func aParagraphGapEndsASentence() throws {
    // As long as the lines beside it, so only its place tells that it is a heading.
    let page = [
      "Hva du må gjøre når du er uenig i vedtaket", "", "Du må klage innen 3 uker fra datoen på",
      "dette brevet.",
    ]
    #expect(
      try sentence([page], hasPositions: true)?.value
        == "Du må klage innen 3 uker fra datoen på dette brevet.")
  }

  @Test func aPageBorderEndsASentence() throws {
    #expect(
      try sentence([["Vi viser til saken"], ["Svar innen 05.01.2027."]])?.value
        == "Svar innen 05.01.2027.")
  }

  /// A line that is full goes on, also when the next one begins with a name.
  @Test(arguments: [false, true])
  func aNameAtTheStartOfALineDoesNotCutTheSentence(hasPositions: Bool) throws {
    let page = [
      "Du kan klage på vedtaket hvis du er uenig. Klagen må du sende til",
      "NAV Arbeid og ytelser innen 6 uker fra du mottok vedtaket.",
    ]
    #expect(
      try sentence([page], hasPositions: hasPositions)?.value
        == "Klagen må du sende til NAV Arbeid og ytelser innen 6 uker fra du mottok vedtaket.")
  }

  @Test func aFieldCanGoOnAndCanHaveItsValueOnTheNextLine() throws {
    #expect(
      try sentence([["Svarfrist: 12.01.2027 for deg som", "vil klage.", "Hilsen NAV"]])?.value
        == "Svarfrist: 12.01.2027 for deg som vil klage.")
    #expect(
      try sentence([["Betalingsfrist:", "15.01.2027", "KID:", "123"]])?.value
        == "Betalingsfrist: 15.01.2027")
  }

  @Test func aTimeOnTheNextLineBelongsToItsField() throws {
    #expect(
      try sentence([["Tid: mandag 11. januar 2027 klokken", "10.00", "Sted: NAV Eksempel"]])?.value
        == "Tid: mandag 11. januar 2027 klokken 10.00")
    #expect(
      try sentence([["Oppmøte: mandag 11. januar 2027 kl.", "09.30", "Sted: UDI"]])?.value
        == "Oppmøte: mandag 11. januar 2027 kl. 09.30")
  }

  @Test func theLastRowOfATableIsNoPartOfTheNextSentence() throws {
    let page = ["Renter 50,00 kr", "Å betale 1 650,00 kr", "Beløpet må betales innen 14 dager."]
    #expect(try sentence([page])?.value == "Beløpet må betales innen 14 dager.")
  }

  // MARK: Which one is shown

  @Test(arguments: [
    "Dato: 10.12.2026", "Vår dato: 10.12.2026", "Dato / Date: 10.12.2026",
    "Oslo, 10. desember 2026",
    "Oslo 10.12.2026", "Oslo, den 10.12.2026", "10.12.2026", "Fakturadato: 10.12.2026",
  ])
  func theLettersOwnDateIsNeverTheSentence(line: String) throws {
    #expect(try sentence([["NAV", "Hodan", line, "Vedtak", "Du får dagpenger."]]) == nil)
  }

  /// Two fields that were read as one line.
  @Test(arguments: [
    "Dato: 10.12.2026 Frist: 05.01.2027", "Referanse: SAK-2026-TEST-01 Svarfrist: 05.01.2027",
  ])
  func aTimeLimitBesideTheLettersDateIsShown(line: String) throws {
    #expect(try sentence([["NAV", "Hodan", line, "Vedtak", "Du får svar."]])?.value == line)
  }

  @Test func aDateOfBirthIsNeverTheSentence() throws {
    #expect(try sentence([["NAV", "Fødselsdato: 01.01.1990", "Vedtak", "Du får svar."]]) == nil)
  }

  /// The date of an appointment has the same label as the letter's own.
  @Test func anotherDateWithTheSameLabelIsShown() throws {
    let page = Self.head + ["Vi kaller deg inn til et møte.", "Dato: 11.01.2027", "Klokken: 10.00"]
    #expect(try sentence([page])?.value == "Dato: 11.01.2027")
  }

  @Test func aMisreadDeadlineCountsBeforeOtherDates() throws {
    let found = try sentence([["Du får penger fra 01.12.2026.", "Svar innen 31.02.2027."]])
    #expect(found?.value == "Svar innen 31.02.2027.")
    #expect(found?.isSure == false)
  }

  /// P122: what the office promises to do is not the reader's own time limit.
  @Test func aTimeLimitComesBeforeAPromise() throws {
    let page = ["Du får svar innen 3 uker.", "Klagefristen er 15.02.2027."]
    let found = try sentence([page])
    #expect(found?.value == "Klagefristen er 15.02.2027.")
    #expect(found?.isSure == true)
    #expect(try sentence([Array(page.prefix(1))])?.value == "Du får svar innen 3 uker.")
  }

  @Test func aMisreadDateWithInnenComesBeforeAGoodTimeLimit() throws {
    for page in [
      ["Du må svare innen 31.02.2027.", "Fristen for å klage er 01.03.2027."],
      ["Fristen for å klage er 01.03.2027.", "Du må svare innen 31.02.2027."],
    ] {
      let found = try sentence([page])
      #expect(found?.value == "Du må svare innen 31.02.2027.")
      #expect(found?.isSure == false)
    }
  }

  /// P122a: a misread due date or appointment is what the user must check.
  @Test(arguments: ["Oppmøte", "Tid", "Time", "Forfallsdato"])
  func aMisreadLabelledDateComesBeforeAGoodTimeLimit(label: String) throws {
    let field = "\(label): 31.02.2027"
    let limit = "Fristen for å klage er 01.03.2027."
    for page in [[limit, field], [field, limit]] {
      let found = try sentence([page])
      #expect(found?.value == field)
      #expect(found?.isSure == false)
    }
  }

  /// The first of the two, and only the time limit is sure.
  @Test(arguments: ["Oppmøte", "Tid", "Time", "Forfallsdato"])
  func aLabelledDateCountsAsMuchAsATimeLimit(label: String) throws {
    let field = "\(label): 11.01.2027"
    let limit = "Fristen for å klage er 01.03.2027."
    let promise = "Kortet sendes innen to uker."
    let first = try sentence([[promise, field, limit]])
    #expect(first?.value == field)
    #expect(first?.isSure == false)
    let second = try sentence([[promise, limit, field]])
    #expect(second?.value == limit)
    #expect(second?.isSure == true)
  }

  @Test func onlyTheWholeWordIsALabelOfAnAppointment() throws {
    for label in ["Tidligere vedtak", "Timelønn fra"] {
      let page = ["\(label): 11.01.2027", "Du må svare innen 3 uker."]
      #expect(try sentence([page])?.value == "Du må svare innen 3 uker.")
    }
  }

  // MARK: Short letters, each for a rule

  struct Short: Sendable, CustomTestStringConvertible {
    let testDescription: String
    /// The lines of the page. An empty one is a gap.
    let page: String
    let sentence: String?
    var isSure = false
  }

  static let short: [Short] = [
    Short(
      testDescription: "fields without a colon",
      page: """
        Skatteetaten
        Dato 14.12.2026
        Vår referanse 2026/55

        Skattemelding for 2026

        Skattemeldingen er klar 16. mars 2027. Fristen for å levere den er 30. april 2027.
        """, sentence: "Fristen for å levere den er 30. april 2027.", isSure: true),
    Short(
      testDescription: "an invoice without colons",
      page: """
        Prøve Strøm AS
        Fakturadato 14.12.2026
        Forfallsdato 04.01.2027
        KID 1234
        Du får svar innen 3 uker.
        """, sentence: "Forfallsdato 04.01.2027"),
    Short(
      testDescription: "an old limit stands behind",
      page: """
        Skatteetaten
        Deres dato: 01.12.2026
        Vår dato: 14.12.2026

        Du har ikke levert mva-meldingen som hadde frist 10. desember 2026.
        Du må levere innen 11.01.2027 for å unngå tvangsmulkt.
        """, sentence: "Du må levere innen 11.01.2027 for å unngå tvangsmulkt.", isSure: true),
    Short(
      testDescription: "an old date of a limit that still runs",
      page: """
        UDI
        Dato: 14.12.2026
        Du får svar 1. februar 2027.
        Du kan klage på vedtaket av 1. desember 2026 innen 3 uker.
        """, sentence: "Du kan klage på vedtaket av 1. desember 2026 innen 3 uker.", isSure: true),
    Short(
      testDescription: "a promise in place of an old limit is not sure",
      page: "NAV\nDato: 14.12.2026\nFristen var 7. desember 2026.\nDu får svar innen 3 uker.",
      sentence: "Du får svar innen 3 uker."),
    Short(
      testDescription: "a day of its own that is not after the letter's is no proof",
      page: """
        NAV
        Dato: 14.12.2026
        Fristen var 7. desember 2026.
        Du må svare innen 14.12.2026.
        """, sentence: "Du må svare innen 14.12.2026."),
    Short(
      testDescription: "a promise in place of an old appointment is not sure",
      page: """
        NAV
        Dato: 16.02.2027
        Du har time 13. januar 2027 kl. 10.00. Du får svar innen 3 uker.
        """, sentence: "Du får svar innen 3 uker."),
    Short(
      testDescription: "an old limit beside a letter's date that cannot be right is not sure",
      page: "NAV\nDato: 16.12.2028\nFristen var 7. desember 2026. Du må betale nå.",
      sentence: "Fristen var 7. desember 2026."),
    Short(
      testDescription: "a day without a year is no proof",
      page: "NAV\nDato: 14.12.2026\nFristen var 7. desember 2026.\nDu må svare innen 8. januar.",
      sentence: "Du må svare innen 8. januar."),
    Short(
      testDescription: "a misread year of the letter hides no limit",
      page: """
        NAV
        Dato: 16.12.2028
        Vedtak
        Klagefristen er 12. januar 2027. Du får svar innen 3 uker.
        """, sentence: "Klagefristen er 12. januar 2027."),
    Short(
      testDescription: "a misread year and a later date: the user must check",
      page: """
        Prøve AS
        Dato: 16.12.2027
        Prisen øker fra 1. februar 2028.
        Betal innen 4. januar 2027. Du får svar innen 3 uker.
        """, sentence: "Du får svar innen 3 uker."),
    Short(
      testDescription: "the appointment in a field Dato, under the letter's date",
      page: """
        Prøvestad kommune
        Prøvestad 16.12.2026
        Time til kontroll
        Dato: 12.01.2027
        Klokkeslett: 09.15
        Gi beskjed innen 5. januar 2027. Vi svarer på spørsmål innen 3 dager.
        """, sentence: "Gi beskjed innen 5. januar 2027.", isSure: true),
    Short(
      testDescription: "a field Dato with another date than Vår dato",
      page: "NAV\nVår dato: 16.12.2026\nInnkalling til møte\nDato: 12.01.2027\nSted: Kirkegata 2",
      sentence: "Dato: 12.01.2027"),
    Short(
      testDescription: "Deres dato and Fakturadato are no appointments",
      page: """
        NAV
        Vår dato: 16.12.2026
        Deres dato: 20.12.2026
        Fakturadato: 21.12.2026
        Vi har fått brevet ditt.
        """, sentence: nil),
    Short(
      testDescription: "opening hours are no appointment",
      page: """
        NAV
        Dato: 16.12.2026
        Kontoret er åpent mandag 21. desember 2026 fra kl. 10.
        Vi holder til i Kirkegata 4. januar 2027 kl. 09.00–15.00.
        Betal husleien innen 4. januar 2027.
        """, sentence: "Betal husleien innen 4. januar 2027.", isSure: true),
    Short(
      testDescription: "a day with a time comes after a limit",
      page: """
        Prøvevik kommune
        Dato: 16.12.2026
        De nye gruppene startar 23. august 2027 kl. 16.00.
        Fristen for å søkje er 1. mars 2027.
        """, sentence: "Fristen for å søkje er 1. mars 2027.", isSure: true),
    Short(
      testDescription: "what happened on the day of the letter is old",
      page: """
        Prøvestad kommune
        Dato: 16.12.2026
        Bilen ble kontrollert 16.12.2026 kl. 11.42. Du må betale innen 6. januar 2027.
        """, sentence: "Du må betale innen 6. januar 2027.", isSure: true),
    Short(
      testDescription: "the time a letter was printed is no appointment",
      page: "NAV\nDato: 16.12.2026 kl. 10.22\nVi har fått søknaden din.", sentence: nil),
    Short(
      testDescription: "a field about the day of the letter is no old limit",
      page: """
        Prøvestad kommune
        Dato: 16.12.2026
        Bilen sto feil i Storgata.
        Tidspunkt: 16.12.2026 kl. 11.42
        Betalingsfrist: 06.01.2027
        """, sentence: "Betalingsfrist: 06.01.2027", isSure: true),
    Short(
      testDescription: "a limit on the day of the letter is not old",
      page: "NAV\nDato: 16.12.2026\nSvar innen 16.12.2026. Du får svar innen 3 uker.",
      sentence: "Svar innen 16.12.2026.", isSure: true),
    Short(
      testDescription: "a due date on the day of the letter is not old",
      page: "Prøve AS\nDato: 16.12.2026\nForfallsdato: 16.12.2026\nDu får svar innen 3 uker.",
      sentence: "Forfallsdato: 16.12.2026"),
    Short(
      testDescription: "an old date alone",
      page: "NAV\nDato: 14.12.2026\nFristen var 7. desember 2026.",
      sentence: "Fristen var 7. desember 2026."),
    Short(
      testDescription: "senest",
      page: """
        Utlendingsdirektoratet
        Dato: 14.12.2026
        Du søkte om familieinnvandring 03.01.2027.
        Send oss passkopi senest 15. januar 2027. Du kan også levere hos politiet.
        """, sentence: "Send oss passkopi senest 15. januar 2027.", isSure: true),
    Short(
      testDescription: "innan",
      page: """
        Prøvefjord kommune
        Dato: 14.12.2026
        Barnet kan byrje 1. februar 2027.
        Du må svare innan 8. januar 2027.
        """, sentence: "Du må svare innan 8. januar 2027.", isSure: true),
    Short(
      testDescription: "a bullet",
      page: """
        Dette må du gjøre:
        • lese vedtaket
        • sende legeerklæring innen 6. januar 2027
        • møte på kontoret
        """, sentence: "• sende legeerklæring innen 6. januar 2027", isSure: true),
    Short(
      testDescription: "a small letter goes on",
      page: "Pengene kommer. Søknadsfristen er den 25. i hver måned, neste gang 25. januar 2027.",
      sentence: "Søknadsfristen er den 25. i hver måned, neste gang 25. januar 2027.", isSure: true),
    Short(
      testDescription: "mva.",
      page: "Beløpet er 500 kr inkl. mva. og må betales innen 8. januar 2027.",
      sentence: "Beløpet er 500 kr inkl. mva. og må betales innen 8. januar 2027.", isSure: true),
    Short(
      testDescription: "f.eks. and jf. before a capital or a sign",
      page: "Klagefristen, jf. § 29 og f.eks. NAVs brev, er tre uker.",
      sentence: "Klagefristen, jf. § 29 og f.eks. NAVs brev, er tre uker.", isSure: true),
    Short(
      testDescription: "nr. and ca.",
      page: "Du må betale ca. 5 000 kr for sak nr. 12 innen 8. januar 2027.",
      sentence: "Du må betale ca. 5 000 kr for sak nr. 12 innen 8. januar 2027.", isSure: true),
    Short(
      testDescription: "no year",
      page: "Du søkte 1. desember 2026. Fristen for å svare er 8. januar.",
      sentence: "Fristen for å svare er 8. januar.", isSure: true),
    Short(
      testDescription: "a short month", page: "Du søkte 1. desember 2026. Fristen er 8. jan. 2027.",
      sentence: "Fristen er 8. jan. 2027.", isSure: true),
    Short(
      testDescription: "a date with /",
      page: "Prøve Strøm AS\nFakturadato: 14.12.2026\nBetalingsfrist: 08/01/2027\nTakk.",
      sentence: "Betalingsfrist: 08/01/2027", isSure: true),
    Short(
      testDescription: "a date over two lines",
      page: "Prøve Inkasso AS\nBetalingsfrist: 08.\n01.2027\nKrav fra 01.11.2026.",
      sentence: "Betalingsfrist: 08. 01.2027", isSure: true),
    Short(
      testDescription: "a table of dates",
      page: """
        Hovedopptak barnehage

        Åpner 15. januar 2027
        Søknadsfrist 1. mars 2027
        Svar 15. april 2027
        """, sentence: "Søknadsfrist 1. mars 2027", isSure: true),
    Short(
      testDescription: "a short line that ends in a date",
      page: "Vi skriver om saken din.\nMøtet 1. desember 2026\nFristen er 8. januar 2027.",
      sentence: "Fristen er 8. januar 2027.", isSure: true),
    Short(
      testDescription: "a sentence that begins with its date, under the letterhead",
      page: "NAV\nOslo, 14. desember 2026\n8. januar 2027 er fristen din.",
      sentence: "8. januar 2027 er fristen din.", isSure: true),
    Short(
      testDescription: "a line that ends in a small word goes on",
      page: "Beløpet må betales innen 14 dager til konto 4506 med\nKID 1234 og ditt navn.",
      sentence: "Beløpet må betales innen 14 dager til konto 4506 med KID 1234 og ditt navn.",
      isSure: true),
    Short(
      testDescription: "a row under the head of a table",
      page: "Vi skriver om saken din.\nTermin og forfall\n1. termin 20.08.2027 2 100 kr",
      sentence: "1. termin 20.08.2027 2 100 kr"),
    Short(
      testDescription: "an appointment above the telephone number",
      page: """
        NAV Eksempelby
        Dato: 14.12.2026

        Innkalling til samtale

        Mandag 11. januar 2027 kl. 10.00
        Prøvegata 1, 2. etasje

        Telefon: 55 00 00 00
        Ta med legitimasjon til samtalen.
        """, sentence: "Mandag 11. januar 2027 kl. 10.00"),
    Short(
      testDescription: "a date on the line after, above the telephone number",
      page: """
        NAV Eksempelby
        Dato: 14.12.2026
        Vi ringer deg torsdag
        7. januar 2027 kl. 13.15
        Telefon: 55 00 00 00
        """, sentence: "Vi ringer deg torsdag 7. januar 2027 kl. 13.15"),
    Short(
      testDescription: "two fields on one line",
      page: """
        Prøve Strøm AS
        Fakturadato: 14.12.2026 Forfallsdato: 04.01.2027
        Kundenr: 12 KID: 123
        Du får svar innen 3 uker.
        """, sentence: "Fakturadato: 14.12.2026 Forfallsdato: 04.01.2027"),
    Short(
      testDescription: "når",
      page: """
        NAV
        Dato: 14.12.2026
        Når: mandag 11. januar 2027
        Hvor: Prøvegata 1
        Du får svar på søknaden innen 3 uker.
        """, sentence: "Når: mandag 11. januar 2027"),
    Short(
      testDescription: "a day with a time comes before a promise",
      page: """
        NAV
        Dato: 14.12.2026
        Du får referat innen 5 dager.
        Du må møte 11. januar 2027 kl. 10.00.
        """, sentence: "Du må møte 11. januar 2027 kl. 10.00."),
    Short(
      testDescription: "an appointment on the day of the letter",
      page: """
        NAV
        Oslo, 14. desember 2026
        Vi kaller deg inn til et møte.
        Dato: 14.12.2026 kl. 15.00
        """, sentence: "Dato: 14.12.2026 kl. 15.00"),
    Short(
      testDescription: "a date of birth behind another label",
      page: """
        NAV
        Dato: 14.12.2026
        Gjelder: Amina Prøve, født 01.02.2022
        Vi har fått søknaden din.
        """, sentence: nil),
    Short(
      testDescription: "the letter's own date again",
      page: """
        Prøvebanken
        Oslo, 14. desember 2026
        Vi skriver til deg om kontoen din.
        Oslo, 14. desember 2026
        """, sentence: nil),
  ]

  @Test(arguments: short, [false, true])
  func aShortLetter(letter: Short, hasPositions: Bool) throws {
    let page = letter.page.components(separatedBy: "\n")
    let found = try sentence([page], hasPositions: hasPositions)
    #expect(found?.value == letter.sentence)
    #expect(found?.isSure ?? false == letter.isSure)
  }

  /// P25: a limit that cannot be read is shown, not sure, and never a promise in its place.
  @Test(arguments: [
    "Fristen for å klage er 15.O1.2027.", "Svarfrist: 15.012027", "Svarfrist: l5.01.2027",
    "Svarfrist: 15 01.2027", "Svarfrist: 15,01.2027", "Svarfrist: 15.01 2 027",
    "Fristen for å klage er l5. januar 2027.", "Fristen for å klage er 15, januar 2027.",
    "Fristen for å klage er 15. ianuar 2027.", "Fristen for å klage er 15.01.7027.",
    "Forfallsdato: O4.01.2027", "Du må møte 1l. januar 2027 kl. 10.00.",
    "Du må møte ll. januar 2027 kl. 10.00.", "Du må møte ll.O1.2027 kl. 10.00.",
    "Svarfrist: ll.01 2027",
    "Du må møte 39. januar 2027 kl. 10.00.",
  ])
  func aLimitThatCannotBeReadComesFirst(limit: String) throws {
    for page in [[limit, "Du får svar innen 3 uker."], ["Du får svar innen 3 uker.", limit]] {
      let found = try sentence([["NAV", "Dato: 14.12.2026"] + page])
      #expect(found?.value == limit)
      #expect(found?.isSure == false)
    }
  }

  /// A number, a sum and a word that are no dates, in a sentence about a limit, and a date that
  /// cannot be read in a sentence about something else.
  @Test(arguments: [
    "Betal innen fristen til konto 4506 07 10133 med KID 31129912477.",
    "Betal 12 500 kr innen fristen.", "Fristen for 1. termin 2027 står på giroen.",
    "Ring 55 00 20 27 om fristen.", "Klagefristen følger av § 21-12 og 12 2026/14.",
    "Fristen er mellom april og mai.", "Vi viser til brevet ditt av 15.O1.2027.",
  ])
  func aNumberIsNoBrokenDate(line: String) throws {
    #expect(try sentence([[line]]) == nil)
    #expect(try sentence([[line, "Svar innen 3 uker."]])?.value == "Svar innen 3 uker.")
  }

  @Test func onlyTheFirstPageHasALetterhead() throws {
    let page = ["Oppstart: 01.02.2027", "Saksnummer: 26/12"]
    #expect(try sentence([["NAV"], page])?.value == "Oppstart: 01.02.2027")
    // As many lines as the first page's letterhead has.
    let first = ["NAV", "Dato: 14.12.2026", "Saksnummer: 26/12", "Vi har fått søknaden din."]
    #expect(try sentence([first, page])?.value == "Oppstart: 01.02.2027")
  }

  @Test func theLetterheadStopsAtATimeLimit() throws {
    let page = [
      "NAV", "Send klagen innen 3 uker til", "Eksempelby kommune.", "Telefon: 55 00 00 00",
    ]
    #expect(
      try sentence([page])?.value == "Send klagen innen 3 uker til Eksempelby kommune.")
  }

  @Test func aSumOrAValueEndsAShortLine() throws {
    #expect(
      try sentence([["Å betale 1 650,00 kr", "Betal innen 14 dager."]])?.value
        == "Betal innen 14 dager.")
    #expect(
      try sentence([["Betalingsfrist:", "14 dager", "Betal nå"]])?.value
        == "Betalingsfrist: 14 dager")
  }

  /// The first word of the next line would have had room, or would not.
  @Test func theRoomAtTheEndOfALineTellsAHeading() throws {
    let heading = ["Slik klager du på vedtaket", "Du kan klage innen 3 uker fra i dag."]
    #expect(try sentence([heading])?.value == heading[1])
    let full = [
      "Du kan klage på dette vedtaket ved å sende et brev til",
      "NAV Arbeid og ytelser i Eksempelby innen 3 uker fra denne dagen.",
    ]
    #expect(try sentence([full])?.value == full.joined(separator: " "))
  }

  /// 40 000 characters are the most that a letter can have. Four times the text may take about four
  /// times as long, and not sixteen. Both are measured in turns, and the shortest counts, because
  /// other tests run beside this one.
  @Test(arguments: ["kl. 1 ", "1. "])
  func theTimeGrowsWithTheLengthOnly(piece: String) throws {
    func time(_ length: Int) throws -> Duration {
      let page = [String(repeating: piece, count: length / piece.count)]
      return try ContinuousClock().measure { _ = try sentence([page]) }
    }
    var (short, long) = (Duration.seconds(1_000), Duration.seconds(1_000))
    for _ in 0..<5 {
      short = min(short, try time(10_000))
      long = min(long, try time(40_000))
    }
    #expect(long < short * 9)
  }

  /// The row for the letter's date shows the date that the sentences are compared with.
  @Test(arguments: [
    ("Prøvestad 16.12.2026", "Dato: 12.01.2027", 16, false),
    ("Dato: 16.12.2026", "Referanse: 12", 16, true),
    ("Fakturadato: 15.12.2026", "Dato: 16.12.2026", 15, false),
    ("Deres dato: 01.12.2026", "Vår dato: 16.12.2026", 16, false),
  ])
  func theLettersDateIsTheEarliestOwnOne(
    first: String, second: String, day: Int, isSure: Bool
  ) throws {
    let read = LetterReader.readBack(
      try document([["NAV", first, second, "Vi har fått brevet ditt."]], hasPositions: false))
    #expect(read.letterDate?.value == DateComponents(year: 2026, month: 12, day: day))
    #expect(read.letterDate?.isSure == isSure)
  }
}
