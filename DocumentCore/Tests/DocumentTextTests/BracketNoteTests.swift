import Testing

@testable import DocumentText

@Test(arguments: [
  ("Personnummer (5 siffer)", ["(5 siffer)"]),
  ("(6 siffer) og (5 siffer):", ["(6 siffer)", "(5 siffer)"]),
  ("()", ["()"]), ("(12345678901234567890)", ["(12345678901234567890)"]),
  ("(123456789012345678901)", []), ("(5 siffer", []), ("5 siffer)", []), ("(5\nsiffer)", []),
  ("(5\u{2028}siffer)", []), ("((5) siffer)", ["(5)"]), ("(a (5 siffer)", ["(5 siffer)"]), ("", []),
])
func bracketNotesAreShortAndOnOneLine(_ text: String, _ notes: [String]) {
  let chars = Array(text)
  #expect(BracketNote.ranges(in: chars).map { String(chars[$0]) } == notes)
}

@Test(arguments: [
  ("Personnummer (5 siffer)", false), ("Personnummer (5 siffer) 5", true), ("5 (5)", true),
  ("(5 siffer", true), ("Personnummer", false), ("²", false), ("", false),
])
func onlyDigitsOutsideANoteCount(_ text: String, _ expected: Bool) {
  #expect(BracketNote.hasDigitOutside(in: Array(text)) == expected)
}

/// The accented letters are read as the digit 1 but are no line.
@Test func fourCharactersAreReadForALine() {
  let characters = (0...0x24F).compactMap { UnicodeScalar($0) }.map(Character.init)
  #expect(characters.filter(OCRConfusables.isLine) == ["!", "I", "l", "|"])
}
