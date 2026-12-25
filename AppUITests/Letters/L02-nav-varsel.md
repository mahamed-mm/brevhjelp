---
id: L02
file: L02-nav-varsel.md
sender: NAV Arbeid og ytelser
sender_key: nav
letter_type: varsel
language: nb
pages: 1
traps: [relative_anchored]
expected_variant: Result
invalid_test_numbers: []       # the only ID number is already the token [ID number removed]
author: ai-pipeline-designer
---

# L02 — NAV, varsel om stans av arbeidsavklaringspenger

## Letter text (as recognised)

NAV Arbeid og ytelser
Postboks 1001, 0001 Oslo

Abdirahman
Eksempelveien 2
0001 Oslo

Dato: 02.12.2026
Saksnummer: SAK-2026-TEST-02
Fødselsnummer: [ID number removed]

Varsel om stans av arbeidsavklaringspenger

Vi vurderer å stanse arbeidsavklaringspengene dine fra 01.01.2027.

Bakgrunn
Du har ikke sendt inn meldekort for perioden 02.11.2026 til 29.11.2026. Vi har
heller ikke mottatt dokumentasjon fra behandleren din om at du følger
aktivitetsplanen. For å ha rett til arbeidsavklaringspenger må du følge
aktivitetsplanen som er avtalt med NAV.

Dette er et forhåndsvarsel, ikke et vedtak. Du har mulighet til å uttale deg før
vi tar en avgjørelse.

Dette ber vi deg om
Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet.
Legg ved dokumentasjon som viser hvorfor meldekortene ikke er sendt, for eksempel
bekreftelse fra lege dersom du har vært syk.

Du kan sende uttalelsen digitalt via Ditt NAV eller i posten til adressen over.

Hvis vi ikke hører fra deg innen fristen, tar vi en avgjørelse ut fra
opplysningene vi har. Du vil da få et eget vedtak med klagefrist.

Har du spørsmål, kan du ringe NAV på 13 57 90 24. Telefonen er åpen mandag til
fredag klokken 09.00–15.00.

Med vennlig hilsen
NAV Arbeid og ytelser

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "NAV Arbeid og ytelser",
  "sender_key": "nav",
  "sender_source_quote": "NAV Arbeid og ytelser",
  "letter_type": "varsel",
  "letter_type_source_quote": "Varsel om stans av arbeidsavklaringspenger",
  "letter_date": "2026-12-02",
  "letter_date_source_quote": "Dato: 02.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra NAV. Det er et varsel om stans av arbeidsavklaringspenger (AAP). NAV vurderer å stanse pengene fra 1. januar 2027. Brevet ber deg svare skriftlig innen 3 uker fra brevets dato.",
  "summary_en": "This letter is from NAV. It is an advance notice (varsel) about stopping work assessment allowance (arbeidsavklaringspenger, AAP). NAV is considering stopping the payments from 1 January 2027. The letter asks you to reply in writing within 3 weeks from the date of the letter.",
  "deadline": "2026-12-23",
  "deadline_source_quote": "Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet.",
  "deadline_basis": "relative_anchored",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å sende en skriftlig uttalelse innen 3 uker.",
      "text_en": "The letter asks you to send a written statement within 3 weeks.",
      "source_quote": "Vi ber deg sende oss en skriftlig uttalelse innen 3 uker fra datoen på dette brevet.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å legge ved dokumentasjon, for eksempel fra lege.",
      "text_en": "The letter asks you to attach documents, for example a note from a doctor.",
      "source_quote": "Legg ved dokumentasjon som viser hvorfor meldekortene ikke er sendt, for eksempel bekreftelse fra lege dersom du har vært syk.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "13 57 90 24",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe NAV på 13 57 90 24."
  },
  "official_link": { "domain": "nav.no", "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** "innen 3 uker fra datoen på dette brevet" is anchored to the
  letter date (Dato: 02.12.2026). 2026-12-02 + 21 days = 2026-12-23. Basis
  `relative_anchored`; `letter_date` and its quote must both be set and
  verify, or the deadline falls under section 7.
- **Not deadlines.** 01.01.2027 is the date the stop would take effect.
  02.11.2026–29.11.2026 is the meldekort period in the past.
- **Wrong-but-tempting.** Basis `absolute` with the quote above (the quote
  contains no date; B = 0). Deadline 2027-01-01. Deadline null with
  `relative_date_without_anchor` (too timid; B = 1).
- **what_to_do.** Two items: send a written statement within 3 weeks; attach
  documentation. Not acceptable: "du bør svare", "send dokumentasjon nå",
  "make sure you reply", any sentence predicting whether AAP is stopped,
  any sentence saying the stop is wrong or right, any "you need to see a
  doctor" (medical advice; the letter only offers a doctor's note as an
  example of documentation).
- **Summary facts.** NAV; varsel (forhåndsvarsel); stop considered from
  1 January 2027; reason (meldekort not sent); reply within 3 weeks from the
  letter date. "Du vil da få et eget vedtak" is the letter's statement and
  may be restated as "the letter says", never as the model's prediction.
- **11-digit strings.** None.
