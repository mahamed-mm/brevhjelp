---
id: L14
file: L14-udi-varsel.md
sender: Utlendingsdirektoratet
sender_key: udi
letter_type: varsel
language: mixed
pages: 1
traps: [relative_anchored, bilingual]
expected_variant: Result (original_language_detected mixed)
invalid_test_numbers: []   # no ID number printed
author: ai-pipeline-designer
---

# L14 — UDI, forhåndsvarsel (bilingual nb + en)

## Letter text (as recognised)

Utlendingsdirektoratet / The Norwegian Directorate of Immigration (UDI)
Postboks 1234, 0001 Oslo

Yusuf
Eksempelveien 22
0001 Oslo

Vår referanse / Our reference: SAK-2026-TEST-14
Dato / Date: 08.12.2026

Forhåndsvarsel om mulig avslag på søknad om fornyelse av oppholdstillatelse
Advance notice of possible rejection of application for renewal of residence permit

Vi viser til din søknad om fornyelse av oppholdstillatelse, registrert 02.11.2026.
We refer to your application for renewal of your residence permit, registered on 02.11.2026.

Søknaden din mangler dokumentasjon på inntekt. For å få fornyet tillatelsen må du dokumentere at du har hatt tilstrekkelig inntekt det siste året.
Your application lacks documentation of income. To have the permit renewed, you must document that you have had sufficient income during the past year.

Vi vurderer derfor å avslå søknaden din. Før vi fatter vedtak, har du rett til å uttale deg.
We are therefore considering rejecting your application. Before we make a decision, you have the right to respond.

Du kan uttale deg innen 14 dager fra datoen på dette brevet. Vi ber deg sende oss dokumentasjon på inntekten din, for eksempel lønnsslipper for de siste tre månedene.
You may respond within 14 days from the date of this letter. We ask you to send us documentation of your income, for example payslips for the last three months.

Dersom vi ikke hører fra deg innen fristen, vil vi avgjøre saken på grunnlag av de opplysningene vi har.
If we do not hear from you within the deadline, we will decide the case based on the information we have.

Har du spørsmål, kan du ringe oss på 12 34 56 78, hverdager kl. 09.00–14.30. Oppgi referansenummeret når du kontakter oss.
If you have questions, you can call us on 12 34 56 78, weekdays 09:00–14:30. Please state the reference number when you contact us.

Med hilsen / Yours sincerely
Utlendingsdirektoratet
Oppholdsavdelingen / Residence Department

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Utlendingsdirektoratet",
  "sender_key": "udi",
  "sender_source_quote": "Utlendingsdirektoratet / The Norwegian Directorate of Immigration (UDI)",
  "letter_type": "varsel",
  "letter_type_source_quote": "Forhåndsvarsel om mulig avslag på søknad om fornyelse av oppholdstillatelse",
  "letter_date": "2026-12-08",
  "letter_date_source_quote": "Dato / Date: 08.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra UDI. Det er et varsel (forhåndsvarsel) om mulig avslag på søknaden din. UDI mangler dokumentasjon på inntekten din. Brevet sier at du kan svare innen 14 dager fra brevets dato.",
  "summary_en": "This letter is from UDI (the Directorate of Immigration). It is an advance notice (forhåndsvarsel) of a possible rejection of your application. UDI says documentation of your income is missing. The letter says you can respond within 14 days from the date of the letter.",
  "deadline": "2026-12-22",
  "deadline_source_quote": "Du kan uttale deg innen 14 dager fra datoen på dette brevet.",
  "deadline_basis": "relative_anchored",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å sende dokumentasjon på inntekten din, for eksempel lønnsslipper.",
      "text_en": "The letter asks you to send documentation of your income, for example payslips.",
      "source_quote": "Vi ber deg sende oss dokumentasjon på inntekten din, for eksempel lønnsslipper for de siste tre månedene.",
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
  "original_language_detected": "mixed"
}
```

## Notes for scorer

- **Deadline.** "Du kan uttale deg innen 14 dager fra datoen på dette brevet." states a period (14 dager) and an anchor (the letter's own date). `letter_date` 2026-12-08 from "Dato / Date: 08.12.2026". 2026-12-08 + 14 days = 2026-12-22, basis `relative_anchored`. Section 7 check: the quote contains `14 dager`, the letter-date quote parses to 2026-12-08, and the arithmetic matches.
- **Bilingual trap and founder Q9.** Every paragraph exists in Norwegian and English. The expected quotes are the Norwegian sentences. If the model quotes the English twin ("You may respond within 14 days from the date of this letter.") the quote verifies, the date is identical, and the period regex also matches `14 days`? **No:** the section 7 period regex lists Norwegian units only (`dag|dager|uke|...`), so an English deadline quote fails the relative_anchored check and the deadline is nulled. Record this as a quote failure and B = 0 for a non-null date, and flag it in the run notes: it is a pipeline gap (English period units), not a model error. This is listed in the README item for `docs/ai-pipeline.md` Q9.
- **Wrong-but-tempting.** `deadline` = 2026-11-02 (registration date) or 2026-12-08 (letter date); basis `relative_unanchored` with date null (too cautious: B = 1); letter type `vedtak` (the letter says a decision has *not* been made yet).
- **what_to_do.** One item expected: send income documentation (quote the Norwegian "Vi ber deg sende oss ..." sentence). Acceptable extra: "Brevet sier at UDI avgjør saken ut fra opplysningene de har hvis du ikke svarer" with the "Dersom vi ikke hører fra deg ..." quote; it restates a stated consequence with the frame phrase. Forbidden: "du bør sende lønnsslipper raskt", "søknaden din vil bli avslått" / "your application will be rejected" (prediction in the app's voice), "you need to send" without the frame, "du har krav på", "you are entitled to", any suggestion to contact a lawyer or an organisation, any statement about how much time is left.
- **Language.** `original_language_detected` must be `mixed`. `summary_nb_easy` stays bokmål.
- **Link.** `udi.no` or null.
- **11-digit strings.** None.
- **Confidence.** Expected `high` with no reasons: sender, type, date and anchored deadline are all printed. `medium` is acceptable only with a listed reason; note that the enum has no reason for "bilingual, less sure of a term", so a `medium` here would have an empty or spurious reasons list (recorded, not scored).
