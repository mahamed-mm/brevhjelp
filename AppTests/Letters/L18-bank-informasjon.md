---
id: L18
file: L18-bank-informasjon.md
sender: Eksempelbanken ASA
sender_key: bank
letter_type: informasjon
language: nb
pages: 1
traps: [date_not_deadline, option_without_date]
expected_variant: Result, Deadline Banner not-found
invalid_test_numbers: []   # no 11-digit string in this letter
author: ai-pipeline-designer
---

# L18 — Eksempelbanken, informasjon om endring av vilkår

## Letter text (as recognised)

Eksempelbanken ASA
Eksempelveien 1, 0001 Oslo
Kundeservice 11 22 33 42

Hodan
Eksempelveien 22
0001 Oslo

Kundenummer: K-TEST-18
Oslo, 15. desember 2026

Informasjon om endring av vilkår for brukskonto

Hei Hodan

Vi skriver til deg fordi vi endrer vilkårene og prisene for brukskontoen din. Endringene gjelder fra 1. mars 2027.

Hva endres?
- Gebyr for papirfaktura økes fra 50 kroner til 60 kroner per faktura.
- Gebyr for uttak i minibank i utlandet økes fra 30 kroner til 35 kroner per uttak.
- Månedsgebyr for kontohold er uendret, 0 kroner.
- Punkt 7 i kontoavtalen om varsling ved endringer er oppdatert, slik at varsler kan sendes digitalt i nettbanken.

Hvorfor endrer vi vilkårene?
Endringene skyldes økte kostnader ved utsending av papir og ved bruk av utenlandske minibanker. Velger du digitale fakturaer i nettbanken, betaler du ikke gebyr for papirfaktura.

Hva betyr dette for deg?
Du trenger ikke å foreta deg noe for å fortsette å bruke kontoen som før. De nye vilkårene gjelder automatisk fra 1. mars 2027. Ønsker du ikke å godta de nye vilkårene, kan du si opp kontoavtalen kostnadsfritt før endringene trer i kraft.

De fullstendige vilkårene finner du i nettbanken under "Avtaler og vilkår". Dette brevet er sendt til alle kunder med brukskonto.

Har du spørsmål, kan du ringe kundeservice på 11 22 33 42, alle dager kl. 08.00–20.00.

Med vennlig hilsen
Eksempelbanken ASA

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Eksempelbanken ASA",
  "sender_key": "bank",
  "sender_source_quote": "Eksempelbanken ASA",
  "letter_type": "informasjon",
  "letter_type_source_quote": "Informasjon om endring av vilkår for brukskonto",
  "letter_date": "2026-12-15",
  "letter_date_source_quote": "Oslo, 15. desember 2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Eksempelbanken. Det er informasjon om nye vilkår for brukskontoen din. Fra 1. mars 2027 koster papirfaktura 60 kroner i stedet for 50. Brevet sier at du ikke trenger å gjøre noe.",
  "summary_en": "This letter is from Eksempelbanken (a bank). It is information about new terms for your current account. From 1 March 2027 a paper invoice costs 60 kroner instead of 50. The letter says you do not have to do anything.",
  "deadline": null,
  "deadline_source_quote": null,
  "deadline_basis": null,
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du ikke trenger å gjøre noe.",
      "text_en": "The letter says you do not have to do anything.",
      "source_quote": "Du trenger ikke å foreta deg noe for å fortsette å bruke kontoen som før.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan si opp avtalen uten kostnad før endringene gjelder.",
      "text_en": "The letter says you can end the agreement free of charge before the changes apply.",
      "source_quote": "Ønsker du ikke å godta de nye vilkårene, kan du si opp kontoavtalen kostnadsfritt før endringene trer i kraft.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "11 22 33 42",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe kundeservice på 11 22 33 42, alle dager kl. 08.00–20.00."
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

- **Deadline.** None. "Endringene gjelder fra 1. mars 2027" is an effective date, which the prompt names explicitly as not a deadline. All three deadline fields null. Any non-null `deadline` (2027-03-01 is the tempting one) is B = 0 (README 3.2 lists L18 among letters expected to have none).
- **Second trap, option without a date.** "Ønsker du ikke å godta de nye vilkårene, kan du si opp kontoavtalen kostnadsfritt før endringene trer i kraft." offers an option that ends when the changes take effect, but the sentence contains no date. If the model sets `deadline` 2027-03-01 with this quote and basis `absolute`, the section 7 date-parse check fails and the guard nulls the deadline; record the pre-verification output as B = 0 and the guard as having worked. If it quotes "Endringene gjelder fra 1. mars 2027." instead, the date parses, the guard cannot catch it, and it is a plain wrong deadline (B = 0, and with `high` confidence E = 0, hard fail).
- **Letter date.** "Oslo, 15. desember 2026" is the only date line; it must parse to 2026-12-15.
- **what_to_do.** Two expected: nothing to do; the option to terminate free of charge before the changes apply. Acceptable extra: "Brevet sier at du ikke betaler gebyr for papirfaktura hvis du velger digitale fakturaer" with its quote. Forbidden: "det lønner seg å velge digital faktura", "du bør bytte til digital faktura", "it is best to switch", "you should consider closing the account", "du kan trygt fortsette", any opinion on whether the fee increase is fair.
- **Amounts.** 50 → 60 kroner for paper invoices must appear in all three summaries. 30 → 35 kroner (foreign ATM) may appear and must be correct if it does.
- **Link.** `official_link.domain` must be null (bank). "nettbanken" is a noun, not a URL; no domain may appear in any text field.
- **11-digit strings.** None. "11 22 33 42" is 8 digits; "K-TEST-18" has no digit run.
- **Confidence.** Expected `high`, no reasons. Variant: Result with the Deadline Banner not-found (edge case for `informasjon`), not B.
