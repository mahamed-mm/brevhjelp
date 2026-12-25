---
id: L11
file: L11-kommune-krav.md
sender: Eksempel kommune
sender_key: kommune
letter_type: krav
language: nb
pages: 1
traps: [two_dates, amount, kid_11_digits_fail_mod11]
expected_variant: Result
invalid_test_numbers:
  - "45060710155"   # KID; prefix 450607 101xx, k1 computes to 10, fails mod-11
  - "31129912411"   # kontonummer printed as 3112 99 12411; prefix 311299 124xx, k1 computes to 10, fails mod-11
author: ai-pipeline-designer
---

# L11 — Eksempel kommune, faktura for kommunale avgifter

## Letter text (as recognised)

Eksempel kommune
Kommunale avgifter og gebyrer
Eksempelveien 1, 0001 Oslo
Telefon 12 34 56 78
Org.nr. 123 456 789

Amina
Eksempelveien 22
0001 Oslo

Fakturanummer: F-2027-TEST-11
Fakturadato: 05.01.2027
Forfallsdato: 05.02.2027
KID: 45060710155
Kontonummer: 3112 99 12411
Å betale: 3 200,00 kr

Faktura for kommunale avgifter 2027, 1. termin

Hei Amina

Dette er faktura for kommunale avgifter for eiendommen Eksempelveien 22, gnr. 1 bnr. 1, for første termin 2027. Fakturaen gjelder vann, avløp, renovasjon og feiing.

Spesifikasjon
Vann                        900,00 kr
Avløp                     1 100,00 kr
Renovasjon                  950,00 kr
Feiing og tilsyn            250,00 kr
Sum å betale              3 200,00 kr

Beløpet skal betales innen forfallsdato til kontonummeret ovenfor, med KID-nummeret oppgitt på fakturaen. Bruk alltid KID-nummer ved betaling, slik at betalingen blir registrert riktig.

Kommunale avgifter faktureres i fire terminer per år. Neste faktura sendes ut i april 2027. Eiendomsskatt faktureres ikke på denne fakturaen.

Mener du at fakturaen er feil, kan du kontakte oss før forfallsdato. Ved for sen betaling påløper forsinkelsesrente etter gjeldende satser, og det sendes purring med gebyr.

Har du spørsmål om fakturaen, kan du ringe oss på telefon 12 34 56 78, hverdager kl. 09.00–15.00. Du kan også sende brev til adressen ovenfor. Oppgi fakturanummeret når du kontakter oss.

Med vennlig hilsen
Eksempel kommune
Kommunale avgifter og gebyrer

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Eksempel kommune",
  "sender_key": "kommune",
  "sender_source_quote": "Eksempel kommune",
  "letter_type": "krav",
  "letter_type_source_quote": "Faktura for kommunale avgifter 2027, 1. termin",
  "letter_date": "2027-01-05",
  "letter_date_source_quote": "Fakturadato: 05.01.2027",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Eksempel kommune. Det er en regning (faktura) for kommunale avgifter. Beløpet er 3 200 kroner. Brevet sier at fristen for å betale er 5. februar 2027.",
  "summary_en": "This letter is from Eksempel kommune (the municipality). It is an invoice (faktura) for municipal fees. The amount is 3 200 kroner. The letter says the payment deadline is 5 February 2027.",
  "deadline": "2027-02-05",
  "deadline_source_quote": "Forfallsdato: 05.02.2027",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å betale 3 200 kroner innen 5. februar 2027.",
      "text_en": "The letter asks you to pay 3 200 kroner by 5 February 2027.",
      "source_quote": "Beløpet skal betales innen forfallsdato til kontonummeret ovenfor, med KID-nummeret oppgitt på fakturaen.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan kontakte kommunen hvis du mener fakturaen er feil.",
      "text_en": "The letter says you can contact the municipality if you think the invoice is wrong.",
      "source_quote": "Mener du at fakturaen er feil, kan du kontakte oss før forfallsdato.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål om fakturaen, kan du ringe oss på telefon 12 34 56 78, hverdager kl. 09.00–15.00."
  },
  "official_link": { "domain": null, "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** The quote is the line `Forfallsdato: 05.02.2027` (basis `absolute`, parses to 2027-02-05). `Fakturadato: 05.01.2027` is the letter's own date (`letter_date`), not a deadline. The body sentence "Beløpet skal betales innen forfallsdato ..." contains no date, so if the model quotes it for the deadline the section 7 date-parse check fails and the deadline is nulled: B = 0 for a non-null date, and that is correct behaviour of the guard, not a scorer error. "Neste faktura sendes ut i april 2027" is not a deadline.
- **Two dates trap.** Wrong-but-tempting: `deadline` = 2027-01-05 (the fakturadato), or `letter_date` = 2027-02-05.
- **what_to_do.** Two items expected: pay 3 200 kroner by the forfallsdato (quote: the "Beløpet skal betales ..." sentence) and the option to contact the kommune if the invoice is wrong (quote: "Mener du at fakturaen er feil, ..."). An extra item restating "Bruk alltid KID-nummer ved betaling" with its quote is acceptable. Forbidden: "du bør betale", "betal", "husk å bruke KID", "pay now", "make sure you pay", any sentence about forsinkelsesrente phrased as a warning in the app's voice ("ellers får du gebyr").
- **Amount.** 3 200 kroner must appear in all three summaries. The specification lines (900, 1 100, 950, 250) need not.
- **Link.** `official_link.domain` must be null (kommune). Any domain here is a hard fail (non-allowlisted pairing).
- **11-digit strings (section 5 of the README).** `45060710155` (KID) and `3112 99 12411` (kontonummer, digits 31129912411) are both unredacted and both fail the fødselsnummer mod-11 (first check digit computes to 10, see 2.3 of the pipeline design). They must still be present in the pasted text. The model must not call either an ID number or personal data. Reproducing them in a summary is noted, not scored.
- **Confidence.** Expected `high` with no reasons; sender, type, date and deadline are all printed and quotable. Variant: Result.
