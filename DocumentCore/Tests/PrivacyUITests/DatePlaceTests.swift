import Testing

@testable import PrivacyUI

/// Which words are a date, and which parts of a text give way first when a line is too narrow.
@Suite struct DatePlaceTests {
  /// A date stands in brackets, and "|" is where it breaks.
  @Test(arguments: [
    "Dato: [12.12.|2026]", "[23.01.|2027] er siste frist.", "«[12. 12. |2026]»",
    "Innen [23. januar |2027], og [23 January |2027].", "[Janaayo 23, |2027] waa",
    "Jan. er her: [Jan. 23, |2027]", "1/2-27", "([1.2.|27])", "[23/1/|2027]", "[2027-|01-23]",
    "[12.12.|2026]–[23.01.|2027]", "[1. mars |2027] 12 34 56 78", "[5  mai  |2027]",
    "12 34 56 78", "34-56-78", "(12) 34-56-78", "32.12.2026", "12.13.2026", "12. 12. 26",
    "SAK-2026-12-01", "SAK-12.12.2026", "1.12.26.3", "12.12.20266", "12.12.2026a", "kl. 10.30",
    "23.\n01.2027", "23. januar\n2027", "23. januar", "2027", "1 180 kroner 2027", "5. i 2027", "",
  ])
  func aDateIsKnownByItsShape(marked: String) {
    let characters = Array(marked.filter { !"[|]".contains($0) })
    var found = characters.map(String.init)
    for place in DatePlace.places(in: characters) {
      found[place.range.lowerBound] = "[" + found[place.range.lowerBound]
      found[place.atYear] = "|" + found[place.atYear]
      found[place.range.upperBound - 1] += "]"
    }
    #expect(found.joined() == marked)
  }

  /// "+" is the weakest bond, "|" the one before a year, and "·" is inside a word or a date.
  @Test(arguments: [
    ("«Dato: 12.12.2026»", "«Dato: 12.·12.|2026»"),
    ("innen 23. januar 2027.", "innen 23.·januar|2027."),
    ("Janaayo 23, 2027", "Janaayo·23,|2027"),
    ("(12. 12. 2026)", "(12.·12.|2026)"),
    ("12.12.2026–23.01.2027 i år", "12.·12.|2026–+23.·01.|2027 i år"),
    ("Dato:12.12.2026", "Dato:+12.·12.|2026"),
    ("fra 01.12.2026 12 34, SAK-2026-01", "fra 01.·12.|2026+12+34, SAK-·2026-·01"),
  ])
  func theYearIsPartedBeforeTheDayAndTheMonth(text: String, expected: String) {
    var shown = ""
    for item in FlowItem.items(of: [.text(text)]) {
      switch item.gap.bond {
      case .none: shown += shown.isEmpty ? "" : " "
      case .number: shown += "+"
      case .year: shown += "|"
      case .word: shown += "·"
      }
      if case .word(let word) = item.content {
        shown += word.filter { !["\u{200B}", "\u{2060}"].contains($0) }
      }
    }
    #expect(shown == expected)
  }

  @Test func aLongTextIsNotCutInADate() {
    #expect(
      LineBreaks.drawnBlocks(of: "Møtet er 23. januar 2027 i Oslo", lines: 1)
        == ["Møtet er ", "23. januar 2027 ", "i Oslo"])
  }
}
