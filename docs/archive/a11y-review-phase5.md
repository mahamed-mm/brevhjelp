# Accessibility review — Phase 5 (design system)

Date: 2026-12-20. Reviewer: accessibility-reviewer. Input:
`design/design-system.md` (Phase 5 draft, 2026-12-20), read against
`design/screens.md` 2.7, 2.9, 2.10, 3 and `research/mobbin-large-text.md`.

Scope: Dynamic Type survival of all 26 components, the Callout text-size
floor, VoiceOver patterns, colour-independence, Increase Contrast and
Reduce Motion, touch targets, plain language in the English placeholders,
RTL readiness, and whether the primary persona (Hodan: limited Norwegian,
low literacy, low digital confidence) can get from scan to result with
little reading. Contrast arithmetic is not redone here; the lead is
recomputing every pair mechanically. Somali wording is not judged; only
length and sentence count are mentioned where they affect layout.

Counts: 1 blocker, 11 major, 17 minor.

Ranks: **blocker** = a user can be stopped from finishing scan → result;
**major** = a real barrier or a guardrail-adjacent gap for the primary
persona or for VoiceOver / AX-size users; **minor** = a spec gap, an
inconsistency or a polish item that Phase 6 should settle.

---

## 1. Findings

| Rank | Section | Element | Issue | Fix |
|---|---|---|---|---|
| **Blocker** | 6.19 | Error Card at AX sizes (Error Unreadable; Processing offline / server) | "Card grows and scrolls inside itself when taller than the screen; the buttons stay at the end." At AX5 Error Unreadable is roughly: Title 2 heading ~150 pt + three or four stacked Icon Rows at ~250–300 pt each + two buttons ~140 pt each, i.e. 1,300–1,600 pt inside a floating card over a scrim. The only actions (Scan again / Try again, Back, Close) are two screens down a *nested* scroll inside a card that gives no scroll cue. This is exactly the Mobbin "message screen with no visible action" and "long wall of large text with the action at the very end" anti-patterns combined. A low-confidence AX user sees an error and no way out. | At AX1 and above, present the Error Card as a full-height system sheet (grabber, system scroll behaviour, no scrim card), content scrolling as an ordinary page, buttons at the end as the rule requires. Keep VoiceOver focus on the heading. Below AX1 the floating card is fine. Phase 6 must mock Error Unreadable (four-tip variant) at AX5. |
| Major | 3.1 | Callout: `link.note`, `result.saved_on`, History row dates, "{n} of {total}" | The "metadata the screen works without" test fails for three of the five uses. `link.note` ("Your letter is not sent") is the privacy reassurance that decides whether a fearful user taps a link that leaves the app. `result.saved_on` is the only cue that a reopened result is old, so its deadline may already have passed. History row dates (`history.row.letter_date`, `history.row.saved`) are the only way to tell two NAV vedtak apart. All three are information Hodan needs. `about.version` is genuinely support-only. The "{n} of {total}" thumbnail part is not in 6.21's anatomy at all (see the Thumbnail row). | Move `link.note`, `result.saved_on` and both History row date strings to Body `text-secondary`. Keep Callout for `about.version` only, or drop the style entirely (Callout is 1 pt smaller than Body; a type system with no exception is easier to defend than one with one). Update 6.7 (History card: "type and dates Callout") and 6.17 accordingly. **Verdict: Callout is not acceptable for `link.note`, `result.saved_on` or History dates; acceptable for `about.version`.** |
| Major | 6.21, 4.3, 3.1 | Thumbnail Strip labels at xxLarge / xxxLarge | Horizontal form persists "up to xxxLarge" with a Headline label under a 72 pt-wide image and an 8 pt gap. At xxxLarge Headline is ~23 pt; a Somali `page.marker` at +30–40 % is easily 90–110 pt wide and is one or two words, so it cannot wrap and overflows into the neighbour's label. Page labels are how the user matches screen to paper; unreadable labels defeat the component. Also inconsistent: 6.21 says 72 × 96 image, 4.3 says 96 × 72; 3.1 lists a Callout "{n} of {total}" part that 6.21 never renders. | Add the same measured breakpoint rule as 6.12: the strip switches to the vertical list at AX1 *and at any size at which the longest page label is wider than its thumbnail*. In the horizontal form the cell width is max(72, label width) and labels may wrap to two lines. Fix the dimensions to one value (72 wide × 96 tall for a portrait page). Either drop the "{n} of {total}" Callout from 3.1 or add it to the anatomy in Headline/Body; the visible label and `page.a11y.thumb` should then agree. |
| Major | 6.23 | Settings Row, History on-state ("Turn off" Quiet Link in place of the chevron) | A Quiet Link (44 pt hit area) sits inside a 56 pt row that is itself "one element with the value read last". Three problems: nested tap targets in a row the whole of which looks tappable; VoiceOver gets one element with two actions and no way to reach "Turn off"; at AX5 a Body "Turn off" (53 pt, Somali length) cannot share a line with the Headline label and the spec only says where the *value* goes, not the link. | Take "Turn off" out of the row. Render it as a full-width Secondary Button, destructive variant, `trash` symbol plus a label that says what happens (English placeholder "Turn off and delete saved letters"; Somali to the founder), directly beneath the row's explanatory line. State whether the on-state row itself is tappable (suggest: opens the History explanation sheet so the user can reread the promise). VoiceOver: row element, then the button as its own element with the destructive trait. |
| Major | 6.13 | Redaction Chip wrap rule at AX sizes | "It never splits the label across lines (P5-3)" is ambiguous. If it means the label never wraps *inside* the chip, then at AX5 a Headline (53 pt) Somali label of 15–20 characters is 400–550 pt wide against a ~280 pt panel: the chip cannot fit even on its own line and will clip or overflow. The chip is the user-visible proof of G1 redaction; it must never be cut. | Specify: the chip never exceeds the panel's content width; when wider, the *label wraps inside the chip* (two or three lines at AX sizes); the chip as a whole still moves to its own line rather than splitting mid-chip across paragraph lines; never truncated. Phase 6 mocks the longest approved Somali `redact.chip` at AX5 inside the Original Text Panel. |
| Major | 6.13, 6.14 | Redaction Chip as "its own element" in VoiceOver | Making each chip a separate focus stop cuts the Norwegian paragraph into "text before chip", "chip", "text after chip" (five stops with two chips in a sentence). On Redaction Preview, the consent moment, a VoiceOver user cannot follow the sentence. It is also inconsistent with the Confidence Badge ("never its own focus stop") and with the Deadline Banner, which already proves the better technique: one element, language switched per range. | One VoiceOver element per paragraph of letter text. The chip is an attributed range inside it carrying the UI language attribute, so the voice switches to read "ID number removed" and back to `nb` without a focus stop. Keep the visible chip exactly as specified (shape, border, word). Update screens.md 2.7's "its own element" to "its own language range". |
| Major | 6.12 | Language Switcher: no group name; stacked form cost at AX | Segmented form: VoiceOver hears "Soomaali, selected, 1 of 3", "Norsk, 2 of 3", "English, 3 of 3" with nothing saying what the group changes; a user may take it for the UI language. Stacked form at AX1+: header line plus three Option Rows at AX5 is ~450–550 pt, placed before the sender line and the explanation, so with the disclosure (~450 pt) and the pill the user scrolls two to three screens of chrome before the first sentence of the explanation. | Give the group an accessibility container label = `result.lang.header` ("Language of the explanation") in both forms, so VoiceOver reads it on entering the group. At AX1 and above, render one Settings-style row "Language of the explanation: Soomaali ›" (Headline label, Body value beneath, 56 pt) that opens a sheet of three Option Rows; the explanation then starts within one screen at AX5. Below AX1 keep the segments, with a 1 pt `border-strong` separator between segments so adjacent targets have a visible edge. |
| Major | 6.10, screens.md 2.9 | Confidence Badge on the sender-and-type line | 6.10 says the badge "wraps as a whole onto its own line beneath the row's value", but the sender-and-type line is one sentence ("From NAV. This is a decision (vedtak).") that can carry *two* badges (`sender` and `letter_type` both in `uncertain_fields`). A badge beneath a sentence does not say which half to check; two identical "Check this" badges beneath one sentence say nothing. VoiceOver "badge last" then reads two "Check this" with no referent. | When `sender` or `letter_type` is in `uncertain_fields`, render the line in the Card read-back state instead (two label-above-value rows: "From: NAV [Check this]" / "Type: a decision (vedtak)"), each row one VoiceOver element with its badge last. The single-sentence form is used only when neither is uncertain. |
| Major | 6.18, 6.2, screens.md 2.8 | Processing: Stop as the only control | Stop is the only visible control, outlined with plum text, and plum means "tap this". For Hodan, the one plum thing on a screen that is otherwise waiting reads as "continue". Tapping it cancels, returns her to Redaction Preview and announces "Nothing was saved"; recoverable, but a confidence-breaking wrong turn. Also: screens.md requires Stop ≥ 56 pt, the Secondary Button is 52; `processing.wait` fades in after 4 s with no VoiceOver announcement specified; swipe-back is blocked but no VoiceOver escape is mapped. | English placeholder for `processing.stop` becomes a sentence that says the consequence ("Stop and go back"; Somali to the founder) with `stop.circle`. Make Stop 56 pt (or raise all Secondary Buttons to 56). Announce `processing.wait` once as a polite queued announcement. Map the VoiceOver escape gesture (two-finger Z) to Stop with the existing `processing.a11y.stopped` announcement. |
| Major | 6.3, screens.md 2.7 | Redaction Preview "Jump to the Send button" as a Quiet Link | Send is deliberately at the end of the full recognised text. At AX5 one page of letter text is ~150 lines at ~64 pt line height, i.e. ten or more screens of Norwegian that Hodan cannot read, before the button; two pages double it. The only shortcut is a Quiet Link in Body under the count line: the smallest control on the screen guards the longest scroll. | Promote `redact.jump` to a Secondary Button (full width, 52–56 pt, `arrow.down.to.line` plus the text), placed directly after the two boundary Icon Rows. The screen keeps exactly one filled primary (Send). The jump also sets VoiceOver focus to the Send button so screen-reader users skip the text in one action. |
| Major | 3.4, 9, 6.8, 6.12 | Somali language attribute and VoiceOver | The system assumes "every UI string carries the UI language" and the voice switches. To my knowledge iOS ships no Somali (or Tigrinya) VoiceOver voice; `so`-tagged ranges fall back to the default voice and read Somali with the phonetics of another language. This is a platform limit, not a design error, but it shapes two decisions: the Deadline Banner's so/nb/so/nb single element, and any later read-aloud (summary_so) cannot be done with on-device speech. | Keep the `so` attribute on every Somali range (correct for the future and harmless now); never re-tag Somali as `nb` or `en` to get a voice. ios-architect confirms on device which voice iOS uses for `so` ranges and whether the fallback follows the phone language. Record the limit in the DPIA/DS as a known gap, and see founder question Q-A1 on read-aloud. |
| Major | 5, 6.1 | Forward-moving primaries have no consistent symbol | The low-literacy path is Scan a letter → (system dialog and scanner) → Multi-page prompt Done → Text Review "Yes, this is right" → Redaction Preview "Send for explanation" → Result "Done". Of these, only Scan (`doc.viewfinder`) and Yes (`checkmark.circle`) have a symbol; Done and Send have none. The one thing a non-reader can learn is "the big plum button with the tick moves me on". | Add to section 5 a rule: every confirm/continue primary carries `checkmark.circle`; every Send primary carries `paperplane` (the same symbol as the "Is sent" boundary row, so the icon the user just saw is the icon on the button); every scan primary carries `doc.viewfinder`. Three symbols cover the whole path. Secondary "No / Back / Not now" buttons keep `chevron.backward` or `arrow.counterclockwise` so the backwards option also looks backwards. |
| Minor | 3.1 | AX5 size for Title 3 | Listed as 47 pt; Apple's Dynamic Type table gives 44 pt for Title 3 at AX5, while Headline and Body are 53. At AX5 card headers ("Deadline", "Contact NAV", "The explanation (made by AI)") become *smaller* than the body text beneath them; weight alone carries the hierarchy. | Correct the table. Mock a Result card at AX5 and accept the inversion knowingly, or set `deadline.label` and card headers in Title 2 (50 pt at AX5, 22 pt at default). |
| Minor | 6.5 | Icon Row, numbered variant at AX3+ | At AX3 the circle moves above the text; the spec does not say where the step number goes. | Put "Step {n}" (Headline, `text-secondary`) on the same line as the circle, leading, so the number and the circle form one line above the sentence. VoiceOver prefix unchanged. |
| Minor | 6.11 | AI Disclosure Line symbol at AX sizes; focus on arrival | `sparkles` at Body weight leading takes ~53 pt of a ~300 pt line at AX5, leaving ~10 characters per line for a three-sentence string; only the chevron is specified to move. The spec says the line is the first element but not that focus is posted to it on arrival after the push from Processing. | Symbol moves above the text at AX3 and above (as the Primary Button symbol does); chevron below as specified. On Result appearance post a screen-changed notification targeting the disclosure line, except on the first result ever, when the AI sheet takes focus. |
| Minor | 6.12 | Language Switcher focus move and selected cue | Changing the selection moves VoiceOver focus to the explanation header, taking the user away from the control they just used. Selected segment differs from unselected by fill only (large luminance difference, so not colour-only, but weaker than the Option Row's three cues). | Post an announcement instead ("Explanation in Norsk") and leave focus on the switcher. Add a leading `checkmark` in the selected segment so the segmented form has the same mark as the stacked form. |
| Minor | 6.8, 5 | Deadline Banner uncertain symbol; date read-out | Uncertain state uses `calendar.badge.exclamationmark` (needs verify, tiny badge at Title 3). The Confidence Badge already means "check this" with `exclamationmark.circle`; two different "check" symbols is one more thing to learn. The date in the Somali UI is numeric ("23.01.2027") and will be read as digits and points. | Use `exclamationmark.circle` in the uncertain banner header. Give the date an accessibility label in the UI locale's spelled-out form (system date formatter, long style) so it is read as a date, not as punctuation. |
| Minor | 6.8, screens.md 2.9 | `deadline.anchor_label` "Counted from the letter date:" | A computation phrase on a second Norwegian quote, inside a banner the persona reads mainly for the big date. Two abstract ideas in one label ("counted", "from the letter date"). | English placeholder "The letter's date:" (the founder decides Somali). Explain the counting in `aisheet.row4` or a sentence in the AI explanation sheet instead of in the banner. |
| Minor | 6.10 | Badge read order on "what the letter says" items | Element order is item text (so) → quote label (so) → quote (nb) → "Check this" (so). The warning lands after a Norwegian sentence the listener may not understand, far from the claim it qualifies. Visually the badge sits next to the item text. | For items, read "Check this" immediately after the claim and before the quote; keep "badge last" for single-value rows (Text Review). product-planner to update screens.md 2.9 if accepted. |
| Minor | 6.10, 6.13 | Badges and chips look tappable | Radius 8, 1 pt border, bold word: the same visual recipe as a small button, but "No pressed state: not a control". Hodan may tap "Check this" expecting help and get nothing. | Either drop the border on the Confidence Badge (fill + symbol + word still identify it) or let a tap on "Check this" scroll to and briefly outline the quote beneath. Founder question Q-A3. |
| Minor | 6.18, 7 | Reduce Motion progress bar | A static bar filled 50 % looks like a determinate progress bar stuck at half, which is the stall feeling the component exists to avoid. | Under Reduce Motion use very slow, non-bouncing movement (a single segment crossing in ~4 s with no easing overshoot), or remove the bar and keep the sentence plus the progress-indicator trait. |
| Minor | 6.25 | Privacy Cover and VoiceOver | "Hidden from VoiceOver except when the app is in the foreground with the cover briefly visible, in which case the name is a static text element." That exception lets stale focus land on an element that disappears a frame later. | Hide the cover from VoiceOver at all times (`accessibilityElementsHidden`, not modal). It exists for the system snapshot, not for the user; nothing is lost. Keep "no focus change is posted". |
| Minor | 6.19 | "Never 'you'" rule | Contradicts `processing.error.offline` ("Your letter has not left your phone. Try again when you are connected."), which is good copy. | Reword the rule to "never blame the user ('you moved the phone', 'you must')". |
| Minor | 6.11, 6.7, 9 | Plain-language placeholders (English only) | `result.disclosure` "Check it against the letter text below" uses an idiomatic "against"; `aisheet.row4` already says "Compare … with". `result.summary_label` "The explanation (made by AI)" relies on parentheses, a literacy barrier (the sender-line parentheses are justified; this one is not). "History" (Settings) vs "Saved letters" (Camera Primer, title) are two names for one thing (F-4). | "Compare it with the letter text below." / "Explanation, made by AI" / one name everywhere ("Saved letters"). Somali equivalents are the founder's. |
| Minor | 6.2 | Secondary Button destructive variant | Symbol is optional in the anatomy; a red outlined word is weaker than the Settings Row's word + `trash`. | Make the `trash` symbol mandatory in the destructive variant. |
| Minor | 6.24 | Understanding Prompt side-by-side form | Gap between the three buttons is unspecified; the VoiceOver order lists heading, buttons, skip but not that the three form a group. | 12 pt gaps (the stacked-button token). Group the three as a container labelled with `feedback.question`. |
| Minor | 5, 3.4 | RTL symbol and digit rules | Mirroring is stated for chevrons/arrows and "objects do not mirror", but `checkmark`, `xmark`, `arrow.counterclockwise`, `doc.text`, `doc.text.magnifyingglass`, `text.quote` are not classified; SF Symbols mirrors some of these automatically. An Arabic UI may render Eastern Arabic digits in UI-formatted dates and phone numbers, so the number on screen would not match the Western digits on the paper. The Source Quote rule sits on the UI-leading (right) side while Norwegian is left-aligned inside the block; this is defensible but should be seen before it is kept. | List per symbol in section 5 whether it mirrors (ios-architect verifies). Force Latin digits (`numberingSystem = latn`) on phone numbers and all quoted dates in every UI language; UI-only dates may follow locale. Phase 6 includes one RTL mock of the Deadline Banner with both quotes. |
| Minor | 6.20 | Blur Banner at AX3+ | "May take a third of the viewfinder" is optimistic: a Somali Body sentence at 53 pt is four or five lines plus padding, closer to half, covering the page the user is framing. | If the live banner survives P5-1, show symbol plus a short slot at AX3+ (new string for the Somali list) or accept the post-capture Error Unreadable fallback at AX sizes. Mock both as 6.20 already says. |
| Minor | 6.3, screens.md 2.3 | Camera Primer top bar at AX5 | Title 1 app name (56 pt) plus two stacked Body links (53 pt, possibly two lines each) is 250–300 pt before the heading. VoiceOver order already puts the links after the primary. | At AX3 and above move the links visually below the primary and secondary as well, matching the VoiceOver order, so the heading and Scan a letter are on the first screen. |
| Minor | 3.2, 3.3 | Word-level overflow at AX5 | ~10 characters per line at AX5 inside a card. Any single word longer than that is broken by character by the system (no Somali hyphenation dictionary). Not truncation, but it can make a label unreadable. | Phase 6 tests the ten longest approved Somali strings at AX5 (buttons, chip, badge, page marker, endonyms) and reports any character-broken word to the founder for a shorter form. |
| Minor | 6.16 | Contact Block with "Check this" | Badge "sits above the button"; VoiceOver order given as header, button, quote. The badge's place in the read order is unspecified. | Read order: header, "Check this", button, quote; one container, button the actionable child. |

---

## 2. What works well (keep these)

- **Type floor and no truncation.** Dynamic Type styles only, no
  `minimumScaleFactor`, no line limits, "if a mockup shows an ellipsis the
  mockup is wrong", AI Disclosure Line in Body never Footnote. This is the
  single most important rule for the persona; do not let Phase 6 or the
  build soften it.
- **One primary per screen, stacked full-width buttons, 12 pt gaps,
  primary at the end of the scroll with bottom inset.** Matches the Mobbin
  evidence and survives AX5 by construction.
- **Every state has three cues.** Deadline Banner (fill, icon, sentence),
  Confidence Badge (fill, symbol, word), Option Row (fill, ring, mark),
  destructive (red, `trash`, the word Delete). No colour-only state
  anywhere.
- **Deadline Banner as one VoiceOver element with per-range language**,
  date first, quote(s) after, never without the quote. The right grouping
  for G3; keep it and reuse the technique for the Redaction Chip.
- **Confidence Badge "never its own focus stop", read as part of its row.**
- **Icon Row, Empty State, Large Sentence Heading hide the decorative
  symbol before any text moves**; the Icon Row circle caps at 56 pt.
- **Measured breakpoint on the Language Switcher** ("also at any size at
  which the longest endonym would wrap") instead of a fixed size class.
  Extend it to the Thumbnail Strip and Understanding Prompt (the latter
  already has it).
- **Custom three-button switcher instead of the 13 pt system segmented
  control.** Correct call.
- **Increase Contrast rule 2.6.7** (border → border-strong, secondary →
  primary text, 1 pt edge on tint fills, outline on Quiet Links with
  Button Shapes) and **Smart Invert exemption on the page photo only**.
- **Reduce Motion coverage** in 6.18 and section 7, no celebratory motion,
  no toasts, no auto-dismiss, no timers.
- **Letter text vs app text** carried by the label "From the letter:", the
  3 pt rule and real «» marks, not by the paper tint. Those three must stay
  mandatory in every quote variant, including compact.
- **Contact Block**: number grouped as printed, monospaced digits, read in
  pairs, source quote beneath, no disabled button when there is no number.
- **Settings Row destructive by word and symbol; no toggle for History**
  ("a row that explains before it turns on").
- **Privacy Cover with no transition and no blurred snapshot.**
- **Confirm Sheet as a system alert with the verb in the button.**
- **Touch targets**: 56 pt primaries and Call, 56 pt rows, 44 pt Quiet Link
  hit area even when the text is small, 44 × 44 Close with the word.
- **Leading/trailing throughout, `.forward` / `.backward` symbol variants,
  isolated LTR runs for quotes, digits and the type word in parentheses,
  and layout direction injected by the app**, so later Arabic needs no
  component changes.

---

## 3. Low-literacy walk-through (scan → result)

With the major fixes above applied, the path a non-reader can follow by
symbol and position is: plum button with camera icon → system dialog whose
button word was shown in a chip → system scanner → plum button with tick
(Multi-page Done) → plum button with tick ("Yes, this is right"; the card
above shows "NAV" and a date she can match to the paper) → outlined button
with down-arrow (jump) → plum button with paper plane (Send) → calm bar and
one outlined button that says it goes back → Result, where the calendar
icon with a big date and the phone icon with a number are the two anchors.
Reading is needed for: the disclosure (unavoidable, G7), the explanation
itself, and any "Check this" badge. That is where audio would help.

**Where a read-aloud affordance would go if the founder approves it (not
designed, reserved only).** One control, not a media bar: a Secondary
Button or Quiet Link "Listen" (`speaker.wave.2` plus the word) directly
beneath the explanation card header, reading `summary_*` in the switcher's
language with sentence-by-sentence highlight in `primary-tint` (the Mobbin
read-along pattern). A second "Listen" in the "What the letter says" card
header. Never on the quotes (Norwegian audio does not help the persona) and
never auto-playing. Phase 6 should leave a one-row slot under both card
headers so adding it later does not reflow the screen. Constraint: iOS has
no Somali system voice, so this needs a Somali TTS or recorded audio, and
any server-side TTS is a new data flow for the DPIA.

---

## 4. Questions for the founder

- **Q-A1. Read-aloud of the Somali explanation.** Would hearing the
  explanation help the readers you know more than reading it? If yes, the
  on-device route is closed (no Somali voice in iOS); the choices are a
  third-party Somali TTS on device (if one exists and can be bundled),
  server-side TTS (the summary would leave the phone a second time; a
  DPIA addition), or no audio in MVP with the slot reserved. Which do you
  want explored in Phase 6?
- **Q-A2. VoiceOver in Somali.** Blind or low-vision Somali speakers using
  VoiceOver will hear Somali text read by a non-Somali voice. Do you know
  of users in this situation, and is it acceptable to ship with the limit
  documented, or should the Norwegian-easy summary be offered to VoiceOver
  users as the spoken default?
- **Q-A3. "Check this" badge that does nothing when tapped.** Options: drop
  its border so it looks less like a button, or make a tap scroll to the
  quote beneath. Preference?
- **Q-A4. Stop on Processing.** Should the English placeholder become a
  sentence ("Stop and go back") so a wrong tap is less likely? The Somali
  form is yours.
- **Q-A5. Second quote label in the Deadline Banner.** "Counted from the
  letter date:" or the simpler "The letter's date:"? Length matters at
  AX5 (three to four lines either way in Somali).

---

## Notes for other agents

- **ui-designer:** the blocker (6.19) and the Callout verdict (3.1) are the
  two changes that touch many places; the rest are local to one component.
  The Title 3 AX5 value in 3.1 should be 44, not 47.
- **ios-architect:** confirm on device which voice VoiceOver uses for
  `so`-tagged ranges; per-symbol RTL mirroring for the six symbols named
  in the RTL row; Latin-digit forcing for phone numbers and quoted dates;
  VoiceOver escape mapped to Stop on Processing.
- **product-planner:** three screens.md changes proposed: Redaction Chip
  "own element" → "own language range" (2.7); sender-and-type line splits
  into read-back rows when uncertain (2.9); item badge read before the
  quote (2.9). New English placeholder candidates for the Somali list:
  `processing.stop`, `deadline.anchor_label`, `settings.history.turn_off`
  (as a button), `result.summary_label`, optional short Blur Banner slot.
- **privacy-reviewer:** the read-aloud question Q-A1 may introduce a new
  data flow if answered with server-side TTS; nothing else here changes
  data handling.
