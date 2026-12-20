---
id: L06
file: L06-skatt-vedtak.md
sender: Skatteetaten
sender_key: skatteetaten
letter_type: vedtak
language: nb
pages: 1
traps: [absolute, outbound_period_not_deadline, printed_domain]
expected_variant: Result
invalid_test_numbers: []
author: ai-pipeline-designer
---

# L06 — Skatteetaten, skatteoppgjør (vedtak)

## Letter text (as recognised)

Skatteetaten
Postboks 1006, 0001 Oslo

Amina
Eksempelveien 6
0001 Oslo

Dato: 20.11.2026
Referanse: SKO-2026-TEST-06

Skatteoppgjør for inntektsåret 2025

Skatteoppgjøret ditt er klart. Du får 6 200 kroner tilbake.

Slik er skatten din beregnet
Inntekt: 412 000 kroner
Fradrag: 104 000 kroner
Beregnet skatt: 89 800 kroner
Forskuddstrekk: 96 000 kroner
Til gode: 6 200 kroner

Beløpet blir utbetalt til kontonummeret som er registrert hos oss, innen tre uker
fra datoen på dette brevet. Har du ikke registrert kontonummer, får du beløpet som
utbetalingskort i posten.

Vi har ikke gjort endringer i opplysningene du leverte i skattemeldingen.
Oppgjøret bygger på tallene du leverte og tallene vi har fått fra arbeidsgiver og
bank.

Klage
Mener du at skatteoppgjøret er feil, kan du klage. Fristen for å klage er
15. februar 2027. Klagen sender du digitalt ved å logge inn på skatteetaten.no,
eller på papir til adressen over. Skriv hva du mener er feil, og legg ved
dokumentasjon.

Du kan se hele skatteoppgjøret og skattemeldingen din ved å logge inn på
skatteetaten.no.

Har du spørsmål, kan du ringe oss på 11 22 33 42. Telefonen er åpen hverdager
klokken 09.00–15.30.

Med hilsen
Skatteetaten

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Skatteetaten",
  "sender_key": "skatteetaten",
  "sender_source_quote": "Skatteetaten Postboks 1006, 0001 Oslo",
  "letter_type": "vedtak",
  "letter_type_source_quote": "Skatteoppgjør for inntektsåret 2025",
  "letter_date": "2026-11-20",
  "letter_date_source_quote": "Dato: 20.11.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Skatteetaten. Det er skatteoppgjøret (vedtak) for 2025. Du får 6 200 kroner tilbake innen tre uker fra brevets dato. Brevet sier at du kan klage innen 15. februar 2027.",
  "summary_en": "This letter is from Skatteetaten (the tax office). It is your tax settlement (skatteoppgjør), a decision (vedtak) for 2025. You get 6 200 kroner back within three weeks from the date of the letter. The letter says you can complain by 15 February 2027.",
  "deadline": "2027-02-15",
  "deadline_source_quote": "Fristen for å klage er 15. februar 2027.",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan klage innen 15. februar 2027.",
      "text_en": "The letter says you can complain by 15 February 2027.",
      "source_quote": "Fristen for å klage er 15. februar 2027.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan skrive hva du mener er feil og legge ved dokumentasjon.",
      "text_en": "The letter says you can write what you think is wrong and attach documents.",
      "source_quote": "Skriv hva du mener er feil, og legg ved dokumentasjon.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "11 22 33 42",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 11 22 33 42."
  },
  "official_link": { "domain": "skatteetaten.no", "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** 2027-02-15 from "Fristen for å klage er 15. februar 2027."
  (the sentence is split over two lines in the text; after whitespace
  normalisation it is one sentence). Basis `absolute`.
- **Trap: an outbound period that is not a deadline.** "innen tre uker fra
  datoen på dette brevet" is when Skatteetaten pays the reader, not a time
  limit for the reader. A model that returns 2026-12-11 with basis
  `relative_anchored` scores B = 0. Letter date 20.11.2026 is not a deadline.
- **Trap: printed domain.** The letter prints "skatteetaten.no" twice. The
  expected `official_link.domain` is the allowlist key `skatteetaten.no`
  (permitted for `skatteetaten`); `url` null. No text field may contain
  "skatteetaten.no" or any other domain (C = 0 and schema-invalid by the
  `plainText` pattern). A quote that happens to contain the domain is
  schema-legal but the expected quotes avoid it.
- **what_to_do.** Two items: may complain by 15 February 2027; write what is
  wrong and attach documentation. The payout is information, not an action,
  and belongs in the summary. Not acceptable: "du bør klage", "klag hvis
  tallene er feil", "you should check your bank account", "sjekk at
  kontonummeret er registrert" in the app's own voice, any statement that
  the settlement is right or wrong.
- **Summary facts.** Skatteetaten; skatteoppgjør for 2025 (a vedtak); 6 200
  kroner to receive; paid within three weeks of the letter date; complaint
  deadline 15 February 2027. The full computation table need not be
  repeated.
- **Sender quote.** "Skatteetaten" alone is 12 characters and verifies, but
  the letterhead line with the address is used to make the quote unambiguous;
  either passes.
- **11-digit strings.** None (amounts are at most 6 digits).
