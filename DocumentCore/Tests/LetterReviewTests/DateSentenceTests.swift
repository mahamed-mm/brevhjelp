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
  /// What the reader finds in each test letter; nil is "Not found".
  static let expected: [(id: String, sentence: String?)] = [
    ("L01", "Klagefristen er 6 uker fra du mottok vedtaket."),
    ("L02", "Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet."),
    ("L03", "Tid: mandag 11. januar 2027 klokken 10.00"),
    ("L04", "Betalingsfrist: 15.01.2027"),
    ("L05", "Fra 1. februar 2027 går NAV over til en ny løsning for meldekort."),
    ("L06", "Fristen for å klage er 15. februar 2027."),
    ("L07", "Svarfrist: 12.01.2027"),
    ("L08", "Forfall: 20.01.2027"),
    ("L09", nil),
    ("L10", "Svarfrist for å takke ja: 05.01.2027."),
    ("L11", "Forfallsdato: 05.02.2027"),
    ("L12", "Oppstartssamtalen er tirsdag 19. januar 2027 kl. 10.00."),
    ("L13", "Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket."),
    ("L14", "Du kan uttale deg innen 14 dager fra datoen på dette brevet."),
    ("L15", "Oppmøte: mandag 11. januar 2027 kl. 09.30"),
    ("L16", "Klagefristen er 31.01.2027."),
    ("L17", "Per 18.11.2026 har vi registrert egenandeler på til sammen 3 450 kroner."),
    ("L18", "Endringene gjelder fra 1. mars 2027."),
    (
      "L19",
      "Beløpet må betales innen 14 dager fra brevets dato til kontonummer 4506 07 10133 med KID "
        + "31129912477."
    ),
    ("L20", "Tilbudet gjelder til 31.01.2027 og kan ikke kombineres med andre tilbud."),
  ]

  @Test(arguments: expected.indices, [false, true])
  func everyTestLetter(index: Int, hasPositions: Bool) throws {
    let (id, wanted) = Self.expected[index]
    let found = try sentence(Self.letter(id), hasPositions: hasPositions)
    #expect(found?.value == wanted, "\(id)")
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
}
