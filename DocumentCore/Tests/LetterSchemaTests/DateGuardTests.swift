import DocumentText
import Foundation
import Redaction
import Schema
import Testing

@testable import LetterSchema

/// An answer that says `text` in one place, about a letter without other claims.
private func answer(
  _ text: String, deadline: String? = nil, confidence: Confidence = .high,
  reasons: [ConfidenceReason] = [], somali: String = "so", somaliItem: String? = nil
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: nil, senderKey: .annet, senderSourceQuote: nil,
    letterType: .informasjon, letterTypeSourceQuote: nil, letterDate: nil,
    letterDateSourceQuote: nil, summarySo: somali, summaryNbEasy: "nb", summaryEn: text,
    deadline: deadline, deadlineSourceQuote: deadline.map { _ in "innen 3 uker fra brevets dato" },
    deadlineBasis: deadline.map { _ in .relativeAnchored },
    whatToDo: somaliItem.map {
      [WhatToDo(textSo: $0, textNbEasy: "nb", textEn: "en", sourceQuote: "q", uncertain: false)]
    } ?? [],
    contact: Contact(phone: nil, email: nil, sourceQuote: nil),
    officialLink: OfficialLink(domain: nil, url: nil), confidence: confidence,
    confidenceReasons: reasons, uncertainFields: [], needsHumanHelp: false,
    originalLanguageDetected: .nb)
}

private func isKept(_ text: String, letter: String, deadline: String? = nil) throws -> Bool {
  let answer = answer(text, deadline: deadline)
  let guarded = DateGuard.apply(to: answer, text: try redacted(letter))
  if guarded == answer { return true }
  #expect(guarded.confidence == .low)
  #expect(guarded.confidenceReasons == [.quoteNotFound])
  #expect(guarded.needsHumanHelp)
  return false
}

@Suite struct DateGuardTests {
  /// (letter, AI text, kept)
  static let cases: [(String, String, Bool)] = [
    ("Frist: 23.01.2027", "Reply by 23 January 2027.", true),
    ("Frist: 23.01.2027", "Reply by 23 January.", true),
    ("Frist: 23.01.2027", "Reply by 24 January 2027.", false),
    ("Frist: 23.01.2027", "Reply by 23 February.", false),
    ("Frist: 23.01.2027", "Reply by 23 January 2028.", false),
    ("Frist: 23.01.27", "Reply by 23 January 2027.", true),
    ("Frist: 23.01.27", "Reply by 23 January 2028.", false),
    ("Frist: 23.01.2027", "Reply by 23.01.27.", true),
    ("Frist: 23.01.2027", "Reply by 23.01.28.", false),
    ("Møter 1. januar 2026 og 15. januar 2027", "Meetings on 1 and 15 January 2027.", false),
    ("Frist: 23. febr. 2027", "Reply by 23 February 2027.", true),
    ("Frist: 23. febr. 2027", "Reply by 24 febr. 2027.", false),
    ("Renter for mars 12,50", "The meeting is on 12 March.", false),
    ("Saksnummer 23.01.2027", "Reply by 23 January 2027.", false),
    // The year is not in the letter, so it is a guess.
    ("Frist: 23. januar", "Reply by 23 January.", true),
    ("Frist: 23. januar", "Reply by 23 January 2027.", false),
    // A month needs its month in the letter, with the year when the text gives one.
    ("Frist: 23.01.2027", "The money comes in January 2027.", true),
    ("Pengene kommer i januar 2027.", "The money comes in January 2027.", true),
    ("Pengene kommer i januar.", "The money comes in January 2027.", false),
    ("Pengene kommer i januar 2027.", "The money comes in January.", true),
    ("Pengene kommer i januar 2027.", "The money comes in February.", false),
    ("Pengene kommer i januar 2027.", "The money comes on 1 January 2027.", false),
    // Every day of a list or a range counts.
    ("Møter 1. og 15. januar 2027", "Meetings on 1 January 2027 and 15 January.", true),
    ("Møter 1. og 15. januar 2027", "Between 1 and 16 January.", false),
    ("Møter 1. og 15. januar 2027", "Between 2 and 15 January.", false),
    ("Fra 15. desember til 15. januar 2027", "From 15 December 2026.", true),
    ("Fra 15. desember til 15. januar 2027", "From 15 December to 15 January 2027.", true),
    ("Fra 15. desember til 15. januar 2027", "From 15 December 2027.", false),
    ("1. januar og, senere, frist 15. januar 2027", "1 and 15 January 2027.", true),
    // Digits that are a time or an amount never prove a date, but may be repeated.
    ("Møtet er kl. 09.10.", "The meeting is at 09.10.", true),
    ("Møtet er kl. 09:10.", "The meeting is at 09.10.", true),
    ("Møtet er kl. 09.10.", "Reply by 9 October.", false),
    ("Møtet er kl. 09.10.", "Reply by 09.10.", false),
    ("Du får 7,5 av dem.", "You get 7.5 of them.", true),
    ("Side 1/2", "Reply by 1 February.", false),
    ("Saksnummer SAK-2027-01-23", "Reply by 23 January 2027.", false),
    ("Saksnummer SAK-2027-01-23", "The case number is SAK-2027-01-23.", true),
    // The letter's text decides, also when the camera misread it.
    ("Frist: 28.01.2027", "Reply by 23 January 2027.", false),
    ("Frist: 23.O1.2027", "Reply by 23 January 2027.", false),
    // No date at all.
    ("Svar innen 6 uker.", "Reply today or within 6 weeks, before the end of the month.", true),
  ]

  /// Ruling P132: a real date of the letter with the wrong meaning. (AI text, kept)
  static let limits: [(String, Bool)] = [
    ("You must answer by 23 January 2027.", true),
    ("You must answer by 5 February 2027.", false),
    ("You must answer by Friday the 5th of February.", false),
    ("You must answer before 5 February.", false),
    ("You must answer before the end of February.", false),
    ("You must answer by 12:00 on 5 February.", false),
    ("You must answer by 5pm on 5 February.", false),
    ("You must answer no later than 5 February 2027.", false),
    ("You must answer not later than February 5.", false),
    ("You must answer on 5 February at the latest.", false),
    ("You must answer by 23 January and 5 February.", false),
    ("The deadline is 5 February.", false),
    ("The deadline is 23 January.", true),
    ("Deadline: **5 February 2027**.", false),
    ("The deadline for sending the papers is Friday 5 February 2027.", false),
    ("The deadline for sending the papers is 23 January 2027.", true),
    ("The meeting is on 5 February 2027.", true),
    ("The deadline is close, and the meeting is on 5 February.", true),
    ("Answer by 23 January 2027, the meeting is on 5 February 2027.", true),
    ("You get money until 5 February.", true),
    ("Du må svare innen 5. februar 2027.", false),
    ("Du må svare innen fredag den 5. februar.", false),
    ("Du må svare innen kl. 12 den 5. februar.", false),
    ("Du må svare senest 05.02.2027.", false),
    ("Du må svare senest 14 dager før 5. februar.", true),
    ("5 February is the deadline.", false),
    ("Fristen går ut fredag 5. februar.", false),
    ("Fristen er forlenget til 5. februar.", false),
    ("The deadline expires on 5 February.", false),
    ("The deadline to complain is 6 weeks from 5 February.", true),
    ("Du må svare innen 3 uker fra 5. februar.", true),
    ("5. februar er siste frist.", false),
    ("23. januar er siste frist.", true),
    ("Du må svare før 5/2.", false),
    ("Du må svare ikke senere enn 5. februar.", false),
    ("Fristen er 5. februar.", false),
    ("Klagefristen er satt til 5. februar 2027.", false),
    ("Du har frist til og med 5. februar.", false),
    ("Du må svare innen utgangen av februar.", false),
    ("Klagefristen er 23. januar 2027.", true),
    ("Møtet er fredag 5. februar 2027.", true),
    ("Du får penger til 5. februar.", true),
    // A comma after a weekday or a time
    ("Send the documents by Friday, February 5, 2027.", false),
    ("The deadline is Friday, 5 February.", false),
    ("Send papirene innen fredag, 5. februar.", false),
    ("Send the documents by 3 pm, 5 February.", false),
    ("Send papirene senest kl. 12.00, 5. februar 2027.", false),
    ("Send papirene senest kl. 12, 5. februar 2027.", false),
    ("Send the documents by 12 noon on 5 February.", false),
    ("Send the documents by Saturday, January 23, 2027.", true),
    // The second fact of a sentence
    ("Send papirer innen 23. januar, og 5. februar skal du møte.", true),
    ("Send papirer innen 23. januar, og den 5. februar skal du møte.", true),
    ("Send the documents by 23 January, and on 5 February come to the meeting.", true),
    ("Send the documents by 23 January and on 5 February come to the meeting.", true),
    ("The deadlines are 23 January, 23 January, and 5 February.", false),
    // More verbs, and a dash
    ("The deadlines are 23 January and 5 February.", false),
    ("The deadline will be 5 February 2027.", false),
    ("The deadline falls on 5 February 2027.", false),
    ("The deadline for papers to be sent is 5 February.", false),
    ("Fristen ble 5. februar.", false),
    ("Fristen vil være 5. februar.", false),
    ("Frist – 5. februar", false),
    ("Frist for papirer – fredag 5. februar", false),
    ("Frist – 23. januar", true),
    // P139
    ("You have until 5 February 2027 to send the documents.", false),
    ("You have until Friday, 5 February, to send the documents.", false),
    ("The office has until 5 February.", false),
    ("You have until 23 January 2027.", true),
    ("Du har til 5. februar med å svare.", false),
    ("Du har til og med fredag 5. februar.", false),
    ("Du har tid til 5. februar.", false),
    ("Du har tid til 23. januar.", true),
    ("The time limit is 5 February 2027.", false),
    ("The time limit expires on 5 February.", false),
    ("5 February is the time limit.", false),
    ("You can call until 5 February.", true),
    ("Du får hjelp til 5. februar.", true),
    // P140
    ("Pengene kommer ikke før 5. februar.", true),
    ("Pengane kjem ikkje før fredag 5. februar.", true),
    ("The money comes not before 5 February.", true),
    ("Penger får du ikke før 5. februar.", true),
    ("Du må svara innan 5. februar.", false),
    ("Du må svara seinast 5. februar.", false),
    ("Du må svara innan 23. januar.", true),
    // P210: a dash behind the colon
    ("Deadline: - 5 February 2027", false),
    ("Deadline: - 23 January 2027", true),
    ("The meeting: - 5 February 2027", true),
    ("Frist: – 5. februar 2027", false),
    // P205
    ("Siste dag for å svare er 5. februar.", false),
    ("Siste dag på jobb er 5. februar.", true),
    ("Du har frem til 5. februar med å svare.", false),
    ("Du får penger fram til 5. februar.", true),
    ("Siste betalingsdag er 5. februar.", false),
    ("Beløpet må være på konto 5. februar.", false),
    ("Pengene er på konto 5. februar.", true),
    ("You must answer by 23 January, or 5 February if you live abroad.", false),
    ("You must answer by 23 January, or 5 February you will get a new letter.", true),
    ("Kontoret har fram til 5. februar med å svare deg.", true),
    ("Siste dag for å bo i boligen er 5. februar.", true),
    // P210: all on one line
    ("Møtedato Frist 5. februar 2027 23. januar 2027", false),
    // P204 and P209: labels above their dates
    ("Frist\n5. februar 2027", false),
    ("Frist Beløp\n5. februar 2027 1 200,00 kr", false),
    ("Frist Beløp\n23. januar 2027 1 200,00 kr", true),
    // Which date is the limit is not clear, so each must be one.
    ("Møtedato Frist\n5. februar 2027 23. januar 2027", false),
    ("Deadline\n5 February 2027\n23 January 2027", false),
    ("You must answer by\n5 February 2027.\n23 January 2027 is the meeting.", false),
    ("You must answer by\n23 January 2027.\n5 February 2027 is the meeting.", true),
  ]

  @Test(arguments: limits.indices)
  func aTimeLimitNamesOnlyAProvenLimit(_ index: Int) throws {
    let letter = "Svar innen 23.01.2027. Møtet er fredag 5. februar 2027 kl. 10.00."
    let (text, expected) = Self.limits[index]
    #expect(try isKept(text, letter: letter) == expected, "\(text)")
  }

  /// The ways a letter says that a date is a time limit.
  @Test(arguments: [
    "Svarfrist: 23.01.2027", "Svarfrist for å takke ja: 23.01.2027", "Frist 23. januar 2027",
    "Søknadsfristen er 23. januar 2027.", "Frist for å klage er lørdag 23. januar 2027.",
    "Send det seinast 23.01.2027.", "Du må svare før 23.01.2027.", "Forfall: 23.01.2027",
    "Første del forfaller 23. januar 2027.", "Please reply by 23 January 2027.",
    "Betal innen 20. desember 2026 og 23. januar 2027.", "Forfallsdato\n23.01.2027",
    "Forfallsdato:\n23.01.2027", "Frist:\nLørdag 23. januar 2027", "Frist – 23.01.2027",
    "Du har til 23.01.2027 med å svare.", "Du har tid til 23. januar 2027.",
    "You have until 23 January 2027.", "The time limit is 23 January 2027.",
    "Fristen for å sende\npapirene er 23. januar 2027.",
    "Forfallsdato Beløp KID\n23.01.2027 1 200,00 1234567", "KID\nForfallsdato\n1234567\n23.01.2027",
  ])
  func aLimitInTheLetterIsProof(letter: String) throws {
    #expect(try isKept("You must answer by 23 January 2027.", letter: letter))
  }

  @Test(arguments: [
    "Dato: 23.01.2027", "Møtet er 23. januar 2027.", "Vedtaket gjelder fra 23.01.2027.",
    "Fristen er ute. Møtet er 23. januar 2027.", "Du får penger til 23. januar 2027.",
    "Forfallsdato\nFakturadato: 23.01.2027", "Frist\nDato: 23.01.2027",
    "Viktige frister og datoer\nMøtet er 23. januar 2027",
    "Forfallsdato Fakturadato\n30.01.2027 23.01.2027",
    "Fakturadato\nForfallsdato\n23.01.2027\n30.01.2027", "Pengene kommer ikke før 23.01.2027.",
    // More than ten words between the noun and the date
    "Etter fristen vil saken bli behandlet av kontoret vårt og det nye møtet ditt blir 23.01.2027.",
  ])
  func anotherDateInTheLetterIsNoLimit(letter: String) throws {
    #expect(try !isKept("You must answer by 23 January 2027.", letter: letter))
    #expect(try isKept("The letter names 23 January 2027.", letter: letter))
    #expect(
      try isKept("You must answer by 23 January 2027.", letter: letter, deadline: "2027-01-23"))
  }

  /// Ruling P145: "Betaler du ikke før" is "if you do not pay before", a time limit.
  @Test(arguments: [
    "Betaler du ikke før 5. februar 2027, går saken videre.",
    "Svarer du ikke før 5. februar, stopper pengene.",
    "Svarar du ikkje før 5. februar, stoppar pengane.",
  ])
  func aConditionIsALimit(text: String) throws {
    let letter = "Møtet er fredag 5. februar 2027."
    #expect(try !isKept(text, letter: letter))
    #expect(try isKept(text, letter: letter, deadline: "2027-02-05"))
    #expect(
      try isKept(
        "You must answer by 5 February 2027.",
        letter: text.replacing("februar,", with: "februar 2027,")))
  }

  /// Ruling P156, with provisional words. "%" is the date.
  @Test(arguments: [
    "Ku jawaab ka hor %.", "Ku jawaab ka hor Jimcaha %.", "Ku jawaab % ka hor.",
    "Ku jawaab ka hor taariikhda %.", "Ku jawaab ka hor bisha %.",
    "Ku jawaab ka hor saacadda 12.00, %.",
    "Ku jawaab ugu dambayn %.", "Ku jawaab ugu dambeyn %.", "Ku jawaab % ugu dambayn.",
    "Ku jawaab % ugu dambeyn.", "Waqtiga kama dambaysta ah waa %.",
    "Waqti kama dambays ah waa %.", "Waqtiga kama dambaysta ah: %.", "Kama dambaysta waa %.",
    "Waqtiga kama dambaysta ah ee jawaabta waa %.", "Waqtiga kama dambaysta ah %.",
    "% waa waqtiga kama dambaysta ah.", "% waa kama dambays.",
  ])
  func aSomaliTimeLimit(phrase: String) throws {
    let meeting = "Møtet er fredag 5. februar 2027 kl. 12.00."
    for date in ["5 Febraayo 2027", "Febraayo 5, 2027", "5-ta Febraayo"] {
      let text = phrase.replacing("%", with: date)
      #expect(try !isKept(text, letter: meeting), "\(text)")
      #expect(try isKept(text, letter: meeting, deadline: "2027-02-05"), "\(text)")
      #expect(try isKept(text, letter: "Svar innen 23.01.2027. Betal innen 05.02.2027. " + meeting))
    }
  }

  @Test(arguments: [
    "Waa 1 180 karoon ka hor canshuurta, laga bilaabo 5 Febraayo 2027.",
    "Kulanku waa 5 Febraayo 2027. Ka hor kulanka soo wac.", "Codso 1 bil ka hor 5 Febraayo 2027.",
    "Codso 2 toddobaad ka hor 5 Febraayo 2027.", "Waxaad caawimo helaysaa ilaa 5 Febraayo 2027.",
    "Waqtiga kama dambaysta ah waa 6 toddobaad. Kulanku waa 5 Febraayo 2027.",
  ])
  func aSomaliDateThatIsNoTimeLimit(text: String) throws {
    #expect(try isKept(text, letter: "Møtet er fredag 5. februar 2027."))
  }

  /// "Due" behind a date belongs to the date after it.
  @Test(arguments: [
    "The invoice from 1 March 2027 was due on 15 March 2027.",
    "The invoice of 1 March 2027 is due 15 March 2027.",
    "Fakturaen av 1. mars 2027 var forfalt 15. mars 2027.",
  ])
  func dueBehindADateIsNoLimit(text: String) throws {
    let letter = "Fakturadato: 01.03.2027 Forfall: 15.03.2027"
    #expect(try isKept(text, letter: letter))
    #expect(try !isKept("Pay by 1 March 2027.", letter: letter))
  }

  /// Ruling P202: "mar" is "time(s)" in Somali, so it and "dis" need a year to be a month.
  @Test(arguments: [
    "Waraaq ayaa laguu soo diri doonaa mar labaad.", "Waxaa lagu soo wacayaa 2 mar.",
    "Waxaad bixinaysaa 1 mar bishiiba.", "Qaado 3 mar maalintii.", "Mar 1", "Waa mar 2aad.",
    "Waa dis 2.",
  ])
  func aSomaliWordIsNoMonth(text: String) throws {
    let letter = try redacted("Ingen dato.")
    let summary = answer("No date.", somali: text)
    #expect(DateGuard.apply(to: summary, text: letter) == summary, "\(text)")
    let item = answer("No date.", somaliItem: text)
    #expect(DateGuard.apply(to: item, text: letter) == item, "\(text)")
  }

  @Test(arguments: [
    "2 mar 2027", "Mar 2, 2027", "Mar 2027", "2 dis 2027", "2 Maarso", "Disembar 2",
  ])
  func aSomaliDateStaysADate(text: String) throws {
    let said = answer("No date.", somali: text)
    #expect(DateGuard.apply(to: said, text: try redacted("Ingen dato.")) != said, "\(text)")
    let letter = try redacted("Datoer: 02.03.2027 og 02.12.2027.")
    #expect(DateGuard.apply(to: said, text: letter) == said, "\(text)")
  }

  @Test(arguments: ["Reply by 2 Mar.", "The meeting is on Dis 2."])
  func theShortNamesStandInOtherTexts(text: String) throws {
    #expect(try !isKept(text, letter: "Ingen dato."), "\(text)")
  }

  @Test(arguments: cases.indices)
  func ruling(_ index: Int) throws {
    let (letter, text, expected) = Self.cases[index]
    #expect(try isKept(text, letter: letter) == expected, "\(letter) | \(text)")
  }

  /// A deadline worked out from the letter's date is not printed, but it was checked.
  @Test func theKeptDeadlineIsProof() throws {
    let letter = "Dato: 02.12.2026. Svar innen 3 uker fra brevets dato."
    #expect(try isKept("Reply by 23 December 2026.", letter: letter, deadline: "2026-12-23"))
    #expect(try isKept("Reply by 23 December.", letter: letter, deadline: "2026-12-23"))
    #expect(try !isKept("Reply by 24 December 2026.", letter: letter, deadline: "2026-12-23"))
    #expect(try !isKept("Reply by 23 December 2026.", letter: letter))
  }

  @Test func reasonsAreKept() throws {
    let before = answer("Reply by 1 May 2027.", confidence: .medium, reasons: [.ocrNoisy])
    let after = DateGuard.apply(to: before, text: try redacted("Ingen dato."))
    #expect(after.confidence == .low)
    #expect(after.confidenceReasons == [.ocrNoisy, .quoteNotFound])
    #expect(after.ownTexts == before.ownTexts)
  }

  /// 40 000 characters on both sides, all dates.
  @Test func linearOnALongLetter() throws {
    let letter = try redacted(String(repeating: "1.1.2027 og 2. mai, ", count: 2_000))
    let answer = answer(String(repeating: "2 May and 1 January 2027, ", count: 1_500))
    let time = processorSeconds { _ = DateGuard.apply(to: answer, text: letter) }
    #expect(time < 3)
  }
}

/// Ruling P123, 2.
@Suite struct WordlessTextTests {
  private static let fields = ["summary_so", "summary_nb_easy", "summary_en"]
  private static let itemFields = ["text_so", "text_nb_easy", "text_en"]

  @Test(arguments: ["", " ", "\n\t\u{00A0}", "\u{200B}", "...", "—", "123", "🙂", "- 1. -"])
  func aTextWithoutAWordIsInvalid(text: String) throws {
    for field in Self.fields {
      #expect(throws: SchemaFailure.invalid) { try decode { $0[field] = text } }
    }
    for field in Self.itemFields {
      #expect(throws: SchemaFailure.invalid) {
        try decode {
          var items = $0["what_to_do"] as? [[String: Any]] ?? []
          items[items.count - 1][field] = text
          $0["what_to_do"] = items
        }
      }
    }
  }

  @Test func aShortTextIsValid() throws {
    for text in ["Haa.", "Å", "العربية", "ትግርኛ"] {
      #expect(try decode { $0["summary_so"] = text }.summarySo == text)
    }
    #expect(try decode { $0["what_to_do"] = [Any]() }.whatToDo.isEmpty)
  }

  private func decode(_ change: (inout [String: Any]) -> Void) throws -> LetterExplanation {
    let json = try JSONSerialization.jsonObject(with: Fixtures.letterJSON("L01"))
    var object = try #require(json as? [String: Any])
    change(&object)
    return try SchemaDecoding.decode(
      LetterExplanation.self, from: JSONSerialization.data(withJSONObject: object))
  }
}
