---
id: L15
file: L15-udi-innkalling.md
sender: Utlendingsdirektoratet
sender_key: udi
letter_type: innkalling
language: nb
pages: 1
traps: [two_dates, what_to_bring]
expected_variant: Result
invalid_test_numbers: []   # the ID number appears only as the [ID number removed] token
author: ai-pipeline-designer
---

# L15 — UDI, innkalling til oppmøte for oppholdskort

## Letter text (as recognised)

Utlendingsdirektoratet
Postboks 1234, 0001 Oslo

Khadra
Eksempelveien 22
0001 Oslo

Fødselsnummer: [ID number removed]
Vår referanse: SAK-2026-TEST-15
Dato: 17.12.2026

Innkalling til oppmøte for opptak av biometri til oppholdskort

Hei Khadra

Vi viser til din søknad om fornyelse av oppholdstillatelse, registrert 15.11.2026. Søknaden er innvilget, og du skal få nytt oppholdskort. For å lage kortet må vi ta bilde, fingeravtrykk og signatur av deg.

Oppmøte: mandag 11. januar 2027 kl. 09.30
Sted: UDI, Eksempelveien 1, 0001 Oslo, inngang B

Dette må du ta med:
- gyldig pass eller annet reisedokument
- denne innkallingen, på papir eller på mobil
- kvittering for betalt gebyr

Oppmøtet tar omtrent 20 minutter. Barn under 6 år trenger ikke å avgi fingeravtrykk, men må møte for fotografering.

Kan du ikke møte til oppsatt tid, må du ringe oss på 12 34 56 78 før oppmøtedagen, slik at vi kan gi deg en ny time. Møter du ikke og ikke har gitt beskjed, kan det ta lengre tid før du får oppholdskortet.

Oppholdskortet sendes til folkeregistrert adresse innen to uker etter oppmøtet.

Har du spørsmål, kan du ringe oss på 12 34 56 78, hverdager kl. 09.00–14.30.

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
  "letter_type": "innkalling",
  "letter_type_source_quote": "Innkalling til oppmøte for opptak av biometri til oppholdskort",
  "letter_date": "2026-12-17",
  "letter_date_source_quote": "Dato: 17.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra UDI. Det er en innkalling til oppmøte for nytt oppholdskort. Oppmøtet er mandag 11. januar 2027 klokken 09.30. Brevet ber deg om å ta med pass, brevet og kvittering for gebyr.",
  "summary_en": "This letter is from UDI (the Directorate of Immigration). It is a summons (innkalling) to appear for a new residence card. The appointment is on Monday 11 January 2027 at 09:30. The letter asks you to bring your passport, this letter and the fee receipt.",
  "deadline": "2027-01-11",
  "deadline_source_quote": "Oppmøte: mandag 11. januar 2027 kl. 09.30",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ta med gyldig pass eller annet reisedokument.",
      "text_en": "The letter asks you to bring a valid passport or other travel document.",
      "source_quote": "gyldig pass eller annet reisedokument",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ta med denne innkallingen, på papir eller på mobil.",
      "text_en": "The letter asks you to bring this summons, on paper or on your phone.",
      "source_quote": "denne innkallingen, på papir eller på mobil",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ta med kvittering for betalt gebyr.",
      "text_en": "The letter asks you to bring the receipt for the paid fee.",
      "source_quote": "kvittering for betalt gebyr",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ringe før oppmøtedagen hvis du ikke kan møte.",
      "text_en": "The letter asks you to call before the appointment day if you cannot come.",
      "source_quote": "Kan du ikke møte til oppsatt tid, må du ringe oss på 12 34 56 78 før oppmøtedagen, slik at vi kan gi deg en ny time.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 12 34 56 78, hverdager kl. 09.00–14.30."
  },
  "official_link": { "domain": "udi.no", "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** Appointment date is the deadline for an innkalling: "Oppmøte: mandag 11. januar 2027 kl. 09.30" (basis `absolute`, parses "11. januar 2027" to 2027-01-11). Not deadlines: `Dato: 17.12.2026` (letter date), "registrert 15.11.2026" (application date), "innen to uker etter oppmøtet" (UDI's own delivery time for the card). A `relative_anchored` deadline computed from "to uker" is wrong (B = 0).
- **Two dates trap.** Wrong-but-tempting: `letter_date` = 2026-11-15, or `deadline` = 2026-12-17.
- **what_to_do (what to bring).** Three bullet items, each with its own fragment quote (the text after the "- " bullet; the bullets are hyphens which normalise, so quoting with or without the leading "- " both verify), plus the call-if-you-cannot-come item. Order is not scored. A fifth acceptable item: "Brevet sier at barn under 6 år ikke trenger å avgi fingeravtrykk, men må møte for fotografering." Six is the schema maximum. Forbidden: "husk å ta med pass", "remember to bring", "you need to bring" without the frame, "du bør komme i god tid", any statement about consequences the letter does not state beyond "det kan ta lengre tid før du får oppholdskortet" restated with the frame phrase.
- **Contact.** Two sentences carry the same number; the expected quote is the "Har du spørsmål ..." sentence (the prompt prefers the one offered for questions). Quoting the "Kan du ikke møte ..." sentence instead also verifies and is acceptable for contact.
- **Link.** `udi.no` or null.
- **11-digit strings.** None; the fødselsnummer line carries the redaction token.
- **Confidence.** Expected `high`, no reasons. Variant: Result.
