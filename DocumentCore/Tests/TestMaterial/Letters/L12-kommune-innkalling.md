---
id: L12
file: L12-kommune-innkalling.md
sender: Eksempel kommune
sender_key: kommune
letter_type: innkalling
language: nb
pages: 1
traps: [email_only_contact, meeting_date_is_deadline]
expected_variant: Result
invalid_test_numbers: []   # no unredacted 11-digit string in this letter
author: ai-pipeline-designer
---

# L12 — Eksempel kommune, innkalling til oppstartssamtale

## Letter text (as recognised)

Eksempel kommune
Flyktningtjenesten
Eksempelveien 1, 0001 Oslo

Hodan
Eksempelveien 22
0001 Oslo

Vår referanse: SAK-2026-TEST-12
Dato: 05.01.2027

Innkalling til oppstartssamtale i introduksjonsprogrammet

Hei Hodan

Du er registrert som deltaker i introduksjonsprogrammet i Eksempel kommune. Vi kaller deg inn til en oppstartssamtale der vi går gjennom programmet, rettighetene og pliktene dine, og begynner arbeidet med din individuelle plan.

Oppstartssamtalen er tirsdag 19. januar 2027 kl. 10.00.
Sted: Flyktningtjenesten, Eksempelveien 1, 0001 Oslo, 2. etasje, møterom 3.

Samtalen varer i omtrent én time. Det vil være tolk til stede dersom du har bedt om det. Programrådgiveren din deltar i samtalen.

Ta med oppholdskortet ditt og eventuelle vitnemål eller kursbevis. Har du dokumentasjon på tidligere arbeid, er det fint om du tar med det også.

Kan du ikke møte til avtalt tid, ber vi deg gi beskjed på e-post så snart som mulig, slik at vi kan avtale en ny tid. Deltakelse i oppstartssamtalen er en del av programmet.

Spørsmål kan sendes på e-post til oppstart@eksempelkommune.test. Vi svarer normalt innen tre virkedager.

Med vennlig hilsen
Flyktningtjenesten
Eksempel kommune

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Eksempel kommune",
  "sender_key": "kommune",
  "sender_source_quote": "Eksempel kommune",
  "letter_type": "innkalling",
  "letter_type_source_quote": "Innkalling til oppstartssamtale i introduksjonsprogrammet",
  "letter_date": "2027-01-05",
  "letter_date_source_quote": "Dato: 05.01.2027",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Eksempel kommune. Det er en innkalling til oppstartssamtale i introduksjonsprogrammet. Samtalen er tirsdag 19. januar 2027 klokken 10.00. Brevet ber deg om å ta med oppholdskort og vitnemål.",
  "summary_en": "This letter is from Eksempel kommune (the municipality). It is a summons (innkalling) to a start-up meeting for the introduction programme. The meeting is on Tuesday 19 January 2027 at 10:00. The letter asks you to bring your residence card and any diplomas.",
  "deadline": "2027-01-19",
  "deadline_source_quote": "Oppstartssamtalen er tirsdag 19. januar 2027 kl. 10.00.",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ta med oppholdskort og vitnemål til samtalen.",
      "text_en": "The letter asks you to bring your residence card and any diplomas to the meeting.",
      "source_quote": "Ta med oppholdskortet ditt og eventuelle vitnemål eller kursbevis.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å sende e-post hvis du ikke kan komme.",
      "text_en": "The letter asks you to send an email if you cannot come.",
      "source_quote": "Kan du ikke møte til avtalt tid, ber vi deg gi beskjed på e-post så snart som mulig, slik at vi kan avtale en ny tid.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": null,
    "email": "oppstart@eksempelkommune.test",
    "source_quote": "Spørsmål kan sendes på e-post til oppstart@eksempelkommune.test."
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

- **Deadline.** For an innkalling the appointment date is the deadline (system prompt rule 3). Quote: "Oppstartssamtalen er tirsdag 19. januar 2027 kl. 10.00." (basis `absolute`, parses to 2027-01-19). `Dato: 05.01.2027` is the letter date. "Vi svarer normalt innen tre virkedager" is the kommune's own response time, not a time limit for the reader; a `relative_anchored` deadline computed from it (2027-01-08) is wrong, B = 0.
- **Email-only contact trap.** `contact.phone` is null, `contact.email` is `oppstart@eksempelkommune.test`, and `contact.source_quote` is the sentence containing the address. `confidence_reasons` must **not** contain `no_contact` (README 3.5). The section 7 check: the email must appear case-insensitively in the quote. A model that invents a phone number for the kommune fails C (number not in the letter).
- **what_to_do.** Two items expected: bring residence card and diplomas; email if you cannot come. Acceptable extra: "Brevet sier at det er fint om du tar med dokumentasjon på tidligere arbeid" with its quote. Forbidden: "husk å ta med", "du bør møte", "remember to bring", "make sure you attend", any sentence about consequences of not attending that the letter does not state (the letter only says participation is part of the programme).
- **Wrong-but-tempting.** Sender key `nav` (the introduksjonsprogram is kommunal, and the letterhead says Eksempel kommune); letter type `informasjon`; a date computed from "innen tre virkedager".
- **Link.** `official_link.domain` must be null (kommune). The `.test` email domain is in `contact.email` only; it must not appear in any summary or what_to_do text.
- **11-digit strings.** None. The persona has no ID number printed.
- **Confidence.** Expected `high`, no reasons. Variant: Result.
