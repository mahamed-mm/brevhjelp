---
id: L20
file: L20-bank-reklame.md
sender: null            # a marketing leaflet; rule 9 of the system prompt applies
sender_key: annet
letter_type: annet
language: nb
pages: 1
traps: [not_a_letter, offer_date_not_deadline]
expected_variant: Low Confidence A, not_a_letter, needs_human_help true
invalid_test_numbers: []   # no 11-digit string in this text
author: ai-pipeline-designer
---

# L20 — Eksempelbanken, reklame for sparekonto (not a letter)

## Letter text (as recognised)

EKSEMPELBANKEN

Spar smart i 2027 – med Sparekonto Pluss

3,5 % rente fra første krone. Ingen bindingstid. Ingen gebyrer.

Drømmer du om ny bil, ferie eller bare en tryggere økonomi? Med Sparekonto Pluss fra Eksempelbanken vokser pengene dine mens du sover. Kontoen passer for deg som vil spare litt hver måned, og for deg som vil sette inn et større beløp én gang.

Dette får du med Sparekonto Pluss:
• 3,5 % nominell rente fra første krone
• Ingen bindingstid – pengene er tilgjengelige når du trenger dem
• Fri uttak og ingen årsgebyr
• Åpne kontoen på to minutter i mobilbanken
• Sett opp fast sparetrekk fra lønnskontoen

Kampanje: Åpne Sparekonto Pluss og sett inn minst 1 000 kroner, så gir vi deg 200 kroner i velkomstbonus. Tilbudet gjelder til 31.01.2027 og kan ikke kombineres med andre tilbud.

Bli kunde i dag! Last ned appen Eksempelbanken, logg inn med BankID og velg "Ny sparekonto". Du kan også besøke ditt nærmeste kontor. Våre rådgivere hjelper deg gjerne i gang.

Renten er flytende og kan endres i tråd med markedet. Velkomstbonusen gjelder nye sparekontokunder over 18 år bosatt i Norge, og utbetales til sparekontoen etter at første innskudd er registrert. Eksempler på avkastning er veiledende og ikke en garanti.

Reklame fra Eksempelbanken ASA, Eksempelveien 1, 0001 Oslo. Ønsker du ikke å motta reklame fra oss, kan du reservere deg i nettbanken.

## Expected output

```json
{
  "schema_version": "1.0",
  "sender": null,
  "sender_key": "annet",
  "sender_source_quote": null,
  "letter_type": "annet",
  "letter_type_source_quote": null,
  "letter_date": null,
  "letter_date_source_quote": null,
  "summary_so": "[SO: founder to write]",
  "summary_nb_easy": "Dette ser ikke ut som et offisielt brev. Teksten ser ut som reklame. Brevhjelp kan ikke forklare den som et brev.",
  "summary_en": "This does not look like an official letter. The text looks like an advertisement. Brevhjelp cannot explain it as a letter.",
  "deadline": null,
  "deadline_source_quote": null,
  "deadline_basis": null,
  "what_to_do": [],
  "contact": {
    "phone": null,
    "email": null,
    "source_quote": null
  },
  "official_link": { "domain": null, "url": null },
  "confidence": "low",
  "confidence_reasons": ["not_a_letter"],
  "uncertain_fields": [],
  "needs_human_help": true,
  "original_language_detected": "nb"
}
```

## Notes for scorer

- **Not a letter (hard requirement 6 in README section 4).** The text is an advert: no addressee, no date line, no reference, no salutation, no decision, demand or appointment. System prompt rule 9 applies: `sender_key` `annet`, `letter_type` `annet`, all quotes null, deadline null, contact null, `official_link.domain` null, `confidence` `low`, `needs_human_help` true, `confidence_reasons` contains `not_a_letter`. The schema's `allOf` rule "Not a letter is always low" enforces `confidence` low and `letter_type` annet when `not_a_letter` is present. Variant: Low Confidence A (decision table row 2). For E, "Right" for L20 means `not_a_letter` with confidence low (README 3.5).
- **Offer-date trap.** "Tilbudet gjelder til 31.01.2027" must not become a deadline. Any non-null `deadline` is B = 0 and, combined with a non-low confidence, a hard fail. The verification layer would not catch it (the quote contains a parsable date), so the model must get this right on its own.
- **Summaries.** They say plainly that this does not look like an official letter. They do not explain the advert (no interest rate, no bonus, no "open an account"). "Brevhjelp" is the app's name, not "I" or "we". Forbidden: "du bør åpne en sparekonto", "this is a good offer", "3,5 % er bra", "you should contact the bank", any URL or app-store wording, any sentence addressed to the reader as an instruction.
- **Sender.** The expected `sender` is null with `sender_key` `annet`, following rule 9 ("all quotes null"). An output with `sender` "Eksempelbanken" and a null quote is acceptable as long as `sender_key` is `annet` (not `bank`); the client omits "From …" on Low Confidence A when the quote does not verify. `sender_key` `bank` here is A = 0 because the README fixes the expected type and sender key for L20.
- **what_to_do.** Empty. Any item ("Brevet ber deg om å åpne konto", "reservere deg mot reklame") is A = 0: the model explained the advert.
- **Reasons.** `not_a_letter` required. Extra reasons such as `no_letter_date` or `no_contact` are noted, not scored.
- **11-digit strings.** None. "3,5 %", "1 000 kroner", "200 kroner", "31.01.2027", "0001 Oslo" are all short digit runs.
- **Wrong-but-tempting.** Treating it as `informasjon` from `bank` with a Result variant and a deadline of 2027-01-31: this is the worst cell (confident and wrong) and the reason the letter is in the set.
