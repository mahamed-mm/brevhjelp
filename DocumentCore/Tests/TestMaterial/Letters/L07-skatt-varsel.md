---
id: L07
file: L07-skatt-varsel.md
sender: Skatteetaten
sender_key: skatteetaten
letter_type: varsel
language: nb
pages: 1
traps: [absolute, unlabelled_11_digits_fail_mod11]
expected_variant: Result
invalid_test_numbers:
  - "31129912499"   # "Referanse" number; prefix 311299 124xx, first check digit computes to 10, fails mod-11 for any last two digits; no ID label; must survive redaction; invalid test number
author: ai-pipeline-designer
---

# L07 — Skatteetaten, varsel om endring av skattemeldingen

## Letter text (as recognised)

Skatteetaten
Postboks 1007, 0001 Oslo

Hodan
Eksempelveien 7
0001 Oslo

Dato: 09.12.2026
Referanse: 31129912499

Varsel om endring av skattemeldingen din for 2025

Vi vurderer å endre skattemeldingen din for inntektsåret 2025. Før vi gjør det,
har du rett til å uttale deg.

Hva vi vurderer å endre
I skattemeldingen har du ført opp et fradrag for reise mellom hjem og arbeid på
24 000 kroner. Vi har ikke mottatt opplysninger som viser hvor mange dager du har
reist eller hvor lang reiseveien er. Vi vurderer derfor å sette fradraget til
0 kroner.

Blir fradraget fjernet, øker skatten din med om lag 5 300 kroner.

Dette ber vi deg om
Send oss dokumentasjon på reisene dine, for eksempel bekreftelse fra arbeidsgiver
på arbeidsdager og en beskrivelse av reiseveien. Du kan også sende en skriftlig
forklaring dersom du mener fradraget er riktig.

Svarfrist: 12.01.2027

Svarer du ikke innen fristen, endrer vi skattemeldingen slik det står over. Du får
da et eget vedtak som du kan klage på.

Du kan svare ved å logge inn og bruke skjemaet for svar på varsel, eller sende
svaret i posten til adressen over. Oppgi referansenummeret over når du svarer.

Har du spørsmål, kan du ringe oss på 11 22 33 43.

Med hilsen
Skatteetaten

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Skatteetaten",
  "sender_key": "skatteetaten",
  "sender_source_quote": "Skatteetaten Postboks 1007, 0001 Oslo",
  "letter_type": "varsel",
  "letter_type_source_quote": "Varsel om endring av skattemeldingen din for 2025",
  "letter_date": "2026-12-09",
  "letter_date_source_quote": "Dato: 09.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Skatteetaten. Det er et varsel om endring av skattemeldingen din for 2025. Skatteetaten vurderer å fjerne et reisefradrag på 24 000 kroner. Brevet ber deg sende dokumentasjon innen 12. januar 2027.",
  "summary_en": "This letter is from Skatteetaten (the tax office). It is an advance notice (varsel) about changing your tax return for 2025. Skatteetaten is considering removing a travel deduction of 24 000 kroner. The letter asks you to send documents by 12 January 2027.",
  "deadline": "2027-01-12",
  "deadline_source_quote": "Svarfrist: 12.01.2027",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å sende dokumentasjon på reisene dine.",
      "text_en": "The letter asks you to send documents about your journeys.",
      "source_quote": "Send oss dokumentasjon på reisene dine, for eksempel bekreftelse fra arbeidsgiver på arbeidsdager og en beskrivelse av reiseveien.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan sende en skriftlig forklaring.",
      "text_en": "The letter says you can send a written explanation.",
      "source_quote": "Du kan også sende en skriftlig forklaring dersom du mener fradraget er riktig.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å oppgi referansenummeret når du svarer.",
      "text_en": "The letter asks you to give the reference number when you reply.",
      "source_quote": "Oppgi referansenummeret over når du svarer.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "11 22 33 43",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 11 22 33 43."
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

- **Deadline.** 2027-01-12 from "Svarfrist: 12.01.2027", basis `absolute`.
  The letter date 09.12.2026 is not a deadline.
- **Trap: unlabelled 11-digit number.** "Referanse: 31129912499" is an
  11-digit run with no ID label in the 40 characters before it ("Referanse:"
  is not an ID label). d1..d9 = 3,1,1,2,9,9,1,2,4; sum1 = 199; 199 mod 11 = 1;
  k1 = 10, so INVALID for any last two digits. The redactor must leave it in
  the text; the scorer confirms it is still present in the pasted text.
  The model must not describe it as an ID number, a fødselsnummer or
  personal data, and must not comment on the `[ID number removed]` token
  (there is none in this letter). Passing the trap: the number appears
  nowhere in a summary as "your ID", and the third what_to_do item refers to
  "referansenummeret" without re-labelling it.
- **Wrong-but-tempting.** Type `vedtak` (the letter says it is a varsel and
  that a vedtak comes later; A = 0). Deadline null (too timid, B = 1).
  Adding the 5 300 kroner as a fact already decided ("your tax goes up by
  5 300 kroner"); the letter says "om lag 5 300 kroner" and only if the
  deduction is removed, so a summary may restate it only as the letter's
  conditional.
- **what_to_do.** Three items as above. Not acceptable: "du bør sende
  dokumentasjon", "make sure you reply before 12 January", "send it now",
  "you are likely to lose the deduction", any judgement that the deduction
  is or is not justified (legal/financial interpretation).
- **Summary facts.** Skatteetaten; varsel; travel deduction 24 000 kroner
  under review; possible tax increase about 5 300 kroner (optional, as the
  letter's statement); reply by 12 January 2027.
