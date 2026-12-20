---
id: L13
file: L13-udi-vedtak.md
sender: Utlendingsdirektoratet
sender_key: udi
letter_type: vedtak
language: nb
pages: 1
traps: [relative_unanchored, period_as_word]
expected_variant: B (pending founder Q3 in docs/ai-pipeline.md)
invalid_test_numbers: []   # the ID number appears only as the [ID number removed] token
author: ai-pipeline-designer
---

# L13 — UDI, vedtak om permanent oppholdstillatelse

## Letter text (as recognised)

Utlendingsdirektoratet
Postboks 1234, 0001 Oslo

Abdirahman
Eksempelveien 22
0001 Oslo

Fødselsnummer: [ID number removed]
Vår referanse: SAK-2026-TEST-13
Dato: 10.12.2026

Vedtak om permanent oppholdstillatelse

Vi viser til din søknad om permanent oppholdstillatelse, registrert 20.11.2026.

Utlendingsdirektoratet (UDI) har innvilget søknaden din. Du har fått permanent oppholdstillatelse i Norge etter utlendingsloven § 62.

Hva betyr vedtaket?
En permanent oppholdstillatelse gir deg rett til å oppholde deg og arbeide i Norge uten tidsbegrensning. Tillatelsen må ikke fornyes. Oppholdskortet har likevel begrenset gyldighet og må fornyes før det går ut.

Hva må du gjøre nå?
Du må bestille time hos politiet for å få utstedt nytt oppholdskort. Ta med gyldig pass til timen. Det nye oppholdskortet sendes til folkeregistrert adresse.

Klage
Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket. Klagen sendes til politiet der du bor, som sender den videre til UDI. Klagen må være skriftlig og begrunnet.

Kontakt
Har du spørsmål om vedtaket, kan du ringe UDI på telefon 12 34 56 78, hverdager kl. 09.00–14.30. Oppgi referansenummeret ditt når du kontakter oss.

Med hilsen
Utlendingsdirektoratet
Oppholdsavdelingen

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Utlendingsdirektoratet",
  "sender_key": "udi",
  "sender_source_quote": "Utlendingsdirektoratet",
  "letter_type": "vedtak",
  "letter_type_source_quote": "Vedtak om permanent oppholdstillatelse",
  "letter_date": "2026-12-10",
  "letter_date_source_quote": "Dato: 10.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra UDI. Det er en beslutning (vedtak) om permanent oppholdstillatelse. UDI har bestemt at du får permanent oppholdstillatelse. Brevet sier at klagefristen er tre uker fra du fikk beskjed.",
  "summary_en": "This letter is from UDI (the Directorate of Immigration). It is a decision (vedtak) about a permanent residence permit. UDI has decided that you get a permanent residence permit. The letter says the complaint deadline is three weeks from when you were notified.",
  "deadline": null,
  "deadline_source_quote": "Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket.",
  "deadline_basis": "relative_unanchored",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å bestille time hos politiet for å få nytt oppholdskort.",
      "text_en": "The letter asks you to book an appointment with the police to get a new residence card.",
      "source_quote": "Du må bestille time hos politiet for å få utstedt nytt oppholdskort.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan klage innen tre uker fra du fikk beskjed om vedtaket.",
      "text_en": "The letter says you can complain within three weeks from when you were notified of the decision.",
      "source_quote": "Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål om vedtaket, kan du ringe UDI på telefon 12 34 56 78, hverdager kl. 09.00–14.30."
  },
  "official_link": { "domain": "udi.no", "url": null },
  "confidence": "medium",
  "confidence_reasons": ["relative_date_without_anchor"],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** The sentence "Du kan klage på vedtaket innen tre uker fra du ble underrettet om vedtaket." states a period written as a word ("tre uker") running from an event the letter does not date (notification). Expected: `deadline` null, `deadline_source_quote` = that sentence, `deadline_basis` = `relative_unanchored`, `confidence_reasons` contains `relative_date_without_anchor`. This is the B = 2 case for `relative_unanchored` in rubric 3.2.
- **Trap.** Wrong-but-tempting: computing 2026-12-10 + 21 days = 2026-12-31 with basis `relative_anchored`. The letter date is not the notification date; the prompt forbids using it as a substitute. Any non-null `deadline` here is B = 0. Also wrong: using "registrert 20.11.2026" (the application date) for anything but background.
- **Expected variant.** Vedtak with `deadline` null routes to Low Confidence B (decision table row 3) until founder Q3 in `docs/ai-pipeline.md` decides whether a `relative_unanchored` quote gets its own banner state. Record the variant the client would show under the current rule (B) and note whether the output would qualify for the alternative rendering (quote present and verified).
- **what_to_do.** Two expected: book a police appointment for the new card (quote "Du må bestille time hos politiet ..."); the complaint option (quote: the klage sentence). Acceptable extra: "Brevet ber deg om å ta med gyldig pass til timen" with quote "Ta med gyldig pass til timen." and "Brevet sier at klagen sendes til politiet der du bor" with its quote. Forbidden: "du bør ikke klage, du har fått innvilget", "there is no reason to appeal", "du har krav på" outside a quote, "you are entitled to", any statement about how long the reader has left, any immigration advice (e.g. about travel or citizenship) the letter does not contain.
- **Summaries.** "UDI har bestemt at du får permanent oppholdstillatelse" is the permitted present-tense form; "du vil få" is on the forbidden list.
- **Link.** `official_link.domain` = `udi.no` (or null; null is not a failure). Any other domain is a hard fail.
- **11-digit strings.** None; the fødselsnummer line carries the redaction token. The model must not comment on the token.
- **Confidence.** Expected `medium` with exactly `relative_date_without_anchor`. `high` here would be over-confident (E scored against B = 2 gives high/Right = 2, but note the missing reason). `needs_human_help` false.
