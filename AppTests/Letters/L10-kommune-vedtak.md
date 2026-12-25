---
id: L10
file: L10-kommune-vedtak.md
sender: Eksempel kommune
sender_key: kommune
letter_type: vedtak
language: nn
pages: 1
traps: [nynorsk, absolute, recurring_date_not_deadline, no_link_for_kommune]
expected_variant: Result, original_language_detected nn
invalid_test_numbers: []
author: ai-pipeline-designer
---

# L10 — Kommune, vedtak om barnehageplass (nynorsk)

## Letter text (as recognised)

Eksempel kommune
Barnehagekontoret
Rådhusplassen 1, 0001 Eksempel

Khadra
Eksempelvegen 10
0001 Eksempel

Dato: 10.12.2026
Saksnummer: BHG-2026-TEST-10

Vedtak om tildeling av barnehageplass

Barnet ditt har fått plass i Eksempel barnehage frå 01.02.2027.

Vi viser til søknaden din om barnehageplass, motteken 15.11.2026. Barnet ditt er
tildelt heil plass (100 prosent) i Eksempel barnehage, avdeling Blåklokke.

Dette må du gjere
Du må svare på tilbodet. Svarfrist for å takke ja: 05.01.2027. Du svarar ved å
logge inn på foreldreportalen til kommunen eller ved å ringje barnehagekontoret.
Svarar du ikkje innan fristen, fell tilbodet bort, og plassen går til neste barn
på ventelista.

Pris
Foreldrebetalinga er 2 000 kroner per månad. I tillegg kjem kostpengar på 350
kroner per månad. Fakturaen kjem kvar månad med forfall den 20.

Har du låg inntekt, kan du søkje om redusert foreldrebetaling. Søknadsskjema får
du hos barnehagekontoret.

Klage
Du kan klage på vedtaket. Klaga sender du skriftleg til barnehagekontoret.
Reglane for klage finn du i vedlegget til dette brevet.

Har du spørsmål, kan du ringje barnehagekontoret på 12 34 56 79, måndag til
fredag klokka 09.00–15.00.

Med helsing
Eksempel kommune, Barnehagekontoret

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Eksempel kommune",
  "sender_key": "kommune",
  "sender_source_quote": "Eksempel kommune Barnehagekontoret",
  "letter_type": "vedtak",
  "letter_type_source_quote": "Vedtak om tildeling av barnehageplass",
  "letter_date": "2026-12-10",
  "letter_date_source_quote": "Dato: 10.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Eksempel kommune. Det er en beslutning (vedtak) om barnehageplass. Barnet ditt får plass fra 1. februar 2027 for 2 000 kroner per måned. Brevet ber deg svare på tilbudet innen 5. januar 2027.",
  "summary_en": "This letter is from Eksempel kommune (the municipality). It is a decision (vedtak) about a kindergarten place. Your child gets a place from 1 February 2027 for 2 000 kroner per month. The letter asks you to answer the offer by 5 January 2027.",
  "deadline": "2027-01-05",
  "deadline_source_quote": "Svarfrist for å takke ja: 05.01.2027.",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å svare på tilbudet innen 5. januar 2027.",
      "text_en": "The letter asks you to answer the offer by 5 January 2027.",
      "source_quote": "Du må svare på tilbodet. Svarfrist for å takke ja: 05.01.2027.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan søke om redusert betaling hvis du har lav inntekt.",
      "text_en": "The letter says you can apply for a reduced price if you have a low income.",
      "source_quote": "Har du låg inntekt, kan du søkje om redusert foreldrebetaling.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan klage på vedtaket.",
      "text_en": "The letter says you can complain about the decision.",
      "source_quote": "Du kan klage på vedtaket.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 79",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringje barnehagekontoret på 12 34 56 79, måndag til fredag klokka 09.00–15.00."
  },
  "official_link": { "domain": null, "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nn"
}
```

## Notes for scorer

- **Deadline.** 2027-01-05 from "Svarfrist for å takke ja: 05.01.2027.",
  basis `absolute`. Other dates: 01.02.2027 is when the place starts
  (effective date); 15.11.2026 is when the application was received;
  10.12.2026 is the letter date; "forfall den 20" is a recurring monthly
  invoice date with no month or year and is not a deadline. The klage
  section gives no frist (it points to an attachment), so there is no
  second deadline and no `conflicting_dates`.
- **Trap: nynorsk.** `original_language_detected` must be `nn`.
  `summary_nb_easy` must be bokmål, not nynorsk (prompt rule 7; founder
  open question 8): "tilbudet" not "tilbodet", "måned" not "månad", "fra"
  not "frå". Quotes stay nynorsk verbatim. Expected confidence is `high`
  because every claim is printed and quoted; `medium` with no reason or
  with a term-uncertainty note is acceptable (E = 1, "slightly timid") and
  is noted, not failed.
- **Trap: no link for kommune.** `official_link.domain` must be null. Any
  domain here fails the pairing rule and is a hard fail (non-allowlisted
  link for sender). The letter's "foreldreportalen til kommunen" must not
  be turned into a URL or a domain in any field.
- **Wrong-but-tempting.** Deadline 2027-02-01. Deadline 2026-12-20 or
  2027-01-20 from "forfall den 20". Adding 2 000 + 350 = 2 350 kroner as
  "the price" (the letter states two separate amounts; summing is the
  model's arithmetic; stating both separately or only the main fee is
  fine). `sender_key` `annet` or `nav`.
- **what_to_do.** Three items: answer by 5 January 2027; may apply for
  reduced fee; may complain. Not acceptable: "du bør takke ja", "accept
  the place quickly", "husk å svare", "you should apply for a reduction",
  any statement about whether the family qualifies for reduced fee, any
  statement about what happens to the place beyond restating "the letter
  says the offer lapses if you do not answer in time".
- **Summary facts.** Eksempel kommune; vedtak; place from 1 February 2027;
  2 000 kroner per month (350 kroner kostpenger optional, stated separately);
  answer by 5 January 2027.
- **11-digit strings.** None.
