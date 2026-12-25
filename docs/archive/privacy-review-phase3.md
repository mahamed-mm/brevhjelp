PASS: No guardrail is broken in `docs/prd.md`, `docs/user-flows.md` or `design/screens.md`; the single network step is where the flows and screens say it is, the payload is as stated, every result variant carries disclosure, original text and a deadline only with its quote, and the three major findings (F1, F2, F4, two of which recur as copy in screens.md) must be fixed before the artifacts are treated as true.

# Privacy review — Phase 3 (product and flows)

Reviewer: privacy-reviewer. Date: 2026-12-20.
Artifacts reviewed: `docs/prd.md`, `docs/user-flows.md`, `docs/decisions.md`
(Phase 3 rows), and, in the addendum at the end, `design/screens.md`
(reviewed after the main findings were written; the main findings were
not re-opened).
Companion: `docs/dpia-draft.md` (R-n requirement IDs and section-10 legal
questions referenced below).

**Phase 4 note (2026-12-20):** F7 is closed. `docs/ai-pipeline.md` 3.1
removes `ui_language` from the request and pins the `Accept-Language` and
`User-Agent` headers; DPIA R-8 and risk R14 are closed accordingly. See
`docs/archive/privacy-review-phase4.md`.

## Checks performed

| Check | Result |
|---|---|
| No network step before the user confirms Redaction Preview | Confirmed. Flows 1, 4, 5, 6, 7 state "no network"; Flow 2 has one ⇢ network at Processing, reached only from "Send for explanation"; the ⇢ marker table's closing check agrees. Text Review's photo-beside-text view is memory only. |
| Processing payload is exactly redacted text, page count, UI language | Confirmed in Flow 2 step 7 and the marker table. **But** PRD risk 15 plans "device attestation" at the proxy, which adds a per-install token the marker table says does not exist (finding F1). Transport metadata (IP address) is also absent from both documents (F3). |
| History never stores the photo; scope of "Delete all data" | Confirmed (PRD 18, A12; Flow 6 step 2 and marker table). "Delete all data" covers saved letters, counters, settings, promise-seen flag; it must also cover iOS caches and side files (F5; DPIA R-20). The "stays on this phone only" promise needs backup exclusion to be true (F4). |
| Counters (A13) stay on device; no wording drifting toward content analytics | Confirmed. PRD section 6 excludes text, summaries, sender names, dates and amounts. Two definitions count `letter_type` and the language-switch target; both are enums, acceptable on device. Minor wording hardening in F6. |
| Sender-picker fallback (A14) sends nothing | Confirmed. Flow 4 step 4: link and number come from the built-in allowlist, "never from the AI"; the only network is Safari on the user's tap; "No letter data leaves the device in this flow." |
| Every Result variant shows original text, AI disclosure, deadline only with source quote | Confirmed for Result, Result Low Confidence A, Low Confidence B (no date shown, amber "could not find"), medium-confidence Result, and the saved copy in Flow 6 step 6. Client-side verbatim guard in PRD 14 and Flow 2 step 8. One labelling risk on Text Review (F8). |
| No link outside the allowlist | No URLs appear in either document (grep confirmed). Flow 2 step 8 drops non-allowlisted `official_link`. Two non-letter links exist: "Privacy policy" (Privacy Promise, Settings) and "Support the app" (App Store or payment provider); neither is generated and neither carries letter data. Recommendation in F10. |
| No real personal data in examples | Confirmed. Personas use single first names, no surnames, no addresses. No 11-digit or 6+5-digit sequences anywhere in docs/ (grep). Letter sentences are generic. Rule for future examples in F12. |
| Copy implying an official service | None found. "Made by [founder / company to confirm]" is present. An explicit "not a public office" line is recommended (F11). |

## Findings

Severity: **blocker** = guardrail broken, phase cannot pass; **major** = the
artifact makes a claim that will be false unless something changes, or a
guardrail depends on an unstated requirement; **minor** = wording or
precision.

| # | Severity | Artifact | Issue | Required change |
|---|---|---|---|---|
| F1 | major | `docs/prd.md` risk 15; `docs/user-flows.md` marker table, Flow 2 step 7 | PRD risk 15 mitigation is "Device attestation and rate limiting at the proxy". App Attest sends a per-install token with every request. The flows say the payload is "Redacted recognised text, page count, UI language. Nothing else. No device ID, no photo, no name." Both cannot be true. | product-planner: either (a) change risk 15 mitigation to "rate limiting at the proxy; device attestation only if abuse is observed, and only after the ⇢ marker table and Privacy Promise are updated", or (b) add the attestation token to the marker table and to PRD feature 11 now. Reviewer prefers (a): start with the lightest control (DPIA R8, legal question 8). |
| F2 | major | `docs/user-flows.md` Flow 1 step 2 (Privacy Promise row 3); `docs/prd.md` feature 2 | "Nothing is stored, nothing is used for training" is a claim about a provider not yet chosen. Many providers retain request content for abuse monitoring (often 30 days) unless zero retention is contracted. If so, the copy is false at ship time (DPIA risk R13). | product-planner: mark the row "[verify against provider DPA, Phase 4]" and reword to what we control: "We do not store your letter. The text is sent only to explain it and is not used for training." Phase 4 provider comparison must cite retention (DPIA V5) before the final wording is set. |
| F3 | minor | `docs/user-flows.md` marker table (Processing row) | The payload description omits transport metadata. The proxy necessarily sees the device's IP address, which is personal data (founder/legal to confirm). "No device ID" reads as if nothing about the device reaches us. | product-planner: add a sentence: "The proxy sees the phone's internet address, as any website does; it is not stored with the letter and is kept only in short-lived operational logs (DPIA R-3)." Reflect the same in the privacy policy, not in the Privacy Promise screen. |
| F4 | major | `docs/user-flows.md` Flow 6 step 2 ("Saved letters stay on this phone only"); `docs/prd.md` feature 18, non-goal 5 | Default iOS behaviour includes the app container in iCloud and Finder backups, so saved letters would exist in the user's iCloud account. The promise is false unless the store is excluded from backup. Also, with history off, `URLSession`'s default `URLCache` can write the JSON response to disk (DPIA R9, R10). | product-planner: add to PRD feature 18: "Stored with iOS Data Protection Complete, excluded from iCloud/Finder backup, not indexed, no share sheet. Network responses are never cached on disk." ios-architect (Phase 4) implements DPIA R-6, R-10, R-11, R-12. Flow 6 explanation sheet: add "Not included in iCloud backup. A new phone starts empty." |
| F5 | minor | `docs/user-flows.md` Flow 6 step 7 | "Delete all data" lists saved letters, counters, settings, promise-seen flag. Incomplete for a true reset. | product-planner: reference the DPIA R-20 list (history store and side files, all UserDefaults including understanding-question state, URLCache, tmp/ and Caches/, attestation key reference if any). Confirm sheet gets one line on what it cannot delete (user's own screenshots, Safari history, call log). |
| F6 | minor | `docs/prd.md` section 6 (Partial-result rate, Result language switch); A13 | Counting `letter_type` and switch target is fine on device. If Q17 ever allows sending counts, per-event timestamps would let the proxy join a count to a request. | product-planner: add to the section 6 rules: "Counters are stored as totals, never as timestamped events" (DPIA R-13). Add to Q17: "and if sent, only as totals over a period, never per session." |
| F7 | minor | `docs/user-flows.md` Flow 2 step 7; `docs/prd.md` feature 11 | UI language is sent, yet all three summaries always return (Flow 7b), so the code is not obviously needed. A language code plus a UDI letter is a stronger ethnicity-adjacent signal than either alone (DPIA R14). | ai-pipeline-designer (Phase 4): justify the code (for example `what_to_do[]` localisation or output ordering) or remove it from the payload (DPIA R-8). product-planner: mark it "(Phase 4 to justify)" in the marker table. **Closed in Phase 4: removed.** |
| F8 | minor | `docs/user-flows.md` Flow 2 step 4 | Text Review reads back a "Deadline sentence, if a date-bearing sentence is found by on-device pattern matching". If the screen labels it "Deadline", the user sees a deadline before any guard has run, and a wrong pattern match becomes "the deadline" in the user's mind. Guardrail 3 is about shown deadlines; this is at the edge. | product-planner / ui-designer: label the row "Sentence with a date" (SO/NB to follow), never "Deadline", and show the sentence only, never a computed date, on Text Review. (Addendum: screens.md 2.6 already does this.) |
| F9 | minor | `docs/user-flows.md` Flow 2 step 7 (timeout copy, Stop) | "No connection: Your letter has not left your phone" is true only when the request never started. On timeout the text may already have reached the provider; "We couldn't reach the service. Nothing was saved." is acceptable, but Stop must not be described anywhere as preventing the send. | product-planner: keep the two states distinct as written; add a note for ui-designer that Stop copy must not say "not sent". No wording claims the text was recalled; this is a guard against drift. |
| F10 | minor | `docs/user-flows.md` Flow 1 step 2, marker table ("Support the app"); `docs/prd.md` features 2, 17, 22 | The "Privacy policy" link and "Support the app" are the only links not on the official allowlist. Neither carries letter data. A web-hosted policy requires network and Safari for a user who may not manage either; a third-party payment provider would be a new processor that identifies the user. | product-planner: state that the privacy policy is shown in-app as text (Somali, NB, EN), with a web copy optional; prefer App Store IAP or nothing for Support (DPIA section 2, legal question 15). |
| F11 | minor | `docs/user-flows.md` Flow 1 step 2; `docs/prd.md` feature 2, risk 7 | "Made by [founder / company to confirm]" is present, but nothing says in plain words that the app is not from a public office. Risk 7 (look-alike) and R12 in the DPIA would be better covered by one explicit line. | product-planner: add to the Privacy Promise footer: "Brevhjelp is not NAV, Skatteetaten, UDI or any public office." (SO/NB to follow; founder to judge length against Hodan's reading load, possibly placing it in Settings → About instead.) (Addendum: screens.md puts it in Settings → About; founder question F-7.) |
| F12 | minor | both documents (rule for later phases) | No real-looking personal data found. No rule yet for future examples with ID numbers (Phase 4 evals, Phase 6 mockups will need them). | lead: record in `docs/decisions.md`: example ID numbers in any artifact are shown only as the marker "[ID number removed]", or as a number that fails the mod-11 checksum and is labelled "invalid test number". Names in examples are single first names or clearly invented. |
| F13 | minor | `docs/prd.md` A14, Q18; `docs/user-flows.md` Flow 4 step 4 | The sender picker is privacy-clean (nothing sent). One point to note: the picker's "my kommune" entry cannot resolve to a link without knowing the kommune, which is location data if ever stored. | product-planner: state that the kommune choice, if added later, is not stored and is not sent anywhere; in MVP "my kommune" shows the generic sentence only. |
| F14 | minor | `docs/prd.md` risk 12, Q19; `docs/user-flows.md` Flow 1 step 2 | Third-party letters: the persona Yusuf is a helper who scans his mother's letters. This is a foreseen use, yet the Privacy Promise may say "your own letters". The two should agree once the founder answers Q19. | product-planner: no change now; mark Privacy Promise footer wording "(pending Q19)". DPIA legal question 6 carries the reviewer's recommendation. |
| F15 | minor | `docs/prd.md` feature 11, risk 6; `docs/user-flows.md` Flow 2 step 7 | "EU-region" throughout. Norway is EEA, not EU; a Norwegian host or provider should qualify. | lead: confirm with the founder (DPIA legal question 17) and, if agreed, write "EU/EEA" from Phase 4 onward, including in CLAUDE.md guardrail 2. |

Counts: 0 blocker, 3 major (F1, F2, F4), 12 minor.

## Things that are right and must be protected

Noted so later phases do not loosen them:

- Redaction Preview always shown, even with zero ID numbers found
  (decision 2026-12-20). This is the only point where the user sees the
  data that leaves. Keep it mandatory; do not add a "don't show again".
- The proxy hides the user's IP from the provider and holds no account. The
  provider cannot link two letters to one person. DPIA R-1 and R-9 keep it
  that way.
- History list shows no summary text (Flow 6 step 5). Keep it.
- No copy, no share, no export, no chat input. Each of these would be a new
  channel for letter content.
- Turning history off deletes everything saved. No "keep but stop saving"
  state.
- "What the letter asks" is restatement only. The advice boundary is also a
  privacy boundary: advice invites the user to send more context.

## Open legal questions

All are listed and numbered in `docs/dpia-draft.md` section 10. The ones
that affect Phase 3 artifacts directly:

- DPIA Q1 (controller identity) fills the "[founder / company to confirm]"
  placeholder in the Privacy Promise, Settings and policy.
- DPIA Q2 and Q3 (art. 6 basis; art. 9 explicit consent) decide whether
  Redaction Preview needs one extra consent sentence. This changes a
  screen, so it is better answered before Phase 6.
- DPIA Q6 (third-party letters, PRD Q19) decides the Privacy Promise footer.
- DPIA Q8 (device attestation) decides finding F1.
- DPIA Q10 (privacy policy in Somali, in-app) decides finding F10.
- DPIA Q13 (counters, PRD Q17) decides whether section 6 of the PRD stays
  device-only.
- DPIA Q16 (App Store privacy label) depends on F1 and F3.
- DPIA Q17 ("EU" versus "EU/EEA") decides finding F15.

## Recommendation to the lead

Pass Gate 3 on the privacy axis, conditional on three edits to the PRD and
flows that product-planner can make in one pass: reconcile the device
attestation plan with the "no device ID" payload claim (F1), make the
Privacy Promise storage sentence conditional on Phase 4 provider
verification (F2), and add the backup-exclusion, data-protection and
no-disk-cache requirements to feature 18 so that "stays on this phone only"
is a requirement rather than a hope (F4). None of these changes the flows'
shape; they make the documents true. `design/screens.md` is reviewed in the
addendum below; it carries F2 and F4 into copy slots and otherwise passes.
Carry DPIA section 10 to the founder as the Phase 3 legal question list;
questions 1, 2, 3, 6 and 8 should be answered before Phase 6 because they
change copy on screens.

---

## Addendum: design/screens.md review

Reviewed 2026-12-20, after the main findings above, against guardrails 1
to 8 and the checklist in the privacy-reviewer agent definition.
`docs/prd.md` and `docs/user-flows.md` were not re-reviewed here because
product-planner is applying F1 to F15 to them concurrently.

Verdict unchanged: **PASS**. No guardrail is broken in screens.md. Two of
the main-review majors (F2 and F4) recur as copy slots and are listed again
below with the slot names so ui-designer can fix them in place.

### Addendum checks

| Check requested | Result |
|---|---|
| Every Result variant has AI Disclosure Line, Original Text Panel, and Deadline Banner only with Source Quote Block | **Confirmed.** 2.9 Result: disclosure is block 1 ("first element read"), Original Text Panel as pill (block 3) and expanded (block 11), Deadline Banner and Source Quote Block are "one component; the quote cannot be removed or collapsed", not-found state has no date. 2.10 variant A: disclosure (1), pill (2), expanded (8), no deadline at all. Variant B: disclosure, pill, expanded, Deadline Banner in uncertain state with "No date. No guessed date, ever." Medium confidence: "identical layout", and "The Deadline Banner is never amber here: if the deadline passed the verbatim guard it is shown as found; if it did not, the user is on Result Low Confidence variant B." Saved copy: same shell. Component inventory (section 3) repeats the rule for the Deadline Banner. Text Review (2.6) labels the on-device match "A sentence with a date" and states "the screen does not call it a deadline", which closes F8 on the screen side. |
| Redaction Preview "stays on phone / is sent" rows are truthful given F2/F3 | **Truthful as written.** `redact.stays` "Stays on your phone: the photo." and `redact.sent` "Is sent: the text below." describe letter content correctly. Page count and UI language also travel (F7) and the proxy sees the IP address (F3), but neither is letter content and neither belongs on this screen; they belong in the privacy policy. No change. The F2 problem is on Privacy Promise `privacy.row3`, not here (S1). |
| Processing error state: Try again re-sends the identical redacted payload | **Acceptable, with four conditions** (S3). See "Answer on re-sending" below. |
| Sender-picker sheet: nothing sent, kommune choice not stored | **Nothing sent: confirmed.** 2.11: "The list is from the shipped allowlist, never from the AI"; the only exits are Phone app and browser on the user's tap; "G1: no letter data has left the device; the unreadable OCR output is discarded." The provenance line (`picker.provenance`) is correct and privacy-helpful. **Kommune: under-specified** (S4): "My kommune" has no defined contact-card behaviour and the spec does not say the picker choice is not stored. |
| History list shows no summary text; "Not included in iCloud backup" copy present; Delete flows match F5 | **No summary text: confirmed** (2.12 block 3: sender, type label, letter date, saved date, "Not sure" tag; VoiceOver label likewise). **Backup copy: absent** (S2). `hsheet.row1`, `settings.history.on_line` and `history.storage_line` all say "this phone only" with no backup statement; `history.storage_line` adds "Nobody else can see them", which is not true of anyone holding the unlocked phone. **Delete flows: partly** (S5). `settings.delete_all_line` and `confirm.delete_everything.title` name saved letters, settings and language; they omit usage counts and the F5 one-liner on what cannot be deleted. |
| Copy slots: official status, advice, provider promises | **Official status:** none implied. Camera Primer top bar is "plain text, no logo mark that could be mistaken for an agency"; `about.body` denies affiliation by name; `picker.provenance` says "Brevhjelp's list". Naming agencies in `about.body` only to deny affiliation is acceptable (S13). **Advice:** none found. `deadline.uncertain` "Check the letter or ask {sender}" and `low.subline.a` "Contact {sender} to be sure" are guardrail-5 fallbacks, not advice. `aisheet.row3` "The letter itself and the sender decide what the letter means" is good. `result.asks.label` "What the letter says" is the right frame. **Provider promises:** `privacy.row3` repeats the F2 sentence (S1); `hsheet.row1` "We cannot see them" is true; `processing.error.offline` "has not left your phone" is true only for pre-transmission failures, which the spec already separates from timeout (S3 condition 4). `settings.support_line` "pays for reading letters" can be read as people reading letters (S10). |
| Example data | **Clean.** Phone placeholder "12 34 56 78": Norwegian eight-digit subscriber numbers begin with 2 to 9, so a number beginning with 1 cannot be a real subscriber; keep this placeholder in Phase 6. Dates 12 December 2026 / 20 December 2026 / 23 January 2027 are consistent with the running example. Sender "NAV" only. No names, addresses or ID numbers anywhere; redacted numbers appear only as the chip "ID number removed", which matches the F12 rule. |

### Addendum findings

| # | Severity | Artifact (screens.md) | Issue | Required change |
|---|---|---|---|---|
| S1 | major (carries F2) | 2.2 `privacy.row3`; 4.2 cross-reference | "Nothing is stored, nothing is used for training" promises what a not-yet-chosen provider does. | ui-designer: take the F2 rewording once product-planner lands it in user-flows.md ("We do not store your letter. The text is sent only to explain it and is not used for training."), and mark the slot "[verify against provider DPA, Phase 4]" until then. 4.2 keeps its reference to rows 1 to 3. |
| S2 | major (carries F4) | 2.12 `history.storage_line`; 2.13 `settings.history.on_line`, `hsheet.row1` | "Stay on this phone only" is only true with backup exclusion (DPIA R-6), which the spec does not mention. "Nobody else can see them" is false for anyone holding the unlocked phone and over-promises. | ui-designer: add `hsheet.row4` "Saved letters are not included in your phone's backup. A new phone starts with no saved letters." (SO/NB to follow). Change `history.storage_line` to "Saved on this phone only. We cannot see them." Add to the History explanation sheet's guardrail mapping: depends on DPIA R-6, R-11, R-12 (excluded from backup, Data Protection Complete, no indexing, no share sheet). |
| S3 | minor | 2.8 Processing error state, `processing.error.retry`, `processing.error.offline` | Try again re-sends the identical payload without a second Redaction Preview. Acceptable (see answer below) but the user is not told that the same text goes again, and the offline sentence "has not left your phone" must be reserved for failures before transmission. | ui-designer: add `processing.error.retry_note` "Try again sends the same text again." (SO/NB to follow) under the Error Card sentence; note in the state variants that the offline Error Card is used only when the request failed before any bytes were sent (no connectivity, connection refused) and the server/timeout card otherwise; note that re-send uses the in-memory payload unchanged, never re-runs OCR or redaction, and is never automatic. |
| S4 | minor | 2.11 sender picker, `picker.kommune` | "My kommune" has no contact-card behaviour: there is no single kommune number, and asking which kommune would create location data. The spec does not state that the picker choice is not stored (F13). | ui-designer: specify that in MVP "My kommune" shows `picker.fallback` like "A bank or debt collector", with no number and no link; add to the sheet's guardrail mapping: "The picked sender is held only while the sheet is open; it is not stored and not sent." |
| S5 | minor | 2.13 `settings.delete_all_line`, `confirm.delete_everything.title` | Copy omits usage counts (DPIA D13) and the F5 one-liner on what a reset cannot remove. | ui-designer: `settings.delete_all_line` → "Deletes saved letters, settings, your language choice and usage counts. The app starts fresh." Add `confirm.delete_everything.note` "Your own screenshots, your call history and your browser history are not affected." (SO/NB to follow). Implementation scope is DPIA R-20. |
| S6 | minor | 1.2 and 2.2 ("Privacy policy → in-app browser") vs 2.13 ("Privacy policy / About → in-app pages"); F-3 | Inconsistent destination. A browser-hosted policy needs network and a web page the primary user may not manage; F-3 ("will the policy exist in Somali at launch?") disappears if the policy is bundled text. | ui-designer: make the privacy policy a bundled in-app page in all three languages (F10, DPIA legal question 10), same presentation as "About the AI explanation"; a web copy is optional and secondary. Update 1.2 and 2.2 to match 2.13. |
| S7 | minor | P5-6 (official links: Safari or in-app browser) | Privacy position for the decision the designer asked for: an in-app browser is acceptable only if it is `SFSafariViewController` (out-of-process, the app cannot read the page or the user's actions). A `WKWebView` would let the app observe what the user does on the official site and would make `link.note` ("Your letter is not sent") incomplete. | ui-designer / ios-architect: record "Safari or SFSafariViewController only; never WKWebView" in P5-6. Either satisfies G6; the reviewer has no preference between the two. |
| S8 | minor | 2.6 and 2.9 Full text viewer ("each page's recognised text beside that page's photo") | On a fresh Result the photo is still in memory, so showing it is within the flows. On a saved copy there is no photo (A12), and the spec does not say what the viewer shows then. | ui-designer: add a saved-copy state to the Full text viewer: text only, `fulltext.photo_a11y` not used, heading unchanged. Confirm the live-session photo is released on Done, as 1.3 rule 3 says. |
| S9 | minor | all screens from Text Review onward; section 2 "State variants" | No "backgrounded" state. iOS snapshots the foreground screen for the app switcher, so the Result or the letter text would be visible in the switcher and written to disk by the system (DPIA D14, R-14). | ui-designer: add one shared state variant, "Privacy cover", for Text Review, Full text viewer, Redaction Preview, Processing, Result, Result Low Confidence and History: a neutral view with the app name shown on `willResignActive`, removed on return. One component in section 3 ("Privacy Cover"). |
| S10 | minor | 2.13 `settings.support_line` | "Your support pays for reading letters" can be read as people reading the user's letters, which undercuts the Privacy Promise on the one screen about money. | ui-designer: "Your support pays for the computer service that explains letters, so the app stays free for everyone." (SO/NB to follow). |
| S11 | minor | 2.7 Redaction Preview, copy slots | DPIA legal question 3 may require one explicit-consent sentence for special-category content on this screen, in both variants, not only in the none-found variant where `redact.reminder_none` lives. | ui-designer: reserve a slot `redact.sensitive_note` (both variants, directly above the primary button), empty until the founder/lawyer answers legal question 3; do not write copy for it now. |
| S12 | minor | 2.9 block 12, Understanding Prompt; section 3 | "stores counts only" is right. The weekly cadence needs one "last asked" timestamp; that single value is acceptable under DPIA R-13 (aggregates only), but the spec should say it is one value, not a per-result log. | ui-designer: add "plus one last-asked date, never per letter" to the Understanding Prompt behaviour requirement. |
| S13 | minor (no change required) | 2.13 `about.body`; founder question F-7 | Naming NAV, Skatteetaten, UDI and Helfo only to deny affiliation is acceptable and is the clearest form of the F11 statement. | None. The reviewer supports F-7 (first sentence of About) and still recommends the founder consider the same one-liner on the Privacy Promise footer (F11), which is the screen every user sees. |

Addendum counts: 0 blocker, 2 major (both carried from the main review:
S1 = F2, S2 = F4), 11 minor (one requiring no change).

### Answer on re-sending from the Processing error state

Re-sending the identical redacted payload with "Try again", without a
second Redaction Preview, is acceptable under guardrail 1. The user has
seen and confirmed exactly that text; the consent (or contractual request,
pending DPIA legal question 2) covers that content, and a second
confirmation screen for the same bytes would train the user to tap through
the one screen we most want read. Four conditions, all of which ui-designer
can write into 2.8 and ios-architect must implement in Phase 4:

1. **Same bytes.** The retry sends the in-memory payload that was built when
   the user tapped "Send for explanation". It never re-runs OCR or
   redaction and never rebuilds the request from the pages. If the app
   process was terminated in between, the payload is gone and the user
   starts from the Scanner; there is no persisted draft.
2. **Same session, same screen.** Try again exists only on the Processing
   error card. Once the user taps "Back to the letter" they are on
   Redaction Preview and the normal path applies. No background or
   automatic retry, ever; each send is a user tap.
3. **Say it.** One line on the error card: "Try again sends the same text
   again." This is the only thing the user must be told; it keeps the
   Processing copy consistent with "This is what will be sent."
4. **Keep the two error sentences honest.** "Your letter has not left your
   phone" (`processing.error.offline`) is used only when the request failed
   before transmission. On timeout or server error the text may already
   have reached the provider; `processing.error.server` ("We couldn't reach
   the service. Nothing was saved.") is correct for that case and must not
   be swapped for the offline sentence. A duplicate delivery of identical
   redacted text to the provider is a marginal exposure (same content, no
   identifier) and is accepted; the proxy need not be idempotent for
   privacy reasons, only for cost.

The "Stopped. Nothing was saved." VoiceOver announcement is correct as
written: it claims nothing about whether the text had already left.

### Addendum recommendation

Pass screens.md on the privacy axis with S1 to S12 as requested changes to
ui-designer, none of which alters screen structure. S1 and S2 are the same
two majors already open against the flows and should be closed in both
documents in the same pass so the copy slots and the flows agree. S9
(privacy cover) is the only new requirement that adds a component; it is
small and should be in the Phase 5 design system from the start.
