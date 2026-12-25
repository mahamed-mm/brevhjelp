import DocumentText
import Foundation
import Testing

@testable import Redaction

/// The ID labels of docs/ai-pipeline.md 2.4, verbatim, and those of ruling P201.
let pipelineLabels = [
  "fødselsnummer", "fodselsnummer", "fødselsnr", "fødselsnr.", "f.nr.", "f.nr", "fnr",
  "fnr.", "f-nr", "personnummer", "pers.nr", "personnr", "p.nr", "pnr",
  "d-nummer", "dnummer", "d-nr", "d.nr", "dnr",
  "fødselsnummer/d-nummer", "fødselsnr/d-nr", "id-nummer", "idnummer",
  "fødselsdato og personnummer", "fødselsnummeret", "personnummeret",
  "fødsels nr", "f. nr", "pers. nr", "pers nr", "person nr", "p. nr", "d. nr", "d nummer",
  "id nummer",
  "fødsels-nr", "føds.nr", "f nr", "identitetsnummer", "id-nr", "d number", "id number",
  "identity number", "d-number", "id nr", "idnr", "føds. nr",
]

/// Each label as listed, with `ø` also as `o`, `0` and `ö`, in lower and upper case.
func labelVariants(_ label: String) -> [String] {
  var spellings = [label]
  if label.contains("ø") {
    spellings += ["o", "0", "ö"].map { label.replacingOccurrences(of: "ø", with: $0) }
  }
  return spellings.flatMap { [$0, $0.uppercased()] }
}

@Suite("Label rule (pipeline 2.4)")
struct LabelRuleTests {
  /// A committed invalid number: only the label rule can remove it.
  private let number = "010203 12345"
  private let rule = NorwegianIDRule()

  /// True when the rule removes exactly the number at the end of `text`.
  private func removesTrailingNumber(_ text: String) -> Bool {
    let ranges = rule.ranges(in: text)
    return ranges.count == 1 && text[ranges[0]] == number
      && ranges[0].upperBound == text.endIndex
  }

  /// The run's first character is `k` characters after the label's last
  /// character: k = 1 is glued, k = 40 leaves the label's last character as
  /// the first character of the 40-character window, k = 41 puts it outside.
  private func text(_ label: String, distance k: Int) -> String {
    label + String(repeating: " ", count: k - 1) + number
  }

  @Test(arguments: pipelineLabels)
  func everyLabelInList(_ label: String) {
    for spelling in labelVariants(label) {
      let inWindow = (1...40).allSatisfy { removesTrailingNumber(text(spelling, distance: $0)) }
      #expect(inWindow, "\(spelling)")
      #expect(rule.ranges(in: text(spelling, distance: 41)).isEmpty, "\(spelling)")
      #expect(removesTrailingNumber(spelling + ":\n" + number), "\(spelling)")
      #expect(removesTrailingNumber(spelling + "\nNeste linje " + number), "\(spelling)")
      #expect(rule.ranges(in: spelling + "\nNeste linje\n" + number).isEmpty, "\(spelling)")
    }
  }

  /// P119: a label with a space stands on one line. Two lines are two texts.
  @Test func aLabelWithASpaceStandsOnOneLine() {
    for label in pipelineLabels + ["person nummer", "fødsels nummer"] where label.contains(" ") {
      for space in ["\u{00A0}", "\u{2009}", "\t"] {
        let spelling = label.replacing(" ", with: space)
        #expect(removesTrailingNumber("Ditt \(spelling): \(number)"), "\(label)")
      }
      guard !label.hasSuffix("og personnummer") else { continue }
      let broken = label.replacing(" ", with: "\n")
      #expect(rule.ranges(in: "Ditt \(broken): \(number)").isEmpty, "\(label)")
    }
  }

  /// P105: one character wrong, missing or extra in a label of twelve letters or more.
  @Test(arguments: ["personnummer", "fødselsnummer", "fødselsnummeret", "personnummeret"])
  func aLongLabelMayBeMisread(_ label: String) {
    let letters = Array(label)
    var missed = 0
    for i in letters.indices {
      let before = String(letters[..<i])
      var misread = [before + String(letters[(i + 1)...])]
      // At either end only a letter counts.
      for c in i == 0 || i == letters.count - 1 ? ["x"] : ["x", " ", "7", "."] {
        misread += [before + c + String(letters[(i + 1)...]), before + c + String(letters[i...])]
      }
      for spelling in misread + misread.map({ $0.uppercased() })
      where !removesTrailingNumber("Ditt \(spelling): \(number)") {
        missed += 1
      }
    }
    #expect(missed == 0)
  }

  /// Two errors, a line break inside, another word in front, and words near a short label.
  @Test(arguments: [
    "persnumer", "ersonnumme", "7ersonnummer", "pers0nnumme", "person\nnummer", "personn\nmmer",
    "kundepersonnumme", "KID-personnumme", "personer", "personen", "personn", "fødselsår",
    "fødselsn", "fødselsdag", "passnummer", "telefonnummer", "personalnummer", "journalnummer",
    "fødselsnumre", "personvern", "fnn", "d-nummr", "idnumme",
  ])
  func otherWordsAreNoLabel(_ word: String) {
    #expect(rule.ranges(in: "Ditt \(word) \(number)").isEmpty)
    #expect(rule.ranges(in: "Født 01.02.1990 \(word) 12345").isEmpty)
    #expect(rule.ranges(in: "\(word) 01.02.1990 12345").isEmpty)
    #expect(rule.ranges(in: "12345\n\(word)").isEmpty)
  }

  /// 40,000 characters without whitespace: the time must not grow with the square of that.
  @Test(arguments: [
    "personnumme/", "/", "01020312345/", "x", "personnummex", ".12345", "ø", "010203-12345|",
  ])
  func aLongWordIsQuick(_ piece: String) {
    let page = String(repeating: piece, count: PageLimits.maxCharacters / piece.count)
    let time = ContinuousClock().measure { _ = rule.ranges(in: "\(page) \(number)") }
    #expect(time < .seconds(20))
  }

  @Test func labelListIsComplete() {
    #expect(pipelineLabels.count == 47)
    #expect(Set(pipelineLabels).count == 47)
  }

  @Test(arguments: [" ", "\n", "(", "/", ".", ",", ";", "!", "?", "\t", "|", ":"])
  func labelAfterWordBoundary(_ before: String) {
    #expect(removesTrailingNumber("Ref" + before + "fnr " + number))
  }

  @Test(arguments: ["x", "K", "7", "-", "ø"])
  func labelInsideWordIgnored(_ before: String) {
    #expect(rule.ranges(in: "Ref " + before + "fnr " + number).isEmpty)
  }

  @Test func labelAtStartOfText() {
    #expect(removesTrailingNumber("fnr " + number))
  }

  @Test func idNummerInsideKidNummerIgnored() {
    #expect(rule.ranges(in: "KID-nummer: 01020312345").isEmpty)
    #expect(removesTrailingNumber("ID-nummer: " + number))
  }

  /// P201: as printed in letters and forms.
  @Test(arguments: [
    "Fødsels-nr: ", "Føds.nr.: ", "F nr ", "Identitetsnummer: ", "Norsk ID-nr: ",
    "National identity number: ", "Personal ID number: ", "D number: ", "|Fødselsnummer| ",
    "Navn:Fnr: ", "| Navn |Personnr| ", "Navn:Identitetsnumner: ", "ID number: ",
    "National ID number: ", "Norwegian ID number: ", "Identity number: ",
    "Personal identity number: ",
    "D-number: ", "ID nr: ", "IDnr.: ", "Føds. nr.: ",
  ])
  func labelsOfLettersAndForms(_ label: String) {
    #expect(removesTrailingNumber(label + number))
    #expect(removesTrailingNumber("Se vedlegg.\n" + label + "\n" + number))
  }

  /// The hyphen is no word boundary, whatever stands before the word.
  @Test(arguments: [
    "KID-nummer: ", "|KID-nummer| ", "Betaling:KID-nummer: ", "KID-nr: ", "|KID-nr| ",
    "Kunde-ID-nr: ", "KID:", "KID|", "Kid number: ", "KID nr: ", "KIDnr: ", "|KIDnr| ",
    "Kundeidnr: ", "Betaling:KID nr: ", "KID-number: ",
  ])
  func otherNumbersAreNoIDNumber(_ words: String) {
    for run in ["01020312345", number, "01. 02. 03 - 12345"] {
      #expect(rule.ranges(in: words + run).isEmpty)
    }
  }

  @Test(arguments: ["0102031234", "010203 12345", "010203 123456"])
  func labelCoversTenToTwelveDigits(_ run: String) {
    let text = "Fødselsnummer: " + run
    let ranges = rule.ranges(in: text)
    #expect(ranges.count == 1)
    #expect(ranges.first.map { String(text[$0]) } == run)
  }

  @Test(arguments: ["010203123", "01020312345678"])
  func labelIgnoresOtherLengths(_ run: String) {
    #expect(rule.ranges(in: "Fødselsnummer: " + run).isEmpty)
  }

  @Test func unlabelledInvalidRunLeft() {
    #expect(rule.ranges(in: "Referanse: 010203 12345").isEmpty)
  }
}
