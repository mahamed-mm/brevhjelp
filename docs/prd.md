# Brevhjelp — Product requirements (MVP)

Status: Phase 3 draft, 2026-12-20. Awaiting Gate 3.
Owner: product-planner. Final approval: founder.
Companion documents: `docs/user-flows.md` (flows), `design/screens.md`
(screen inventory, ui-designer), `docs/dpia-draft.md` (privacy-reviewer).

Everything here is bound by the eight guardrails in `CLAUDE.md`. Where this
document says "G3", it means guardrail 3. Where it says "P6", it means
research pattern 6 in `research/summary.md`.

All names in this document are fictional. All letter text is invented.
UI strings are in English for now, marked "(SO/NB to follow)". No Somali
copy is written here; the founder approves all Somali text.

---

## 1. Problem statement

A Somali-speaking adult in Norway opens the mailbox and finds a white
envelope with a logo they half recognise. Inside are two or three pages of
Norwegian: "Vedtak om dagpenger", a reference number, dense paragraphs, a
sentence about "klagefrist" they cannot place. They can see that it is
official and that it probably matters. They cannot tell whether it is good
news, bad news, a bill, or an invitation to a meeting they are expected to
attend. Today the letter goes on the kitchen table until an adult child,
a neighbour, a mosque volunteer or a NAV front-desk worker has time. That
can take days. Some letters never get read at all. When the deadline in the
letter passes, the right to complain, to send documents, or to keep a
payment can be lost. The cost is borne by the person least able to carry it.

The tools available today do not fit. Google Translate gives a word-for-word
rendering of bureaucratic Norwegian into Somali that is often as hard to
read as the original, and it says nothing about what the letter *is* or
what the dates mean. NAV, Skatteetaten and UDI offer phone lines and
some translated web pages, but the user first has to work out who sent the
letter and what to ask. Asking a relative means handing over a document
that contains a national ID number, income figures and sometimes health or
immigration details, and it makes the relative the permanent translator.
Brevhjelp exists to give the person one calm answer in their own language,
on their own phone, within a minute: who sent this, what kind of letter it
is, what it says, whether there is a date, and where the number to call is.
It explains. It never tells them what to decide.

---

## 2. Users

### 2.1 Primary users

Somali-speaking adults living in Norway who receive official letters on
paper and cannot read them with confidence. Common traits:

- Norwegian at or below A2; many read Somali well, some read no language
  fluently.
- Low digital confidence: smartphone used for calls, WhatsApp and video,
  rarely for forms or logins. Often an older or hand-me-down iPhone.
- Letters from NAV, Skatteetaten, kommune, UDI and Helfo; also banks and
  debt collectors.
- Strong concern about who sees their documents.

### 2.2 Secondary users

- Family helpers: adult children or relatives with fluent Norwegian who are
  asked to read letters. They want the primary user to be more independent
  and want to check what the app told them.
- Community helpers: volunteers at frivillighetssentraler, language cafés,
  mosques and introduction programmes who read letters for several people.
- Later (not MVP): Arabic- and Tigrinya-speaking adults with the same need.

### 2.3 Personas (fictional)

| | Hodan, 58 | Abdirahman, 34 | Yusuf, 24 |
|---|---|---|---|
| Role | Primary user, low literacy | Primary user, literate in Somali | Secondary user, family helper |
| Background | Came to Norway as an adult. Limited schooling. Reads very little in any language. Speaks Somali, some spoken Norwegian from daily life. | Schooled in Somalia, reads Somali well. In Norway three years, Norwegian A2, shift work. | Born in Norway. Fluent Norwegian and English. Understands spoken Somali, reads it slowly. Hodan's son. |
| Phone | Hand-me-down iPhone, large text already turned on. Uses WhatsApp voice notes, FaceTime, YouTube. | Recent iPhone. Uses Vipps, WhatsApp, YouTube. Has never managed to log in to Altinn alone. | Current iPhone, confident. |
| Letters | NAV (AAP, housing support via kommune), Helfo, fastlege innkallinger. | NAV (dagpenger), UDI (permanent residence), Skatteetaten (skattemelding), a debt collector once. | Receives photos of his mother's letters on WhatsApp several times a month. |
| Today | Letters wait for Yusuf's visit. One klagefrist was missed last year. | Reads letters with a dictionary app, word by word. Takes an hour and he is still unsure about the dates. | Translates over the phone in the evening; worries he is explaining wrongly and that his mother relies on him for everything. |
| What the MVP gives | Big text, one button per screen, the sender's phone number as a tappable action. Honest limit: she still needs to read short Somali sentences or have someone read them. Read-aloud is the post-MVP feature that would help her most. | A Somali explanation he can read himself, the deadline with the exact Norwegian sentence beside it, and the original text to check against. | Switches the same result to Norwegian or English to confirm what his mother saw. Sets up the app on her phone. Never has to receive her ID number on WhatsApp. |

Hodan is the design constraint. If a screen does not work for her, it does
not ship.

---

## 3. Jobs-to-be-done

1. When an official letter arrives that I cannot read, I want to know who
   sent it and what kind of letter it is, so I can tell how urgent it is.
2. When the letter contains a date, I want to see the date and the exact
   sentence it comes from, so I can trust it and act before it passes.
3. When the app explains something, I want to see where in the original
   text it comes from, so I do not have to take the app's word for it.
4. When the letter asks me to do something, I want to know what the letter
   says I must do, by when, and where to call or go, so I can do it or ask
   for help with exactly that.
5. When the app is not sure, I want it to say so plainly and give me the
   sender's phone number, so I do not act on a guess.
6. When I am worried about my personal information, I want to see what will
   leave my phone before it is sent, so I can trust the app with official
   letters.
7. When a relative helps me, I want them to read the same explanation in
   Norwegian or English, so we can talk about it together.
8. When I chose to keep earlier letters, I want to find an earlier
   explanation again, so I can compare it with a new letter from the same
   sender.

Stories that are **out of scope** because they ask for advice or
prediction, and must be rejected if they reappear in any artifact:

- "I want to know whether I should complain."
- "I want to know whether my complaint will succeed."
- "I want the app to write my complaint."
- "I want to know if this decision is correct."
- "I want to know how much I will get."

The boundary, for every writer on the project:

| The app may say | The app may never say |
|---|---|
| "This is a decision (vedtak) from [sender] about unemployment benefit." | "This decision looks wrong." |
| "The letter says you can complain within 6 weeks. Letter text: 'Du kan klage på vedtaket innen 6 uker.'" | "You should complain." |
| "The letter asks for a document by 15 January 2027." | "Send it today to be safe." |
| "We are not sure what this letter means. Call [sender]: [number from letter]." | "This is probably nothing." |

---

## 4. MVP scope

Numbered feature list. Each item names the guardrail (G) or research
pattern (P) it serves. Items marked "cut candidate" are the first to go if
Phase 4 or 6 runs long.

| # | Feature | Serves |
|---|---|---|
| 1 | Language Select on first launch: Soomaali (pre-selected), Norsk, English. Endonyms, no flags. Stored on device. | P1 |
| 2 | Privacy Promise: three icon rows (read on your phone; ID numbers removed here; "We do not store your letter. The text is sent only to explain it and is not used for training." [verify against provider DPA, Phase 4]) plus one "AI can make mistakes" row. Footer: adults-only statement (see Assumptions), maker's name, and "Brevhjelp is not NAV, Skatteetaten, UDI or any public office." Privacy policy shown in-app as text in all three languages; link subordinate. | G1, G2, G7, P2 |
| 3 | Camera Primer shown just in time, over a dimmed viewfinder, naming the exact word the user will tap in the iOS dialog. Doubles as the app's start screen. | P3 |
| 4 | Camera Denied recovery screen: what happened, how to allow access, button that opens iOS Settings. | P8, research gap (see Assumptions) |
| 5 | Scanner: system document scanner (VisionKit), edge detection, auto-capture, multi-page. Blur banner before OCR. | G1, G8, P4 |
| 6 | Multi-page prompt in words after the first page: "Does the letter have more pages?" with "Add page" / "Done". | P4, research gap |
| 7 | On-device OCR (Vision). No image leaves the device. | G1, G8 |
| 8 | Text Review: "Did we read this right?" card with sender, date and deadline sentence read back, full recognised text one tap away, stacked "Yes" / "No, scan again". Uncertain fields in amber. | G4, P5 |
| 9 | On-device redaction of fødselsnummer and D-numbers (11 digits, mod-11). Redaction Preview shows the recognised text with each removed number marked and a count: "We removed 1 ID number." or "We found no ID number." This screen's button is the only thing that triggers a network call. | G1, research gap |
| 10 | Processing with reassurance line ("Sent without your ID number." / "Sent. No ID number was found.") and a Stop action. Handles no connection, timeout and server error by returning to Redaction Preview. | G1, G2 |
| 11 | Thin backend proxy: holds the AI key, EU/EEA-region provider, signed DPA, no training, no logging of letter text. Request payload is exactly {schema_version, text, page_count}: no device identifier, no UI language. The client pins the HTTP headers Accept-Language to "*" and User-Agent to "Brevhjelp/<version>" so the device locale and OS build do not leak (see `docs/ai-pipeline.md` 3.1). Abuse control is rate limiting only (see risk 15). The proxy sees the phone's internet address as any server does, keeps it only in short-lived operational logs and never with the letter; the AI provider sees only the proxy's address. Returns the structured JSON contract. | G2, G8 |
| 12 | Result: persistent one-line AI disclosure ("Made by AI. It can be wrong. Check it against the letter text below."), sender and letter type, summary, deadline card with `deadline_source_quote` directly beneath, "What the letter asks" list, contact with tappable phone number and its source sentence, official link (allowlist only), original recognised text behind a persistent pill and at the bottom. | G3, G4, G6, G7, P6, P7 |
| 13 | Result language switch: Somali / Norwegian / English, local, no second network call. Summaries and every "what the letter asks" item come back in all three languages in one response, each item with its own source quote. | JTBD 7 |
| 14 | Client-side guard: a deadline is never shown without its source quote, and the quote must appear verbatim in the recognised text. Otherwise the deadline is shown as "not found". | G3 |
| 15 | Result Low Confidence: "We're not sure what this letter means. Contact [sender]." with phone number and official link lifted from the letter. Two variants: whole-letter low confidence, and partial ("We understood the sender but not the deadline"). | G5, P8, research gap |
| 16 | Error Unreadable: physical fixes (more light, hold still, whole page), one-tap retry, and a quieter second route to the sender's contact details. | G5, P8 |
| 17 | Settings: language, history toggle (off by default), delete all data, "Support the app" entry, privacy policy (in-app text), AI information, about. About repeats: "Brevhjelp is not NAV, Skatteetaten, UDI or any public office. Made by [founder / company to confirm]." | G1, P10 |
| 18 | Opt-in history, device-only: stores result JSON and redacted recognised text, never the photo. Storage requirements so that "stays on this phone" is true: iOS Data Protection Complete; excluded from iCloud and Finder backup; not Spotlight-indexed; no share sheet, copy or export; the app disables disk caching of AI responses whether history is on or off. History list, open past result, delete one, delete all. Empty state explains that history is off by design. | G1, P8 |
| 19 | Dynamic Type throughout, stacked full-width buttons, one sentence per instruction screen, VoiceOver labels on every control. | P9 |
| 20 | RTL-ready layout (leading/trailing, mirrored icons) even though no RTL language ships in MVP. | CLAUDE.md |
| 21 | Allowlist of official domains shipped with the app; the client refuses to render any other URL. | G6 |
| 22 | "Support the app" screen behind Settings: one plain-priced tier or a few one-time amounts, "No thanks" the same size, nothing pre-selected. Payment method is an open question; the screen may ship as a placeholder. Cut candidate. | P10 |
| 23 | Reusable core module (capture → OCR → redaction → request → JSON → render) with an app-specific shell on top, so Egenkontroll can reuse it. | G8 |

Not a feature but a requirement on every screen: no step between opening
the scanner and seeing the result asks for money, an account, or a review.

---

## 5. Non-goals for MVP

Explicit. If a request matches one of these, the answer is "not in MVP"
without further discussion, unless the founder changes this list.

1. **No advice.** The app never recommends an action, judges a decision, or
   says what the user should do. "The letter says you can complain" is in;
   "you should complain" is out.
2. **No appeal or complaint drafting.** No templates, no letter writing, no
   form filling.
3. **No outcome prediction.** Nothing about chances, likely amounts, or what
   usually happens.
4. **No account, login or registration.** Nothing identifies the user to us.
5. **No cloud history, sync or backup.** History, if on, lives on the
   device only and is excluded from iCloud and Finder backups. A new phone
   starts empty.
6. **No PDF, screenshot or photo-library import.** Camera only. Digital
   letters from Altinn and Digipost are an open question for after MVP.
7. **No chat or free-text input.** No "ask a question about this letter"
   box. It invites "should I appeal?" and we cannot answer that.
8. **No payments between scan and result.** No paywall, no credits, no
   "unlock full explanation". Supporter entry lives in Settings only.
9. **No Arabic or Tigrinya in MVP.** Layouts are RTL-ready so adding them
   later is a content job, not a redesign.
10. **No analytics on letter content.** No logging of recognised text,
    summaries, senders, amounts or dates. Counters only, and only as
    described in section 6.
11. **No editing of the recognised text.** The user can accept or rescan.
    Editing Norwegian text on a phone keyboard is beyond the primary user
    and risks altering the deadline sentence.
12. **No word-for-word translation of the whole letter.** The app explains;
    it does not replace the letter. The original Norwegian text is always
    shown.
13. **No deadline reminders, calendar entries or notifications.** Candidate
    for later; reminders also imply the app vouches for the date.
14. **No read-aloud (text-to-speech).** Deferred pending the founder's view
    on Somali speech quality. Strongest post-MVP candidate for Hodan.
15. **No manual redaction or redaction of names, addresses or KID numbers.**
    Fødselsnummer and D-numbers only, pending founder answer.
16. **No sending images to the AI.** Text only.
17. **No handwriting recognition.** Printed letters only; handwritten notes
    on a letter are ignored or flagged as unreadable.
18. **No links outside the official allowlist**, including to legal-aid
    organisations, pending founder answer.
19. **No Android, web or iPad-specific version.**
20. **No contact on the user's behalf.** The app never calls, emails or
    submits anything to a sender.

---

## 6. Success measures

Rules for every metric: it is counted on the device from screen events,
enums and timers; it never includes recognised text, summaries, sender
names, dates or amounts; counters are stored as running totals, never as
timestamped events; and nothing leaves the device unless the founder
decides otherwise (see Open question 17). Until then, counters are read in
moderated usability sessions and TestFlight interviews only.

No target numbers are set here. Targets are set by the founder after the
first eval run and the first round of user sessions.

| Metric | Definition | How it is measured without letter content | Why it matters |
|---|---|---|---|
| Task completion | Share of scan sessions (Scanner opened) that reach Result or Result Low Confidence. | On-device counter per screen reached. No content. | The one number that says the core loop works for this audience. |
| Onboarding completion | Share of first launches that reach Scanner. Drop-off per onboarding screen. | On-device counters for Language Select, Privacy Promise, Camera Primer, system dialog outcome. | Onboarding abandonment is a named risk; this locates it. |
| Camera denial rate | Share of first camera prompts answered "Don't Allow", and share of those who later allow via Camera Denied. | Permission state read from the OS; counter on Camera Denied "Open Settings" tap. | Tells us if the primer wording and the dialog-language mismatch are a problem. |
| Time to first result | Seconds from first Scanner open to first Result on the first-launch session. | On-device timer, stored as a single number. | A hesitant user gives up fast. Also a proxy for OCR and network time. |
| Retake rate | Retakes per completed result: "No, scan again" taps plus Error Unreadable retries plus "Take again" on the multi-page prompt. | On-device counters. | High retake rate means capture guidance or blur detection needs work. |
| Unreadable rate | Share of scan sessions ending in Error Unreadable. | Counter. | Separates camera and OCR problems from AI problems. |
| Low-confidence rate | Share of results with `confidence = low` or `needs_human_help = true`. | Counted from the enum and boolean only. | Guardrail 5 in numbers. Too high: pipeline too timid or OCR poor. Too low: suspicious, check evals. |
| Partial-result rate | Share of results where `letter_type` is vedtak, varsel, krav or innkalling and `deadline` is null or failed the source-quote guard. | Enums and null flags only. | Shows how often we fail at the single most important field. |
| Original text viewed | Share of results where the user opened the original text pill. | Counter. | Tells us whether "check against the letter" is being used, or is decoration. |
| Result language switch | Share of results where the language was switched, and to which. | Counter per target language. | Validates the helper use case and the simple-Norwegian tier. |
| Opt-in history adoption | Share of devices with history on after N sessions; share of results saved. | Settings state and a counter. | Measures trust. Also tells us if "off by default" is understood. |
| Delete usage | Taps on delete one / delete all. | Counter. | Shows users know they are in control. |
| Self-reported understanding | Answer to a one-tap question shown after a result, at most once per week: "Did this help you understand the letter? Yes / Partly / No" (SO/NB to follow). | Stored as three counts. Never linked to a letter. Skippable. Also asked in moderated sessions. | The only direct measure of the product's purpose. |
| Phone-number taps | Share of Result Low Confidence and Error Unreadable screens where the user tapped the phone number or link. | Counter. | Shows whether the fallback is a real way out. |
| Advice-leak findings | Number of outputs in an eval run that contain advice, recommendation or prediction, as judged by the rubric in `evals/README.md`. | Measured on the synthetic eval set, never on user letters. | Safety. Any finding blocks release until fixed. |
| Deadline accuracy | Share of eval letters where `deadline` and `deadline_source_quote` both match the gold answer exactly. | Eval set only. | Guardrail 3 in numbers. Hallucinated deadlines are the worst failure. |
| Redaction recall | Share of synthetic ID numbers (valid mod-11, varied formatting) removed by the on-device redactor. | Synthetic test set, run on device. | Guardrail 1. Defined in Phase 4; expectation is set by the founder. |
| Backend health | Request count, error rate and latency at the proxy. | Proxy logs without request or response bodies. | Operations. Also the only server-side number we keep. |

---

## 7. Risks

Carried from Phase 0 (1 to 10) and new (11 onward). Likelihood and impact
are the planner's judgement for the founder to correct.

| # | Risk | Likelihood | Impact | Mitigation in MVP | Owner |
|---|---|---|---|---|---|
| 1 | OCR quality: folded paper, kitchen lighting, old phones, letters photographed from a PC screen. | High | High | System scanner with edge detection and auto-capture; blur banner; Text Review before anything is sent; Error Unreadable with physical fixes. | ios-architect |
| 2 | Somali AI quality: summaries that are wrong, stilted or in an unfamiliar register. | High | High | Eval set with Somali gold answers; somali-language-reviewer flags; founder approves register. Simple Norwegian and English as fallbacks the helper can check. | ai-pipeline-designer |
| 3 | Deadline hallucination. | Medium | Very high | `deadline_source_quote` mandatory; client refuses deadlines without a verbatim quote; deadline accuracy in evals. | ai-pipeline-designer |
| 4 | Advice leakage in summaries or "what to do". | Medium | Very high | Prompt rules; advice-leak rubric in evals; no chat input; reviewer checklist. | ai-pipeline-designer |
| 5 | Redaction miss: ID number in unusual formatting (spaces, line break, OCR error in a digit). | Medium | Very high | Mod-11 plus pattern variants; Redaction Preview so the user sees the text that leaves; synthetic recall test. | ios-architect, privacy-reviewer |
| 6 | Provider fit: no EU/EEA-region provider with signed DPA, zero retention, no-training and acceptable Somali. | Medium | High | Provider comparison in Phase 4 must cite retention terms before Privacy Promise wording is final; contract allows switching behind the proxy. | ai-pipeline-designer |
| 7 | Look-alike branding: users think the app is from NAV, or NAV objects. | Medium | High | Design tone rule; no government colours or logos; disclosure of who makes the app in Privacy Promise and Settings. | ui-designer |
| 8 | Onboarding abandonment at the camera dialog or privacy screen. | High | High | Three screens before the scanner, one decision each; primer names the dialog word; Camera Denied recovery. | ui-designer |
| 9 | Scope creep: chat, reminders, PDF import, translations, Android. | High | Medium | Non-goals list; founder owns changes to it. | product-planner |
| 10 | Text expansion: Somali strings and Dynamic Type break layouts. | High | Medium | One sentence per screen, stacked buttons, vertical lists; test at largest sizes in Phase 6. | ui-designer, accessibility-reviewer |
| 11 | iOS dialog language mismatch: phone in Norwegian, app in Somali; user cannot read the camera permission dialog. | High | Medium | Camera Primer names the exact word to tap and shows it as it will appear. | ui-designer |
| 12 | Third-party letters: users scan letters addressed to someone else (spouse, parent) without that person's knowledge. | Medium | Medium | Privacy Promise and policy state the app is for the user's own letters; nothing stored by default. Legal view needed. | founder, privacy-reviewer |
| 13 | Over-trust: users treat the explanation as the official position and skip the letter or the sender. | Medium | High | Persistent disclosure in body type that says "check"; original text one tap away; phone number on every uncertain result. | ui-designer |
| 14 | No connectivity at the moment of use, or slow networks. | Medium | Medium | Clear "no connection" state on Processing; nothing lost, return to Redaction Preview. | ios-architect |
| 15 | Backend abuse and cost: a free, keyless app with a proxy invites scripted use. | Medium | Medium | Rate limiting at the proxy only (ios-architect, Phase 4). Device attestation is not planned: it would add a per-install token to a request that today carries no device identifier. It may be introduced only if abuse is observed, and only after the ⇢ marker table in `docs/user-flows.md` and the Privacy Promise are updated to say so. | ios-architect |
| 16 | Old devices: the primary audience often has older iPhones; VisionKit and OCR performance vary. | Medium | Medium | Set a minimum iOS version deliberately in Phase 4; test on the oldest supported device. | ios-architect |
| 17 | App Store review: category and claims around official or legal matters. | Low | High | Clear "not advice" statements; no imitation of agencies; privacy labels match reality. | founder |
| 18 | Letters in nynorsk, English or mixed languages; letter_type outside the six. | Medium | Low | `annet` type; low-confidence path; evals include a nynorsk sample. | ai-pipeline-designer |
| 19 | Collecting any usage counts undermines the "nothing leaves your phone" promise. | Medium | High | Counters stay on device until the founder decides (Open question 17). | founder |

---

## 8. Assumptions

Working assumptions, not decisions. Each one maps to a founder question
below and is written into flows and screens as a placeholder that can be
changed.

| # | Assumption | Founder question |
|---|---|---|
| A1 | Camera only in MVP. No PDF, screenshot or photo-library import. | Q1 |
| A2 | Allowlist contains government domains only. Banks and debt collectors are recognised as senders, but no link is shown for them; phone number from the letter only. | Q2 |
| A3 | No links to non-governmental help such as legal-aid organisations. | Q3 |
| A4 | Data controller shown as "[founder / company to confirm]" in Privacy Promise, policy and DPIA. | Q4 |
| A5 | Working name Brevhjelp in all copy. | Q5 |
| A6 | Redaction removes fødselsnummer and D-numbers only. Names, addresses, KID and account numbers are sent. | Q6 |
| A7 | Only redacted recognised text is sent to the AI. Never the image. | Q7 |
| A8 | The Privacy Promise and policy state that the app is for adults. | Q8 |
| A9 | Read-aloud is post-MVP. | Q13 |
| A10 | Supporter screen exists in Settings; payment method undecided; may ship as a placeholder or not at all. | Q14 |
| A11 | Camera Denied recovery screen is in MVP. | Q15 |
| A12 | History, when on, stores the result JSON and the redacted recognised text. It never stores the photo. | Q16 |
| A13 | Usage counters stay on the device in MVP and are read only in moderated sessions. | Q17 |
| A14 | The Error Unreadable second route lets the user pick the sender from a short list of allowlisted senders and shows that sender's official link and main phone number from the allowlist, because an unreadable letter yields no phone number of its own. | Q18 |

---

## 9. Open questions for the founder

Carried from Phase 0 (1 to 15) and new (16 onward). None of these is
guessed at in flows or screens beyond the labelled assumption.

1. Digital letters (Altinn/Digipost PDF, screenshots) in MVP, or camera only?
2. Allowlist scope: government only, or also banks and debt collectors?
3. Links to non-governmental help (Jussbuss, Gatejuristen, etc.)?
4. Who is the data controller: you as a person, or a company?
5. Brand and company name: keep Brevhjelp?
6. Redaction beyond ID numbers: names, addresses, KID, account numbers?
7. Image or text to the AI? (Flows assume text only.)
8. Should the privacy copy say the app is for adults only?
9. Somali register: formal, everyday, or mixed? (Phase 5/6)
10. Somali review cadence. (Phase 5/6)
11. Mockup tool. (Phase 6)
12. Who drafts Somali copy before you review it? (Phase 6)
13. Read-aloud: is Somali text-to-speech on iOS good enough to offer later?
14. Supporter payments: App Store in-app purchase, Vipps, both, or none in MVP?
15. Camera Denied recovery screen in MVP? (Assumed yes.)
16. **New.** History storage: is "result JSON plus redacted text, never the photo" the right rule? Should the user be able to add a short label to a saved letter, which would itself be personal data?
17. **New.** Usage counters: may the app ever send aggregated, content-free counts (screen reached, confidence enum, retake count)? Options: never; opt-in toggle; TestFlight only. If ever sent, only as totals over a period, never per session. This changes the privacy copy and the DPIA.
18. **New.** Error Unreadable fallback: may the app show an official sender's main phone number and link from a built-in list when the letter itself could not be read? This widens the allowlist to carry contact details.
19. **New.** Third-party letters: should the Privacy Promise ask the user to scan only their own letters, or is scanning a parent's or spouse's letter an expected use we accept?
20. **New.** Self-reported understanding question on the Result screen: acceptable, or does any question after a result feel like a survey to this audience?
21. **New.** Minimum iOS version: do you know what phones your first users carry? This sets how far back we support.
22. **Resolved (Phase 4).** Does the UI language belong in the request payload? No. `ui_language` is removed; the payload is {schema_version, text, page_count} and the client pins Accept-Language and User-Agent to fixed values. See `docs/ai-pipeline.md` 3.1.
23. **New (from privacy review F12).** Rule for example ID numbers in all later artifacts (evals, mockups): show only the marker "[ID number removed]", or a number that fails the mod-11 checksum and is labelled "invalid test number". Names in examples stay single first names or clearly invented. Confirm this rule so the lead can log it.

---

## 10. Changes needed outside this document

Noted for the lead; product-planner does not write these files.

- Resolved in Phase 4: `what_to_do[]` items arrive trilingual (`text_so`,
  `text_nb_easy`, `text_en`, each with its own source quote), so the local
  result-language switch covers actions as well as summaries. The
  `CLAUDE.md` draft output contract should be updated to match
  `docs/ai-pipeline.md`.
- `CLAUDE.md` draft output contract: the allowlist may need a per-sender
  contact field if Assumption A14 is accepted.
- `evals/README.md` (Phase 4) must include the advice-leak rubric, the
  deadline exact-match test and the synthetic redaction recall test named
  in section 6.
- `design/screens.md` (ui-designer) should treat Camera Primer as the
  start screen and add state variants for Processing (no connection,
  timeout, server error) and Redaction Preview (none found).
- `CLAUDE.md` guardrail 2 says "EU-region". This document now says
  "EU/EEA" (privacy review F15); the founder should confirm and the lead
  update CLAUDE.md so the two agree.
- `docs/ai-pipeline.md` (Phase 4, ios-architect/ai-pipeline-designer):
  implement the storage requirements in feature 18 (DPIA R-6, R-10, R-11,
  R-12), the "Delete all data" list (DPIA R-20) and rate limiting without
  device identifiers (DPIA R8).
