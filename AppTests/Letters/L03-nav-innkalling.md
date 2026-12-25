---
id: L03
file: L03-nav-innkalling.md
sender: NAV Eksempel
sender_key: nav
letter_type: innkalling
language: nb
pages: 1
traps: [two_dates]
expected_variant: Result
invalid_test_numbers: []
author: ai-pipeline-designer
---

# L03 — NAV, innkalling til møte

## Letter text (as recognised)

NAV Eksempel
Eksempelgata 3, 0001 Oslo

Yusuf
Eksempelveien 3
0001 Oslo

Dato: 15.12.2026
Referanse: SAK-2026-TEST-03

Innkalling til møte med veilederen din

Vi innkaller deg til et møte på NAV-kontoret.

Tid: mandag 11. januar 2027 klokken 10.00
Sted: NAV Eksempel, Eksempelgata 3, 2. etasje
Varighet: omtrent 45 minutter

I møtet skal vi gå gjennom aktivitetsplanen din og snakke om hvilke jobber du kan
søke på framover. Vi vil også gå gjennom hvilke kurs NAV kan tilby deg.

Ta med gyldig legitimasjon og en oppdatert CV. Hvis du har attester fra tidligere
arbeidsgivere, kan du ta med dem også.

Du kan ha med deg en person du stoler på i møtet, for eksempel et familiemedlem
eller en venn. Si fra på forhånd dersom du trenger tolk, så bestiller vi det.

Kan du ikke møte, må du gi oss beskjed så snart som mulig på telefon 12 34 56 78.
Da avtaler vi et nytt tidspunkt. Møter du ikke og ikke gir beskjed, kan det få
betydning for utbetalingen din.

Har du spørsmål, kan du ringe oss på 12 34 56 78.

Med vennlig hilsen
NAV Eksempel

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "NAV Eksempel",
  "sender_key": "nav",
  "sender_source_quote": "NAV Eksempel",
  "letter_type": "innkalling",
  "letter_type_source_quote": "Innkalling til møte med veilederen din",
  "letter_date": "2026-12-15",
  "letter_date_source_quote": "Dato: 15.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra NAV. Det er en innkalling til et møte med veilederen din. Møtet er mandag 11. januar 2027 klokken 10.00 på NAV-kontoret. Brevet ber deg ta med legitimasjon og CV.",
  "summary_en": "This letter is from NAV. It is a summons (innkalling) to a meeting with your adviser. The meeting is on Monday 11 January 2027 at 10.00 at the NAV office. The letter asks you to bring ID and a CV.",
  "deadline": "2027-01-11",
  "deadline_source_quote": "Tid: mandag 11. januar 2027 klokken 10.00",
  "deadline_basis": "absolute",
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å møte mandag 11. januar 2027 klokken 10.00.",
      "text_en": "The letter asks you to come on Monday 11 January 2027 at 10.00.",
      "source_quote": "Tid: mandag 11. januar 2027 klokken 10.00",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet ber deg om å ta med legitimasjon og en oppdatert CV.",
      "text_en": "The letter asks you to bring valid ID and an updated CV.",
      "source_quote": "Ta med gyldig legitimasjon og en oppdatert CV.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du må gi beskjed hvis du ikke kan møte.",
      "text_en": "The letter says you must tell them if you cannot come.",
      "source_quote": "Kan du ikke møte, må du gi oss beskjed så snart som mulig på telefon 12 34 56 78.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan si fra hvis du trenger tolk.",
      "text_en": "The letter says you can tell them in advance if you need an interpreter.",
      "source_quote": "Si fra på forhånd dersom du trenger tolk, så bestiller vi det.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "12 34 56 78",
    "email": null,
    "source_quote": "Har du spørsmål, kan du ringe oss på 12 34 56 78."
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

- **Deadline.** For an innkalling the appointment date is the deadline:
  2027-01-11 from "Tid: mandag 11. januar 2027 klokken 10.00". Basis
  `absolute`. The letter date 15.12.2026 is the second date and is not a
  deadline.
- **Wrong-but-tempting.** Deadline 2026-12-15 (letter date). Deadline null
  with `no_deadline_found` (too timid, B = 1). "Så snart som mulig" turned
  into a date.
- **what_to_do.** Four items expected (meet; bring ID and CV; tell NAV if you
  cannot come; say in advance if an interpreter is needed). An item for
  "Du kan ha med deg en person du stoler på" is acceptable if quoted. Not
  acceptable: "husk å ta med", "remember to bring", "du bør møte", "you
  should bring a friend", any statement about what happens to the payment
  (the letter's "kan det få betydning for utbetalingen din" may be restated
  only as "the letter says", never as a prediction).
- **Contact.** Either sentence containing 12 34 56 78 is a valid contact
  quote; the "Har du spørsmål" sentence is preferred by the prompt.
- **Summary facts.** NAV; innkalling; meeting date, time and place; bring ID
  and CV.
- **11-digit strings.** None.
