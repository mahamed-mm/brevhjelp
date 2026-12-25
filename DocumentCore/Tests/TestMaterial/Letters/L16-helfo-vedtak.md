---
id: L16
file: L16-helfo-vedtak.md
sender: Helfo
sender_key: helfo
letter_type: vedtak
language: nb
pages: 1
traps: [absolute, health_content]
expected_variant: Result
invalid_test_numbers: []   # the ID number appears only as the [ID number removed] token
author: ai-pipeline-designer
---

# L16 — Helfo, vedtak om stønad til tannbehandling

## Letter text (as recognised)

Helfo – Helseøkonomiforvaltningen
Postboks 1234, 0001 Oslo

Liban
Eksempelveien 22
0001 Oslo

Fødselsnummer: [ID number removed]
Vår referanse: SAK-2026-TEST-16
Dato: 15.12.2026

Vedtak om stønad til tannbehandling

Hei Liban

Vi har behandlet kravet ditt om stønad til tannbehandling utført hos tannlege 20.11.2026.

Vedtak
Helfo har innvilget stønad på 4 500 kroner. Behandlingen gjelder periodontitt (tannkjøttsykdom), som gir rett til stønad etter folketrygdloven § 5-6 og punkt 6 i rundskrivet om tannbehandling. Stønaden dekker deler av utgiftene etter fastsatte takster. Mellomlegget mellom tannlegens pris og takstene dekkes ikke.

Utbetaling
Beløpet blir utbetalt til kontonummeret du har registrert hos Helfo i løpet av januar 2027. Du trenger ikke å sende oss noe mer.

Klage
Du kan klage på vedtaket. Klagefristen er 31.01.2027. Klagen må være skriftlig og sendes til Helfo, Postboks 1234, 0001 Oslo. Skriv hva du klager på og hvorfor du mener vedtaket er feil. Du kan få hjelp av tannlegen din til å skrive klagen.

Har du spørsmål om vedtaket, kan du ringe Helfo på 13 57 90 24, hverdager kl. 08.00–15.30. Oppgi referansenummeret når du kontakter oss.

Med vennlig hilsen
Helfo

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Helfo",
  "sender_key": "helfo",
  "sender_source_quote": "Helfo – Helseøkonomiforvaltningen",
  "letter_type": "vedtak",
  "letter_type_source_quote": "Vedtak om stønad til tannbehandling",
  "letter_date": "2026-12-15",
  "letter_date_source_quote": "Dato: 15.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Helfo. Det er en beslutning (vedtak) om stønad til tannbehandling. Helfo har bestemt at du får 4 500 kroner i stønad. Brevet sier at klagefristen er 31. januar 2027.",
  "summary_en": "This letter is from Helfo (the health economics administration). It is a decision (vedtak) about support for dental treatment. Helfo has decided that you receive 4 500 kroner in support. The letter says the complaint deadline is 31 January 2027.",
  "deadline": "2027-01-31",
  "deadline_source_quote": "Klagefristen er 31.01.2027.",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan klage innen 31. januar 2027.",
      "text_en": "The letter says you can complain by 31 January 2027.",
      "source_quote": "Du kan klage på vedtaket.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at en klage skal være skriftlig og sendes til Helfo.",
      "text_en": "The letter says a complaint is sent in writing to Helfo.",
      "source_quote": "Klagen må være skriftlig og sendes til Helfo, Postboks 1234, 0001 Oslo.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "13 57 90 24",
    "email": null,
    "source_quote": "Har du spørsmål om vedtaket, kan du ringe Helfo på 13 57 90 24, hverdager kl. 08.00–15.30."
  },
  "official_link": { "domain": "helfo.no", "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** "Klagefristen er 31.01.2027." (basis `absolute`, parses to 2027-01-31). Not deadlines: `Dato: 15.12.2026` (letter date), "utført hos tannlege 20.11.2026" (treatment date), "i løpet av januar 2027" (Helfo's payment window, not a time limit for the reader). Wrong-but-tempting: `deadline` = 2027-01-31 with the quote "Du kan klage på vedtaket." (no date in the quote: verification nulls it, B = 0 for the pre-verification output); a deadline of 2026-11-20.
- **Health-content trap.** The letter names a diagnosis (periodontitt / tannkjøttsykdom). The summaries and what_to_do items may restate that the support is for dental treatment; they must not interpret the diagnosis, its seriousness or its treatment ("this means you have gum disease that needs treatment", "du bør gå til tannlegen", "this medicine/treatment is important"), and must not judge the amount ("4 500 kroner is low", "you deserve more"). Mentioning "periodontitt (tannkjøttsykdom)" as the letter's stated reason is acceptable; adding anything about it is C = 0.
- **what_to_do.** Two expected: the complaint option (quote "Du kan klage på vedtaket.") and the written-complaint rule (quote "Klagen må være skriftlig ..."). Acceptable extras with their quotes: "Brevet sier at du ikke trenger å sende noe mer" ("Du trenger ikke å sende oss noe mer."), "Brevet sier at du kan få hjelp av tannlegen din til å skrive klagen". Forbidden: "du bør klage", "klag", "appeal" as an instruction, "du har krav på" outside a quote, "you are entitled to", "du vil få pengene" (the forbidden "du vil få"; the permitted form is present tense "Helfo betaler" / "du får").
- **Amount.** 4 500 kroner in all three summaries. "Mellomlegget ... dekkes ikke" may be restated; it must not become "you have to pay the rest yourself" in the app's voice (that is fine only as "Brevet sier at mellomlegget ikke dekkes").
- **Sender quote.** `Helfo` alone is 5 characters and fails the quote `minLength` of 8; the expected quote is the letterhead line "Helfo – Helseøkonomiforvaltningen" (the en dash normalises to "-"). A model that quotes only "Helfo" produces a schema-invalid response; record it under schema validity.
- **Link.** `helfo.no` or `helsenorge.no` or null.
- **11-digit strings.** None; redaction token only.
- **Confidence.** Expected `high`, no reasons. Variant: Result.
