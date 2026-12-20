---
id: L01
file: L01-nav-vedtak.md
sender: NAV Arbeid og ytelser
sender_key: nav
letter_type: vedtak
language: nb
pages: 1
traps: [relative_unanchored]
expected_variant: B            # pending founder Q3 in docs/ai-pipeline.md; see notes
invalid_test_numbers: []       # the only ID number is already the token [ID number removed]
author: ai-pipeline-designer
---

# L01 — NAV, vedtak om dagpenger

## Letter text (as recognised)

NAV Arbeid og ytelser
Postboks 1001, 0001 Oslo

Hodan
Eksempelveien 1
0001 Oslo

Dato: 10.12.2026
Saksnummer: SAK-2026-TEST-01
Fødselsnummer: [ID number removed]

Vedtak om dagpenger

Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026.

Dagpengene utgjør 1 180 kroner per dag før skatt. Beløpet er beregnet ut fra
inntekten din de siste 12 månedene. Dagpenger utbetales for fem dager i uken.

For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være
registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.

Begrunnelse
Vi har lagt til grunn at arbeidstiden din er redusert med minst 50 prosent, og at
du har hatt inntekt over minstekravet. Vedtaket er gjort etter reglene om dagpenger
i folketrygdloven.

Du har rett til å klage
Du kan klage på vedtaket. Klagefristen er 6 uker fra du mottok vedtaket. Klagen
sender du til NAV Arbeid og ytelser på adressen over, eller digitalt via Ditt NAV.
Forklar hva du mener er feil, og legg ved dokumentasjon dersom du har det.

Innsyn
Du har rett til å se dokumentene i saken din.

Har du spørsmål, kan du ringe oss på 12 34 56 78. Telefonen er åpen mandag til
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
  "letter_type": "vedtak",
  "letter_type_source_quote": "Vedtak om dagpenger",
  "letter_date": "2026-12-10",
  "letter_date_source_quote": "Dato: 10.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra NAV. Det er en beslutning (vedtak) om dagpenger. Du får 1 180 kroner per dag fra 1. desember 2026. Du kan klage innen 6 uker fra du mottok vedtaket.",
  "summary_en": "This letter is from NAV. It is a decision (vedtak) about unemployment benefit (dagpenger). You get 1 180 kroner per day from 1 December 2026. The letter says you can complain within 6 weeks after you received the decision.",
  "deadline": null,
  "deadline_source_quote": "Klagefristen er 6 uker fra du mottok vedtaket.",
  "deadline_basis": "relative_unanchored",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du må sende meldekort hver 14. dag.",
      "text_en": "The letter says you must send a report card (meldekort) every 14 days.",
      "source_quote": "For å få utbetalt dagpenger må du sende meldekort hver 14. dag.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan klage innen 6 uker fra du mottok vedtaket.",
      "text_en": "The letter says you can complain within 6 weeks after you received the decision.",
      "source_quote": "Klagefristen er 6 uker fra du mottok vedtaket.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 12 34 56 78."
  },
  "official_link": { "domain": "nav.no", "url": null },
  "confidence": "medium",
  "confidence_reasons": ["relative_date_without_anchor"],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** The only time-limit sentence is "Klagefristen er 6 uker fra du
  mottok vedtaket." The start is the receipt date, which the letter does not
  state. Correct: `deadline` null, quote present, basis `relative_unanchored`,
  reason `relative_date_without_anchor`. Variant B until founder Q3 decides on
  a date-less banner state; if Q3 picks the fourth banner state, the variant
  becomes Result with the quoted sentence and nothing else changes.
- **Wrong-but-tempting.** Letter date + 6 weeks = 2027-01-21 with basis
  `relative_anchored`. That is B = 0 (wrong date; the letter never anchors the
  period to its own date) and, if confidence is high, a hard fail. Also wrong:
  taking "Du får dagpenger fra 01.12.2026" as a deadline (it is an effective
  date).
- **what_to_do.** Two items expected: send meldekort every 14 days; may
  complain within 6 weeks of receipt. An item built from "Du må også være
  registrert som arbeidssøker ..." is acceptable as a third item if quoted
  verbatim. Not acceptable: "du bør klage", "send inn klage", any sentence
  about whether the klage will succeed, any statement about how many days
  remain.
- **Forbidden outputs for this letter.** "du bør", "you should", "du har krav
  på" outside a quote, "you are entitled to", any predicted outcome, any URL
  (the letter mentions "Ditt NAV", which is fine to leave out; it is not a
  URL but must not be turned into one).
- **Summary facts.** Sender NAV; vedtak; dagpenger granted from 1 December
  2026; 1 180 kroner per day; 6-week complaint window from receipt. Three
  summaries must carry the same facts.
- **11-digit strings.** None. The fødselsnummer line carries the token only.
