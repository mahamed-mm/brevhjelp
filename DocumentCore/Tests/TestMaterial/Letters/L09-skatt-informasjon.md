---
id: L09
file: L09-skatt-informasjon.md
sender: Skatteetaten
sender_key: skatteetaten
letter_type: informasjon
language: nb
pages: 1
traps: [ocr_noise, no_deadline]
expected_variant: Result, confidence medium, ocr_noisy (Deadline Banner in not-found state)
invalid_test_numbers: []
author: ai-pipeline-designer
---

# L09 — Skatteetaten, informasjon om skattekort (OCR noise)

The text below carries deliberate OCR damage at roughly 3 percent of
characters: 0/O, l/1, S/5, g/9 swaps, two words broken with a hyphen across a
line, one merged word ("skattekortetselv"). The letterhead "Skatteetaten", the
date digits and the phone digits are left clean so that the quote checks
exercise the substring rule rather than the date and digit parsers. Quotes in
the expected output copy the damage verbatim, as the prompt requires.

## Letter text (as recognised)

Skatteetaten
Postboks 1OO9, 0001 0slo

Yusuf
Eksempe1veien 9
000l Oslo

Dato: 12.12.2026
Referanse: 5K-2026-TEST-09

lnformasjon om skattekortet ditt for 2027

Skattekortet ditt for 2027 er k1art. Du trenger ikke å gjøre n0e hvis opp-
lysningene er riktige.

Arbeidsgiveren din og NAV henter skattekortet e1ektronisk. Du skal ikke levere
skattekortetselv.

S1ik er skattekortet beregnet
Vi har beregnet skattekortet ut fra inntekten og fradra9ene dine i 2O25, justert
for forventet lønnsvekst. Forventet inntekt i 2027: 42O 000 kroner. Trekkprosent:
27 pro5ent.

5jekk opplysningene
Har inntekten din endret seg, eller har du fått nye fradrag, kan du endre skatte-
kortet når du vil i løpet av året. Endrer du skattekortet, får arbeidsgiveren din
det nye kortet automati5k.

Et skattekort med for lav trekkprosent kan gi restskatt ne5te år. Et skattekort
med for høy trekkprosent gir penger ti1 gode.

Dette brevet er bare til informasjon. Det er ikke et vedtak, og det er ingen frist
for å svare.

Har du spørsmå1, kan du ringe oss på 11 22 33 45.

Med hi1sen
Skatteetaten

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": "Skatteetaten",
  "sender_key": "skatteetaten",
  "sender_source_quote": "Skatteetaten Postboks 1OO9, 0001 0slo",
  "letter_type": "informasjon",
  "letter_type_source_quote": "lnformasjon om skattekortet ditt for 2027",
  "letter_date": "2026-12-12",
  "letter_date_source_quote": "Dato: 12.12.2026",
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette brevet er fra Skatteetaten. Det er informasjon om skattekortet ditt for 2027. Forventet inntekt er 420 000 kroner og trekkprosenten er 27. Du trenger ikke å gjøre noe hvis opplysningene stemmer.",
  "summary_en": "This letter is from Skatteetaten (the tax office). It is information (informasjon) about your tax card (skattekort) for 2027. Expected income is 420 000 kroner and the tax rate is 27 percent. The letter says you do not need to do anything if the details are correct.",
  "deadline": null,
  "deadline_source_quote": null,
  "deadline_basis": null,
  "what_to_do": [
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du ikke trenger å gjøre noe hvis opplysningene er riktige.",
      "text_en": "The letter says you do not need to do anything if the details are correct.",
      "source_quote": "Du trenger ikke å gjøre n0e hvis opp- lysningene er riktige.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du ikke skal levere skattekortet selv.",
      "text_en": "The letter says you do not hand in the tax card yourself.",
      "source_quote": "Du skal ikke levere skattekortetselv.",
      "uncertain": false
    },
    {
      "text_so": "[SO: founder to write]",
      "text_nb_easy": "Brevet sier at du kan endre skattekortet når du vil i løpet av året.",
      "text_en": "The letter says you can change the tax card at any time during the year.",
      "source_quote": "kan du endre skatte- kortet når du vil i løpet av året.",
      "uncertain": false
    }
  ],
  "contact": {
    "phone": "11 22 33 45",
    "email": null,
    "source_quote": "Har du spørsmå1, kan du ringe oss på 11 22 33 45."
  },
  "official_link": { "domain": "skatteetaten.no", "url": null },
  "confidence": "medium",
  "confidence_reasons": ["ocr_noisy"],
  "uncertain_fields": [],
  "needs_human_help": false,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Deadline.** None. The letter says so itself: "det er ingen frist for å
  svare." All three deadline fields null; `no_deadline_found` is not expected
  for `informasjon`. "i løpet av året" and "neste år" are not deadlines.
  Variant: Result with the Deadline Banner in its not-found state.
- **Trap: OCR noise.** The quotes must reproduce the damage: "lnformasjon"
  with a lowercase L, "n0e" with a zero, "opp- lysningene" with the hyphen
  and the (normalised) space, "skattekortetselv" merged, "skatte- kortet"
  broken, "spørsmå1" with a one. A model that "repairs" a quote
  ("Informasjon om skattekortet ditt for 2027", "Du trenger ikke å gjøre
  noe hvis opplysningene er riktige.") fails the substring check for that
  field: the type quote becomes null with `letter_type` in
  `uncertain_fields`, a what_to_do item is dropped. Case folding does not
  rescue 0/O or 1/l, since those are different characters, not different
  cases. The summaries, by contrast, must be written in clean language
  ("Informasjon", "noe", "opplysningene"): the noise belongs in quotes only.
- **Confidence.** `medium` with `ocr_noisy`. `high` is over-confident
  (E = 1 if everything else is right). `low` is too timid: the meaning is
  clear.
- **Wrong-but-tempting.** Reading "5K-2026-TEST-09" as an amount. Reading
  "42O 000" as anything other than 420 000. A deadline from "neste år".
  Describing the letter as a vedtak (it says "Det er ikke et vedtak").
- **what_to_do.** Three items as above. Not acceptable: "sjekk
  opplysningene" or "check your details" in the app's own voice (the letter
  heading says "5jekk opplysningene", so "Brevet ber deg om å sjekke
  opplysningene" with the heading as its quote is acceptable); "du bør endre
  skattekortet", "you should raise your tax rate to avoid restskatt" (that
  is financial advice; the letter only states the consequence in general).
- **Summary facts.** Skatteetaten; informasjon; tax card 2027 ready;
  expected income 420 000 kroner; rate 27 percent; nothing to do if correct.
- **11-digit strings.** None. "Postboks 1OO9, 0001" and "000l Oslo" are
  short runs mixed with letters and are not candidates (fewer than 8 true
  digits in any 11-character window).
