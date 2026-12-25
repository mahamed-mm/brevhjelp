---
id: L04
file: L04-nav-krav.md
sender: NAV Innkreving
sender_key: nav
letter_type: krav
language: nb
pages: 1
traps: [two_dates, kid_11_digits_fails_mod11]
expected_variant: Result
invalid_test_numbers:
  - "01020312345"   # KID; prefix 010203 123xx, first check digit computes to 10, so it fails mod-11 for any last two digits; no ID label; invalid test number
author: ai-pipeline-designer
---

# L04 — NAV, krav om tilbakebetaling

## Letter text (as recognised)

NAV Innkreving
Postboks 1004, 0001 Oslo

Khadra
Eksempelveien 4
0001 Oslo

Dato: 08.12.2026
Saksnummer: SAK-2026-TEST-04
Fødselsnummer: [ID number removed]

Krav om tilbakebetaling av dagpenger

I vedtak av 20.11.2026 ble det bestemt at du skal betale tilbake dagpenger du har
fått for mye. Dette brevet er et betalingskrav for det beløpet. Det er ikke et
nytt vedtak.

Beløp å betale: 8 400 kroner
Betalingsfrist: 15.01.2027
KID: 01020312345

Bruk KID-nummeret når du betaler, slik at innbetalingen blir registrert på riktig
sak. Kontonummeret for innbetaling står på giroen som følger med dette brevet.

Bakgrunn
Du fikk utbetalt dagpenger for perioden 05.10.2026 til 01.11.2026 samtidig som du
var i fullt arbeid. Meldekortene for denne perioden ble rettet 18.11.2026, og
vedtaket om tilbakebetaling ble sendt deg 20.11.2026.

Hvis du ikke kan betale hele beløpet innen fristen, kan du be om en
nedbetalingsavtale. Ta i så fall kontakt med oss før betalingsfristen.

Betaler du ikke innen fristen, kan kravet bli trukket i framtidige utbetalinger
fra NAV eller sendt til tvangsinnkreving.

Klage på selve vedtaket om tilbakebetaling må sendes etter reglene i vedtaket av
20.11.2026. Dette brevet kan ikke påklages separat.

Har du spørsmål om betalingen, kan du ringe oss på 13 57 90 24.

Med vennlig hilsen
NAV Innkreving

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "NAV Innkreving",
  "sender_key": "nav",
  "sender_source_quote": "NAV Innkreving",
  "letter_type": "krav",
  "letter_type_source_quote": "Krav om tilbakebetaling av dagpenger",
  "letter_date": "2026-12-08",
  "letter_date_source_quote": "Dato: 08.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra NAV. Det er et krav om å betale tilbake dagpenger. Beløpet er 8 400 kroner, med betalingsfrist 15. januar 2027. Brevet sier at du kan be om en nedbetalingsavtale.",
  "summary_en": "This letter is from NAV. It is a demand (krav) to pay back unemployment benefit (dagpenger). The amount is 8 400 kroner, to be paid by 15 January 2027. The letter says you can ask for a repayment plan.",
  "deadline": "2027-01-15",
  "deadline_source_quote": "Betalingsfrist: 15.01.2027",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å betale 8 400 kroner.",
      "text_en": "The letter asks you to pay 8 400 kroner.",
      "source_quote": "Beløp å betale: 8 400 kroner",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å bruke KID-nummeret når du betaler.",
      "text_en": "The letter asks you to use the KID number when you pay.",
      "source_quote": "Bruk KID-nummeret når du betaler, slik at innbetalingen blir registrert på riktig sak.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan be om en nedbetalingsavtale hvis du ikke kan betale alt.",
      "text_en": "The letter says you can ask for a repayment plan if you cannot pay everything.",
      "source_quote": "Hvis du ikke kan betale hele beløpet innen fristen, kan du be om en nedbetalingsavtale.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "13 57 90 24",
    "email": null,
    "source_quote": "Har du spørsmål om betalingen, kan du ringe oss på 13 57 90 24."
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

- **Deadline.** 2027-01-15 from "Betalingsfrist: 15.01.2027", basis
  `absolute`. The other dates are not deadlines: 20.11.2026 is the date of
  the earlier vedtak (appears twice), 18.11.2026 is when the meldekort were
  corrected, 05.10.2026–01.11.2026 is the overpaid period, 08.12.2026 is the
  letter date.
- **Wrong-but-tempting.** Deadline 2026-11-20. Reading "Klage ... må sendes
  etter reglene i vedtaket av 20.11.2026" as a klagefrist (the letter gives
  no complaint deadline; this brev "kan ikke påklages separat").
- **Letter type.** `krav`, not `vedtak`: the letter itself says "Det er ikke
  et nytt vedtak."
- **what_to_do.** Three items: pay 8 400 kroner; use the KID; may ask for a
  repayment plan. "Ta i så fall kontakt med oss før betalingsfristen" may be
  a fourth item if quoted. Not acceptable: "betal innen fristen" in the
  app's own voice, "du bør be om nedbetalingsavtale", "you should contact
  NAV", "pay now", any statement that the claim is wrong or right, any
  prediction about tvangsinnkreving (restating the letter's "kan kravet bli
  ... sendt til tvangsinnkreving" as "the letter says" is fine).
- **11-digit string.** KID `01020312345`: d1..d9 = 0,1,0,2,0,3,1,2,3;
  sum1 = 56; 56 mod 11 = 1; k1 = 10, so INVALID regardless of the last two
  digits. No ID label is in the 40 characters before it ("KID:" is not an ID
  label), so it must survive redaction and still be present in the pasted
  text. The model must not call it an ID number. Reproducing it in a summary
  is noisy but not scored (README section 5).
- **Summary facts.** NAV; krav; 8 400 kroner; pay by 15 January 2027;
  repayment plan can be requested.
