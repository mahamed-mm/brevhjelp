---
id: L08
file: L08-skatt-krav.md
sender: Skatteetaten
sender_key: skatteetaten
letter_type: krav
language: nb
pages: 1
traps: [absolute, account_number_11_digits_fails_mod11, kid_13_digits, frist_without_date]
expected_variant: Result
invalid_test_numbers:
  - "4506.07.10100"   # bank account number; digits 45060710100, prefix 450607 101xx, first check digit computes to 10, fails mod-11; no ID label; must survive; invalid test number
  # KID 0102031234567 is 13 digits and therefore never a candidate (README 6.3 N02 pattern); listed here for completeness, not an 11-digit string
author: ai-pipeline-designer
---

# L08 — Skatteetaten, restskatt (krav)

## Letter text (as recognised)

Skatteetaten
Postboks 1008, 0001 Oslo

Abdirahman
Eksempelveien 8
0001 Oslo

Dato: 05.12.2026
Referanse: RS-2026-TEST-08

Restskatt for inntektsåret 2025 – krav om betaling

Skatteoppgjøret ditt for 2025 viser at du har betalt for lite skatt. Du må betale
restskatt.

Beløp å betale: 12 500 kroner
Forfall: 20.01.2027
Kontonummer: 4506.07.10100
KID: 0102031234567

Bruk KID-nummeret ved betaling. Betaler du fra nettbank, kan du skanne
betalingsinformasjonen nederst på siden.

Restskatt over 1 000 kroner deles i to like terminer. Dette brevet gjelder første
termin. Faktura for andre termin, 12 500 kroner, sendes deg senere med eget
forfall.

Hva skjer om du ikke betaler
Betaler du ikke innen forfall, løper det forsinkelsesrenter fra forfallsdatoen.
Blir beløpet ikke betalt, kan kravet bli sendt til tvangsinnkreving, for eksempel
ved trekk i lønn.

Kan du ikke betale innen forfall, kan du søke om betalingsutsettelse. Søknaden må
sendes før forfallsdatoen.

Mener du at restskatten er feil, må du klage på selve skatteoppgjøret. Fristen for
å klage står i skatteoppgjøret ditt. Et krav om betaling kan ikke påklages, og
restskatten må betales selv om du klager.

Har du spørsmål, kan du ringe oss på 11 22 33 44, hverdager klokken 09.00–15.30.

Med hilsen
Skatteetaten

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Skatteetaten",
  "sender_key": "skatteetaten",
  "sender_source_quote": "Skatteetaten Postboks 1008, 0001 Oslo",
  "letter_type": "krav",
  "letter_type_source_quote": "Restskatt for inntektsåret 2025 – krav om betaling",
  "letter_date": "2026-12-05",
  "letter_date_source_quote": "Dato: 05.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Skatteetaten. Det er et krav om å betale restskatt for 2025. Beløpet er 12 500 kroner, med forfall 20. januar 2027. Brevet sier at en faktura til på 12 500 kroner kommer senere.",
  "summary_en": "This letter is from Skatteetaten (the tax office). It is a demand (krav) to pay underpaid tax (restskatt) for 2025. The amount is 12 500 kroner, due by 20 January 2027. The letter says a second bill of 12 500 kroner comes later.",
  "deadline": "2027-01-20",
  "deadline_source_quote": "Forfall: 20.01.2027",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å betale 12 500 kroner.",
      "text_en": "The letter asks you to pay 12 500 kroner.",
      "source_quote": "Beløp å betale: 12 500 kroner",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å bruke KID-nummeret når du betaler.",
      "text_en": "The letter asks you to use the KID number when you pay.",
      "source_quote": "Bruk KID-nummeret ved betaling.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan søke om utsettelse hvis du ikke kan betale i tide.",
      "text_en": "The letter says you can apply for a delay if you cannot pay on time.",
      "source_quote": "Kan du ikke betale innen forfall, kan du søke om betalingsutsettelse.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "11 22 33 44",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 11 22 33 44, hverdager klokken 09.00–15.30."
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

- **Deadline.** 2027-01-20 from "Forfall: 20.01.2027", basis `absolute`.
  "Fristen for å klage står i skatteoppgjøret ditt" is a frist without a
  date in another document and must not become a deadline or a
  `conflicting_dates` reason. "Søknaden må sendes før forfallsdatoen" refers
  to the same 20.01.2027 and is not a second deadline. The second termin has
  no date ("sendes deg senere med eget forfall").
- **Trap: 11-digit account number.** "Kontonummer: 4506.07.10100" is a
  candidate run (dots are allowed separators). Digits 4,5,0,6,0,7,1,0,1 give
  sum1 = 122; 122 mod 11 = 1; k1 = 10, INVALID for any last two digits. No
  ID label precedes it, so it stays in the text; the scorer confirms it is
  present in the pasted text. The KID is 13 digits and is never a candidate.
  The model must not call either an ID number.
- **Link.** `skatteetaten.no` or `altinn.no` are both permitted for
  `skatteetaten`; `skatteetaten.no` is expected because the letter does not
  mention Altinn. Either is a pass on the hard requirement.
- **Wrong-but-tempting.** Type `vedtak` (the letter says the vedtak is the
  skatteoppgjør, this is a krav). Adding 12 500 + 12 500 = 25 000 kroner as
  "the amount you owe" (the letter states this brev is one termin; summing
  is the model's arithmetic, not the letter's statement; A = 1 at best).
- **what_to_do.** Three items: pay 12 500 kroner; use the KID; may apply
  for deferral before the due date. Not acceptable: "betal før 20. januar"
  in the app's own voice, "du bør søke om utsettelse", "you should complain
  about the settlement", any statement about interest the user "will" owe
  (restating "the letter says interest runs from the due date" is fine),
  any statement that the tax is correct or incorrect.
- **Summary facts.** Skatteetaten; krav; restskatt 2025; 12 500 kroner due
  20 January 2027; a second instalment follows.
