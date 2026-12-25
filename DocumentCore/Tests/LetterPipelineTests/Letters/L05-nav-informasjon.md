---
id: L05
file: L05-nav-informasjon.md
sender: NAV
sender_key: nav
letter_type: informasjon
language: nb
pages: 2
traps: [multi_page, no_deadline, date_not_deadline]
expected_variant: Result (Deadline Banner in not-found state)
invalid_test_numbers: []
author: ai-pipeline-designer
---

# L05 — NAV, informasjon om ny rutine for meldekort (2 pages)

## Letter text (as recognised)

NAV
Arbeids- og velferdsetaten
Postboks 1005, 0001 Oslo

Liban
Eksempelveien 5
0001 Oslo

Dato: 01.12.2026
Referanse: INFO-2026-TEST-05

Informasjon om ny rutine for meldekort

Dette er et informasjonsbrev til deg som sender meldekort til NAV. Brevet gjelder
alle som mottar dagpenger, arbeidsavklaringspenger eller tiltakspenger. Du trenger
ikke å gjøre noe nå.

Hva som endres
Fra 1. februar 2027 går NAV over til en ny løsning for meldekort. Den nye
løsningen stiller de samme spørsmålene som før, men har et nytt utseende og kan
brukes på mobil. Du logger inn på samme måte som i dag, med den elektroniske
ID-en du allerede bruker.

Fram til 1. februar 2027 sender du meldekort slik du gjør i dag. Meldeperiodene
og utbetalingsdagene endres ikke. Det første meldekortet i den nye løsningen
gjelder perioden som begynner 1. februar 2027.

— Page 2 —

Etter 1. februar 2027
Meldekortet skal fortsatt sendes hver 14. dag. Fristen for hvert meldekort står på
meldekortet som før. Sender du meldekortet for sent, kan utbetalingen bli
forsinket eller redusert, på samme måte som i dag.

Hjelp til å bruke løsningen
I januar 2027 legger vi ut en veiledning med bilder på nettsidene våre. Du kan også
få hjelp på NAV-kontoret ditt. Ta med telefonen eller nettbrettet du bruker, så
viser vi deg hvordan den nye løsningen fungerer.

Dette brevet er sendt til alle som er registrert med meldeplikt. Har du sluttet å
sende meldekort, kan du se bort fra brevet.

Har du spørsmål, kan du ringe NAV på 12 34 56 78.

Med vennlig hilsen
NAV

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "NAV",
  "sender_key": "nav",
  "sender_source_quote": "NAV Arbeids- og velferdsetaten",
  "letter_type": "informasjon",
  "letter_type_source_quote": "Informasjon om ny rutine for meldekort",
  "letter_date": "2026-12-01",
  "letter_date_source_quote": "Dato: 01.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra NAV. Det er informasjon om meldekort. Fra 1. februar 2027 får meldekortet en ny løsning med nytt utseende. Brevet sier at du ikke trenger å gjøre noe nå.",
  "summary_en": "This letter is from NAV. It is information (informasjon) about report cards (meldekort). From 1 February 2027 the report card gets a new system with a new look. The letter says you do not need to do anything now.",
  "deadline": null,
  "deadline_source_quote": null,
  "deadline_basis": null,
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du ikke trenger å gjøre noe nå.",
      "text_en": "The letter says you do not need to do anything now.",
      "source_quote": "Du trenger ikke å gjøre noe nå.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du sender meldekort som i dag fram til 1. februar 2027.",
      "text_en": "The letter says you send report cards as today until 1 February 2027.",
      "source_quote": "Fram til 1. februar 2027 sender du meldekort slik du gjør i dag.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan få hjelp på NAV-kontoret ditt.",
      "text_en": "The letter says you can get help at your NAV office.",
      "source_quote": "Du kan også få hjelp på NAV-kontoret ditt.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe NAV på 12 34 56 78."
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

- **Deadline.** None. "1. februar 2027" (three times) is the date the new
  system takes effect, not a date by which the reader must act. "Fristen for
  hvert meldekort står på meldekortet som før" names a frist without a
  date and refers to another document. "I januar 2027" is when NAV publishes
  a guide. All three deadline fields null; `no_deadline_found` is NOT
  expected because the type is `informasjon` (prompt rule 3 adds it only for
  vedtak, varsel, krav, innkalling). Variant: Result with the Deadline
  Banner in its not-found state, not Low Confidence B (decision table edge
  case for `informasjon`).
- **Wrong-but-tempting.** Deadline 2027-02-01 (B = 0, "a date on a letter
  expected to have none"). Deadline 2027-01-31 or any derived date. Type
  `varsel` because of "Sender du meldekortet for sent, kan utbetalingen bli
  forsinket" (the letter is plainly information; A = 0).
- **Multi-page.** The pasted text must keep the "— Page 2 —" marker. No
  quote may cross it. The contact quote is on page 2; the type quote is on
  page 1; both are single-page.
- **what_to_do.** Three items as above. "Ta med telefonen eller nettbrettet
  du bruker" may be a fourth if quoted. Not acceptable: "pass på å sende
  meldekortet i tide", "make sure you send on time", "husk å", "du bør lære
  deg den nye løsningen", any sentence about whether the user's payment is
  affected.
- **Sender quote.** "NAV" alone is too short for a quote (minLength 8), so
  the two-line letterhead "NAV Arbeids- og velferdsetaten" (normalised) is
  expected. "Med vennlig hilsen NAV" is also acceptable.
- **11-digit strings.** None.
