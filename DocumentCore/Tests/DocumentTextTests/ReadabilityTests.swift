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

@Test func l01BodyIsNotTooLittleText() {
  let body = """
    NAV Arbeid og ytelser
    Postboks 1001, 0001 Oslo

    Hodan
    Eksempelveien 1
    0001 Oslo

    Dato: 10.12.2026
    Saksnummer: SAK-2026-TEST-01
    Fødselsnummer: [ID number removed]

    Vedtak om dagpenger

    Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026.

    Dagpengene utgjør 1 180 kroner per dag før skatt. Beløpet er beregnet ut fra
    inntekten din de siste 12 månedene. Dagpenger utbetales for fem dager i uken.

    For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være
    registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.

    Begrunnelse
    Vi har lagt til grunn at arbeidstiden din er redusert med minst 50 prosent, og at
    du har hatt inntekt over minstekravet. Vedtaket er gjort etter reglene om dagpenger
    i folketrygdloven.

    Du har rett til å klage
    Du kan klage på vedtaket. Klagefristen er 6 uker fra du mottok vedtaket. Klagen
    sender du til NAV Arbeid og ytelser på adressen over, eller digitalt via Ditt NAV.
    Forklar hva du mener er feil, og legg ved dokumentasjon dersom du har det.

    Innsyn
    Du har rett til å se dokumentene i saken din.

    Har du spørsmål, kan du ringe oss på 12 34 56 78. Telefonen er åpen mandag til
    fredag klokken 09.00–15.00.

    Med vennlig hilsen
    NAV Arbeid og ytelser
    """
  #expect(!Readability.isTooLittleText(body))
}

@Test func readabilityDoesNotTrapOnMultiScalarLowercase() {
  // U+0130 lowercases to two scalars; U+1E9E is capital sharp s.
  let text = Array(repeating: "\u{0130}stanbul \u{1E9E}traße tkst", count: 30).joined(
    separator: " ")
  _ = Readability.isTooLittleText(text)
  _ = Readability.isTooLittleText("\u{0130} \u{1E9E}")
}
