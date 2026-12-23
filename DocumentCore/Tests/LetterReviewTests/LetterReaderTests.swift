import CoreGraphics
import DocumentText
import Foundation
import Testing

@testable import LetterReview

private func document(_ pages: [[String]]) -> RecognizedDocument {
  let built = pages.enumerated().map { index, lines in
    RecognizedPage(
      number: index + 1,
      lines: lines.map { TextLine(string: $0, boundingBox: .zero, confidence: 1) })
  }
  return try! RecognizedDocument(pages: built)
}

private func readBack(_ lines: [String]) -> ReadBack {
  LetterReader.readBack(document([lines]))
}

private func ymd(_ y: Int, _ m: Int, _ d: Int) -> DateComponents {
  DateComponents(year: y, month: m, day: d)
}

private func scalars(_ text: String?) -> [Unicode.Scalar] {
  Array((text ?? "").unicodeScalars)
}

@Suite struct LetterReaderTests {
  @Test func senderFromLetterhead() {
    let result = readBack(["NAV Arbeid og ytelser", "Postboks 1001, 0001 Oslo"])
    #expect(result.sender?.value == "NAV")
    #expect(result.sender?.isSure == true)
  }

  @Test func senderNamesTable() {
    let cases: [(String, String)] = [
      ("Arbeids- og velferdsetaten", "NAV"),
      ("Skatteetaten", "Skatteetaten"),
      ("UDI", "UDI"),
      ("Utlendingsdirektoratet", "UDI"),
      ("Helfo", "Helfo"),
      ("Lånekassen", "Lånekassen"),
      ("Husbanken", "Husbanken"),
      ("Politiet", "Politiet"),
      ("SKATTEETATEN", "Skatteetaten"),
    ]
    for (line, expected) in cases {
      let result = readBack(["Eksempelveien", line])
      #expect(result.sender?.value == expected)
      #expect(result.sender?.isSure == true)
    }
  }

  @Test func senderMatchesWholeWordsOnly() {
    #expect(readBack(["NAVN: Hodan", "Navnet er oppgitt"]).sender == nil)
  }

  @Test func senderKommuneIsNotSure() {
    let result = readBack(["Eksempel kommune", "Helse og omsorg"])
    #expect(result.sender?.value == "Eksempel kommune")
    #expect(result.sender?.isSure == false)
  }

  @Test func senderNameBeatsKommune() {
    let result = readBack(["Eksempel kommune", "Skatteetaten"])
    #expect(result.sender?.value == "Skatteetaten")
    #expect(result.sender?.isSure == true)
  }

  @Test func senderOnlyInFirstEightLinesOfPageOne() {
    var lines = Array(repeating: "Eksempelveien 1", count: 8)
    lines.append("NAV")
    #expect(readBack(lines).sender == nil)
    let secondPage = document([["Eksempelveien 1"], ["NAV"]])
    #expect(LetterReader.readBack(secondPage).sender == nil)
  }

  @Test func senderMissing() {
    #expect(readBack(["Hodan", "Eksempelveien 1", "0001 Oslo"]).sender == nil)
  }

  @Test func letterDateFromDatoLine() {
    let result = readBack(["NAV", "Dato: 10.12.2026", "Frist: 01.01.2027"])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
  }

  @Test func letterDateUnlabelled() {
    let result = readBack(["NAV", "Sendt 03.11.2026 fra Oslo", "Dato: ikke oppgitt"])
    #expect(result.letterDate?.value == ymd(2026, 11, 3))
    #expect(result.letterDate?.isSure == false)
  }

  @Test func letterDateOnlyInFirstFifteenLines() {
    var lines = Array(repeating: "Eksempelveien 1", count: 15)
    lines.append("Dato: 10.12.2026")
    #expect(readBack(lines).letterDate == nil)
  }

  @Test func letterDateRejectsImpossibleDates() {
    #expect(readBack(["Dato: 31.02.2026"]).letterDate == nil)
    #expect(readBack(["Dato: 10.13.2026"]).letterDate == nil)
  }

  @Test func letterDateMissing() {
    #expect(readBack(["Vedtak om dagpenger"]).letterDate == nil)
  }

  @Test func dateSentenceWithPeriodIsSure() {
    let result = readBack(["Klagefristen er 6 uker fra du mottok vedtaket."])
    #expect(result.dateSentence?.value == "Klagefristen er 6 uker fra du mottok vedtaket.")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func dateSentenceSpanningLinesWithInnen() {
    let result = readBack([
      "Dette er et vedtak.", "Du må svare innen", "15.01.2027. Takk for hjelpen.",
    ])
    #expect(result.dateSentence?.value == "Du må svare innen 15.01.2027.")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func dateSentenceWithoutFristOrInnenIsNotSure() {
    let result = readBack(["Du får dagpenger fra 01.12.2026. Hilsen NAV"])
    #expect(result.dateSentence?.value == "Du får dagpenger fra 01.12.2026.")
    #expect(result.dateSentence?.isSure == false)
  }

  @Test func dateSentenceIsTheFirstOneWithFristOrInnen() {
    let result = readBack(["Første 01.12.2026. Andre innen 02.12.2026. Frist 03.12.2026."])
    #expect(result.dateSentence?.value == "Andre innen 02.12.2026.")
    let other = readBack(["Første 01.12.2026. Andre 02.12.2026."])
    #expect(other.dateSentence?.value == "Første 01.12.2026.")
  }

  @Test func dateSentenceInnenIsAWholeWord() {
    let result = readBack(["Utenfor innenfor 01.12.2026."])
    #expect(result.dateSentence?.isSure == false)
  }

  @Test func dateSentenceMissing() {
    #expect(readBack(["Ingen tall her.", "Bare tekst!"]).dateSentence == nil)
  }

  @Test func dateSentenceSearchesAllPages() {
    let doc = document([["Side en."], ["Frist 01.02.2027"]])
    let result = LetterReader.readBack(doc)
    #expect(result.dateSentence?.value == "Frist 01.02.2027")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func dateSentenceWithMonthName() {
    let result = readBack(["Fristen for å klage er 15. januar 2027. Send klagen til NAV."])
    #expect(result.dateSentence?.value == "Fristen for å klage er 15. januar 2027.")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func dateSentenceShortYear() {
    let result = readBack(["Svar innen 05.01.27."])
    #expect(result.dateSentence?.value == "Svar innen 05.01.27.")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func letterDateMonthName() {
    let result = readBack(["NAV", "Dato: 10. desember 2026"])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
  }

  @Test func letterDateMonthNameCapitalised() {
    let result = readBack(["NAV", "Dato: 10. Desember 2026"])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
  }

  @Test func letterDateMonthNameUppercase() {
    let result = readBack(["NAV", "Dato: 10. DESEMBER 2026"])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
  }

  @Test func letterDateShortYear() {
    let result = readBack(["NAV", "Dato: 10.12.26"])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
  }

  @Test func ordinalDotDoesNotSplit() {
    let result = readBack(["Du må betale innen", "1. mars 2027 til konto. Takk."])
    #expect(result.dateSentence?.value == "Du må betale innen 1. mars 2027 til konto.")
    // A dot after a number that is not followed by a month still ends the sentence.
    let other = readBack(["Du har 3. Nå gjelder 01.02.2027."])
    #expect(other.dateSentence?.value == "Nå gjelder 01.02.2027.")
  }

  @Test func noDeadlineWording() {
    let sample = ReadBack(sender: nil, letterDate: nil, dateSentence: nil)
    let labels = Mirror(reflecting: sample).children.compactMap(\.label)
    #expect(labels == ["sender", "letterDate", "dateSentence"])
    #expect(!labels.contains { $0.lowercased().contains("deadline") })
  }

  @Test func descriptionsGiveCountsOnly() {
    let found = Found(value: "Hemmelig tekst", isSure: true)
    let result = ReadBack(sender: found, letterDate: nil, dateSentence: found)
    for text in [
      found.description, found.debugDescription, result.description, result.debugDescription,
      String(describing: result), String(reflecting: found), String(reflecting: result),
    ] {
      #expect(!text.contains("Hemmelig"))
    }
    var dumped = ""
    dump(result, to: &dumped)
    dump(found, to: &dumped)
    #expect(!dumped.contains("Hemmelig"))
    #expect(Mirror(reflecting: found).children.isEmpty)
  }

  @Test func impossibleDateIsNotRead() {
    for text in ["Dato: 31.02.2027", "Dato: 31. februar 2027"] {
      #expect(readBack([text]).letterDate == nil)
    }
    let later = readBack(["Dato: 31.02.2027.", "Sendt 01.03.2027."])
    #expect(later.letterDate?.value == ymd(2027, 3, 1))
    #expect(later.letterDate?.isSure == false)
  }

  // A misread date stays on Text Review, where the user can catch it.
  @Test func misreadDeadlineIsShownAsNotSure() {
    for sentence in [
      "Du må svare innen 31.02.2027.", "Du må svare innen 31. februar 2027.",
      "Fristen er 10.13.2027.",
    ] {
      let result = readBack([sentence])
      #expect(result.dateSentence?.value == sentence)
      #expect(result.dateSentence?.isSure == false)
    }
  }

  @Test func laterRealDateDoesNotReplaceAMisreadOne() {
    let result = readBack(["Du må svare innen 31.02.2027.", "Frist for klage er 01.03.2027."])
    #expect(result.dateSentence?.value == "Du må svare innen 31.02.2027.")
    #expect(result.dateSentence?.isSure == false)
  }

  @Test func oneImpossibleDateAmongRealOnesIsNotSure() {
    for sentence in [
      "Svar innen 31.02.2027 eller 01.03.2027.", "Svar innen 01.03.2027 eller 31.02.2027.",
      "Svar innen 2 uker, senest 31.02.2027.",
    ] {
      let result = readBack([sentence])
      #expect(result.dateSentence?.value == sentence)
      #expect(result.dateSentence?.isSure == false)
    }
  }

  @Test func realDatesStaySure() {
    let result = readBack(["Dato: 10.12.2026.", "Svar innen 01.03.2027 eller 2. mars 2027."])
    #expect(result.letterDate?.value == ymd(2026, 12, 10))
    #expect(result.letterDate?.isSure == true)
    #expect(result.dateSentence?.value == "Svar innen 01.03.2027 eller 2. mars 2027.")
    #expect(result.dateSentence?.isSure == true)
  }

  @Test func decomposedTextStillMatches() {
    // "å" as "a" + U+030A.
    let sender = readBack(["La\u{030A}nekassen"]).sender
    #expect(sender?.value == "Lånekassen")
    #expect(sender?.isSure == true)
    let result = readBack([
      "Ra\u{030A}de kommune", "Dato: 10.12.2026", "Du fa\u{030A}r svar innen 6 ma\u{030A}neder.",
    ])
    // `==` on String ignores the form, so the shown strings are compared by scalars.
    #expect(scalars(result.sender?.value) == scalars("R\u{00E5}de kommune"))
    #expect(
      scalars(result.dateSentence?.value)
        == scalars("Du f\u{00E5}r svar innen 6 m\u{00E5}neder."))
  }
}
