import Testing

@testable import DocumentText

private let letterBody = """
  Vedtak om dagpenger. Du har fått innvilget dagpenger fra 2. januar 2026.
  Vedtaket gjelder i 104 uker. Du må sende meldekort hver 14. dag, og du må
  sende det senest innen fristen som står i brevet. Hvis du har spørsmål,
  kan du ringe oss på telefon 55 55 33 33 eller skrive til oss på nettsiden.
  """

@Test func tooLittleText() {
  #expect(!Readability.isTooLittleText(letterBody))

  // 79 letters or digits, spread over enough words.
  let seventyNine = String(repeating: "ab ", count: 39) + "a"
  #expect(seventyNine.filter { $0.isLetter }.count == 79)
  #expect(Readability.isTooLittleText(seventyNine))

  // Plenty of characters but only 11 tokens of 2+ letters.
  let elevenTokens = Array(repeating: "bokstaver", count: 11).joined(separator: " ")
  #expect(elevenTokens.count > 80)
  #expect(Readability.isTooLittleText(elevenTokens))

  func mix(vowelless: Int) -> String {
    let bad = Array(repeating: "tkstbrnd", count: vowelless)
    let good = Array(repeating: "bokser", count: 25 - vowelless)
    return (bad + good).joined(separator: " ")
  }
  #expect(Readability.isTooLittleText(mix(vowelless: 9)))  // 36 %
  #expect(!Readability.isTooLittleText(mix(vowelless: 8)))  // 32 %
}
