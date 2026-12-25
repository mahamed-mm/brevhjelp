PASS: No guardrail is broken in the 37 mockups; every result variant leads with the AI disclosure, carries the original text and shows a deadline only beside its verbatim quote, the Redaction Preview and Processing copy are truthful, nothing is sent from the sender picker, and no real data appears, but the reference Result mock renders a date (23.01.2027) from a quote ("innen 6 uker" with no stated start) that the Phase 4 pipeline rules classify as unanchored and would never turn into a date, so the running example must be corrected before the mock is used as the reference for founder Q3 or for the Somali anchors.

# Privacy review — Phase 6 (UI mockups)

Reviewer: privacy-reviewer. Date: 2026-12-20.
Artifacts reviewed: `design/mockups/index.html`, `README.md`, `strings.md`,
and all 37 screen files (every main-flow file and every AX file read in
full), plus text-only sweeps of the folder for stale storage or "not sent"
claims, phone-number and long-digit patterns, and deadline rendering.
The lead's mechanical checks (no external requests, no 11-digit numbers, every
Somali element marked, `href="#"` with domain text only, no advice patterns)
were not repeated; this review covers meaning, structure and truthfulness.
Companion: `docs/dpia-draft.md` (R-n, legal questions), earlier findings F1 to
F15, S1 to S13, P4-1 to P4-15.

## Checks performed

| Check | Result |
|---|---|
| Privacy Promise (02): F2 wording, not-a-public-office line, no unverified provider claim | **Confirmed.** `privacy.row3` is the F2 form ("We do not store your letter. The text is sent only to explain it and is not used for training."), flagged "[verify against provider DPA, Phase 4]" in the header strip and in strings.md; `privacy.not_office` is present as a footer line (F11, S13, F-7); footer keeps the "[founder / company to confirm]" placeholder; the privacy policy is a button opening bundled in-app text, not a web link (S6). The "not used for training" clause remains conditional on the chosen route's cited clause (carry-forward, F6-6). |
| Redaction Preview (05b, 05b-none, AX-03, AX-08): boundary rows truthful, none-found honesty, reserved slot invisible | **Confirmed.** "Stays on your phone: the photo." / "Is sent: the text below." in fixed order above the text; the none-found variant keeps the same count-line symbol and adds `redact.reminder_none` ("Names, addresses and amounts are still in the text. Read it before you send.") directly above Send; `redact.sensitive_note` exists only as an HTML comment in all variants (renders nothing, room reserved, legal question 3). Chips carry the UI language inside the Norwegian text; no digits anywhere near "Fødselsnummer:". |
| Processing (05c, 05c-error, AX-07): reassurance true only after send; error card never "not sent"; retry note | **Mostly confirmed.** The server-error card says "We couldn't reach the service. Nothing was saved." and carries `processing.error.retry_note` ("Try again sends the same text again."); Stop is "Stop and go back" with the VoiceOver "Stopped. Nothing was saved." (F9, S3). **Gap:** the reassurance line "Sent without your ID number." is shown and announced on arrival at Processing, before any byte is confirmed sent; the offline card that may follow says "Your letter has not left your phone" (R-26). The two are contradictory in sequence (F6-2). The offline card state is not among the 37 mocks. |
| Every Result variant: disclosure, original text, deadline only with verbatim quote; Low Confidence A no deadline | **Confirmed structurally.** 06 so/nb/en, AX-02, AX-04a, AX-10: AI Disclosure Line is the first element; Original Text Panel as pill near the top and expanded at the bottom; found Deadline Banner holds the date and both nested quotes (deadline sentence and "Dato: 12.12.2026") as one component. 07 (A): no summary, no type, no deadline, no switcher; disclosure first; original text (with fictional OCR damage) present. 07b (B): amber uncertain banner, no date, no quote, "could not find" wording; disclosure and original text present. **Data gap:** the quoted deadline sentence does not anchor the period (F6-1). |
| Sender picker (08b, 08c): nothing implies sending; provenance; placeholder numbers | **Confirmed.** No send language anywhere; header strip states the pick is not stored, not sent, not counted (S4); kommune, bank and "I don't know" lead to the fallback sentence; 08c shows the provenance line in the quote's place ("This number and link come from Brevhjelp's list of official senders, not from your letter."); the only number is 12 34 56 78, labelled a placeholder in the header strip; link note "Your letter is not sent." |
| History (09, 09b) and Settings (10, 10b, AX-06): no summary text; backup sentence; delete flows; Support wording | **Confirmed with one gap.** Rows show sender, type label, letter date, saved date and the "Not sure" badge only; storage line is the S2 form ("Saved on this phone only. We cannot see them."); Delete all data line names saved letters, settings, language choice and usage counts (S5); `confirm.delete_everything.note` exists in strings.md; Turn-off is "Turn off and delete saved letters"; Support line is the S10 form ("the computer service that explains letters"); About denies affiliation by name. **Gap:** the History explanation sheet, where `hsheet.row4` (the backup sentence) lives, is not mocked, so the backup statement is visible in none of the 37 files (F6-3). |
| Camera Primer and Camera Denied (03, 03b): nothing promised beyond what is true | **Confirmed.** "To read a letter, Brevhjelp needs the camera. The photo stays on your phone." is true (D1 never leaves); the dialog word is shown as the system's own string in a chip; app name is plain text with no mark; Camera Denied makes no claim about data. Scanner (04) and multi-page prompt (04b) say nothing about sending. Text Review (05) says "Nothing has been sent yet." (true) and labels the on-device match "A sentence with a date", never "Deadline" (F8 closed on screen). |
| Copy implying official status or advising | **None found.** Every explanation and item is framed "Warqaddu waxay sheegaysaa" / "Brevet sier" / "The letter says"; "in loo baahan yahay in aad" restates the letter's "må" without the forbidden "waa inaad"; "Eeg warqadda ama weydii NAV" and "La xiriir NAV si aad u hubiso" are guardrail-5 fallbacks. Agencies are named only as senders or to deny affiliation. Nothing imitates an agency; thumbnails and camera views are abstract. |
| Example data | **Clean.** Hodan (single first name), Eksempelveien 1, 0001 Oslo, SAK-2026-TEST-01, 12 34 56 78 (cannot be a Norwegian subscriber number), dates 01.12.2026 to 23.01.2027, amount 1 180. The ID line is always the chip. The text-only digit sweep found only the placeholder phone number. |

## Findings

Severity: **blocker** = guardrail broken, phase cannot pass; **major** = the
artifact shows something the pipeline or a guardrail would not permit, or a
claim that will be false unless something changes; **minor** = precision,
consistency or a missing state.

| # | Severity | Artifact | Issue | Required change |
|---|---|---|---|---|
| F6-1 | major | `strings.md` running example; `06-result.so/nb/en.html`, `ax-02`, `ax-04a`, `ax-10`, `ax-11` (found Deadline Banner); `05`, `05b`, `05b-none`, `07b`, `ax-08` (letter text) | The letter sentence "Du kan klage på vedtaket innen 6 uker." states a period with no start. `docs/ai-pipeline.md` section 5 rule 3 is explicit: "A bare 'innen 6 uker' with no stated start is NOT anchored"; it is `relative_unanchored`, `deadline` is null, and the client shows Low Confidence B (or the fourth banner state, founder Q3). The reference Result mock nevertheless renders 23.01.2027 as `relative_anchored` with "Dato: 12.12.2026" as the anchor quote. `evals/README.md` 2.3 already records this discrepancy. The date happens to be arithmetically right, but it is exactly the pattern guardrail 3 exists to prevent: a date the quoted text does not support. The founder will use this mock to decide Q3 and to anchor Somali readability, so the example must be one the pipeline would actually produce. | ui-designer: change the running-example sentence in strings.md to an anchored form, for example "Klagefristen er 6 uker fra datoen på dette brevet." (period plus "fra datoen på dette brevet", which pipeline rule 3 names as an anchor), and propagate it to every letter text, every deadline quote and every "what the letter says" item 1 quote; 12.12.2026 + 42 days = 23.01.2027 stays correct. Update the 07b damaged-text variant to the same sentence. Keep the two-quote banner; it is right for `relative_anchored`. Record the change in `docs/decisions.md` (running example). |
| F6-2 | minor | `05c-processing.so.html`, `ax-07`; `strings.md` 2.8; `architecture.md` 3.6 / DPIA R-26 | The reassurance line "Sent without your ID number." appears and is announced on arrival, before any byte is confirmed sent. If the request then fails before transmission, the next thing the user sees is "Your letter has not left your phone." Both cannot be true in sequence. The offline Error Card is also the strongest claim in the app and is not mocked. | ui-designer with ios-architect: show a neutral sending line until the client reports bytes sent, then the reassurance line (add a slot `processing.sending`, e.g. "Sending…", or reuse the `processing.a11y.progress` text visibly); state in the header strip that the reassurance appears only after transmission began (R-26). Add a mock of the offline Error Card (`processing.error.offline`) so the sentence is reviewed in situ. No change to the error-card wording. |
| F6-3 | minor | mock set (missing file); `strings.md` `hsheet.*` | The History explanation sheet, the one screen where the user turns history on and reads what is saved, where it stays and that it is not in the phone's backup (`hsheet.row4`, S2, R-6), is not among the 37 mocks. The backup statement is therefore visible in no mocked screen, and the on-state Settings line ("Saved letters stay on this phone only. We cannot see them.") is true only because of R-6. | ui-designer: add the History explanation sheet mock (reached from Settings and from Result "Keep this letter"), with all four rows, before the mock set is frozen, or the lead records it as the first Phase 7 item. Optionally append the backup clause to `settings.history.on_line` so the fact is visible on Settings too. |
| F6-4 | minor | `strings.md` 2.9 `result.number_removed` "[number removed]" | New slot with no screens.md source and not used in any mock, described as "plain inline text, not a chip". Its purpose is unclear. If it renders a proxy-blanked digit run in a summary (DPIA R-22) it is acceptable; it must never stand in for the Redaction Chip inside letter text, and it must not read as "an ID number was here" when the removed run may have been a KID or account number. | product-planner / ui-designer: state the slot's purpose in strings.md or remove it. If kept for R-22, the EN should be "[long number left out]" or similar, and the slot must be confined to summary and item text. |
| F6-5 | minor (no change required) | `09b-history-list.so.html` | Rows show the letter-type label beside the sender. The header strip offers to drop it if privacy prefers dates only. The reviewer's view: the sender name already reveals the agency, so the type adds little exposure over the shoulder; keep it unless the founder prefers otherwise. | None. |
| F6-6 | minor (carry-forward) | `02-privacy-promise.so.html` `privacy.row3` | "is not used for training" is still a provider claim. It is correctly marked "[verify against provider DPA, Phase 4]" and the shortlisted route 2 cites the model vendor's no-training clause with the cloud-side sentence still "verify" (P4-8, DPIA V4). No new finding; the marker must be resolved and the Somali sentence re-checked by the founder before the copy ships (DPIA R13). | Lead: keep the marker until V4 is closed for the chosen route; then remove it in strings.md and the header strip. |
| F6-7 | minor (note) | `05b-redaction-preview.so.html` (found variant) | Only the none-found variant carries the reminder that names, addresses and amounts remain. In the found variant the chip may give the impression that everything personal was removed. screens.md specified the reminder for none-found only, so this is a design question, not a defect. | ui-designer / founder: consider showing `redact.reminder_none` (reworded without "no ID number") in both variants, or rely on the Privacy Promise row 3 and the visible text. Reviewer leans to showing it in both; Hodan reads the chip, not the Norwegian. |
| F6-8 | minor (note) | confirm sheets (not mocked) | Delete everything, Turn off history and Delete this are system alerts and are not drawn; `confirm.delete_everything.note` ("Your own screenshots, your call history and your browser history are not affected.") exists in strings.md (F5, S5). | None required; the lead may want one alert mocked so the note's length is seen at AX sizes. |

Counts: 0 blocker, 1 major (F6-1), 7 minor (three need no change).

## Things that are right and must be protected

- The Redaction Preview is a reading screen: the text is the body, the chips
  are inline, and Send sits after the text (or one tap away via "Jump to the
  Send button"). Keep Send below the text.
- The AI Disclosure Line is the first element on every result variant,
  including AX sizes and the RTL study, and opens the AI explanation sheet.
- The Deadline Banner never renders a date without its nested quote(s); the
  uncertain state has no date and no quote; Low Confidence A has no banner.
- The sender picker's provenance line replaces the quote exactly where the
  quote would be, so the user cannot mistake an allowlist number for one
  read from their letter.
- Every "Open nav.no" row carries "Your letter is not sent."
- No copy, share, export or text field exists on any screen.
- Header strips state, on every file, that the Somali is a draft pending
  founder review; no Somali is presented as approved.

## Recommendation to the lead

Pass Gate 6 on the privacy axis once F6-1 is fixed: it is a one-sentence
change to the running example in strings.md, propagated mechanically to the
letter text and quotes in eleven files, and it makes the reference mock
consistent with the pipeline the app will actually run. Without it the
founder would be shown, as the exemplar, a deadline the system is designed
never to produce from that sentence. F6-2 (reassurance timing and the
missing offline card) and F6-3 (missing History explanation sheet) should be
added to the mock set or recorded as the first items of the implementation
plan, because both concern the two sentences the app makes about data
leaving or staying on the phone. Everything else in the set is consistent
with guardrails 1 to 8 and with the Phase 3 and Phase 4 findings; the
privacy copy that remains conditional (`privacy.row3`) is correctly marked
and waits on the provider decision, not on the design.
