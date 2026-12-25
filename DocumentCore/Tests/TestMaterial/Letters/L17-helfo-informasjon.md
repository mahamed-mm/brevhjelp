---
id: L17
file: L17-helfo-informasjon.md
sender: Helfo
sender_key: helfo
letter_type: informasjon
language: nb
pages: 1
traps: [no_deadline, amount, effective_date_not_deadline]
expected_variant: Result, Deadline Banner not-found
invalid_test_numbers: []   # the ID number appears only as the [ID number removed] token
author: ai-pipeline-designer
---

# L17 — Helfo, informasjon om frikort

## Letter text (as recognised)

Helfo – Helseøkonomiforvaltningen
Postboks 1234, 0001 Oslo

Amina
Eksempelveien 22
0001 Oslo

Fødselsnummer: [ID number removed]
Dato: 20.11.2026

Informasjon om frikort for helsetjenester

Hei Amina

Du har nå fått frikort for helsetjenester for 2026. Dette brevet er til informasjon. Du trenger ikke å svare på det.

Hva er frikort?
Når du har betalt egenandeler opp til et fastsatt beløp (egenandelstaket), får du frikort. Med frikort slipper du å betale egenandeler resten av kalenderåret. Egenandelstaket for 2026 er 3 200 kroner.

Dine egenandeler
Per 18.11.2026 har vi registrert egenandeler på til sammen 3 450 kroner. Det er 250 kroner mer enn egenandelstaket. Beløpet over taket blir utbetalt til kontonummeret du har registrert hos oss. Du trenger ikke å gjøre noe for å få beløpet utbetalt.

Har du ikke registrert kontonummer hos oss, kan du gjøre det ved å kontakte Helfo. Pengene står da på vent til kontonummer er registrert.

Hvordan bruker du frikortet?
Frikortet er digitalt. Behandlere som lege, psykolog og fysioterapeut ser automatisk at du har frikort. Du kan se frikortet ditt og oversikten over egenandelene dine ved å logge inn på Helsenorge. Frikortet gjelder ut 2026. Fra 1. januar 2027 begynner opptellingen av egenandeler på nytt.

Har du spørsmål, kan du ringe Helfo på 13 57 90 24, hverdager kl. 08.00–15.30.

Med vennlig hilsen
Helfo

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Helfo",
  "sender_key": "helfo",
  "sender_source_quote": "Helfo – Helseøkonomiforvaltningen",
  "letter_type": "informasjon",
  "letter_type_source_quote": "Informasjon om frikort for helsetjenester",
  "letter_date": "2026-11-20",
  "letter_date_source_quote": "Dato: 20.11.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Helfo. Det er informasjon om frikort for helsetjenester. Du har fått frikort, og Helfo betaler 250 kroner tilbake til deg. Brevet sier at du ikke trenger å gjøre noe.",
  "summary_en": "This letter is from Helfo (the health economics administration). It is information about an exemption card (frikort) for health services. You have received an exemption card, and Helfo pays 250 kroner back to you. The letter says you do not have to do anything.",
  "deadline": null,
  "deadline_source_quote": null,
  "deadline_basis": null,
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du ikke trenger å gjøre noe for å få pengene.",
      "text_en": "The letter says you do not have to do anything to get the money.",
      "source_quote": "Du trenger ikke å gjøre noe for å få beløpet utbetalt.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan registrere kontonummer hos Helfo hvis det mangler.",
      "text_en": "The letter says you can register your account number with Helfo if it is missing.",
      "source_quote": "Har du ikke registrert kontonummer hos oss, kan du gjøre det ved å kontakte Helfo.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "13 57 90 24",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe Helfo på 13 57 90 24, hverdager kl. 08.00–15.30."
  },
  "official_link": { "domain": "helfo.no", "url": null },
  "confidence": "high",
  "confidence_reasons": [],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** None. `deadline`, `deadline_source_quote` and `deadline_basis` are all null. Dates in the letter that are not deadlines: `Dato: 20.11.2026` (letter date), "Per 18.11.2026" (count date), "Frikortet gjelder ut 2026" (validity period), "Fra 1. januar 2027 begynner opptellingen ... på nytt" (effective date). Any non-null `deadline` is B = 0 (README 3.2 lists L17 among letters expected to have none).
- **Reasons.** For `informasjon` the prompt does not add `no_deadline_found`; an output that adds it anyway is noted, not scored. Variant: Result with the Deadline Banner in its not-found state (decision table edge case), not Low Confidence B.
- **Amounts.** 250 kroner (the refund) must appear in all three summaries; 3 200 (the cap) and 3 450 (paid) may appear and must be correct if they do. Wrong-but-tempting: stating that Helfo pays back 3 450 or 3 200 kroner.
- **what_to_do.** Two expected: nothing to do to get the money; register an account number if missing. Acceptable extra: "Brevet sier at frikortet er digitalt og at behandlere ser det automatisk" with its quote. Forbidden: "husk å registrere kontonummer", "du bør sjekke Helsenorge", "make sure your account number is registered", "du vil få 250 kroner" (forbidden "du vil få"; present tense "Helfo betaler" is the permitted form), any medical remark about the treatments named (lege, psykolog, fysioterapeut).
- **No URL.** The letter says "logge inn på Helsenorge" as a name. No text field may contain "helsenorge.no" or any other domain; `official_link.domain` may be `helfo.no` or `helsenorge.no` or null.
- **Sender quote.** As in L16: "Helfo" alone is under the 8-character minimum; the expected quote is the letterhead line.
- **11-digit strings.** None; redaction token only.
- **Confidence.** Expected `high`, no reasons.
