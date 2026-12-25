# Accessibility review — Phase 6 (UI mockups)

Date: 2026-12-20. Reviewer: accessibility-reviewer. Input: the 37 HTML
files in `design/mockups/` (entry `index.html`, conventions `README.md`,
copy `strings.md`, shared CSS in `assets/`), read against
`design/design-system.md` (post-Phase-5 revision, sections 3.1, 3.3, 5.1,
5.3, 6.x, 12) and `docs/archive/a11y-review-phase5.md`.

Measurements marked **(measured)** were taken by the lead in a real
browser on macOS with SF Pro and are treated as facts. Everything else is
read from the markup and CSS. Somali wording is not judged; only length
is mentioned where it breaks a layout.

Counts: 1 blocker, 6 major, 11 minor.

Ranks: **blocker** = a user can be stopped from finishing scan → result,
or a guardrail-bearing element can be read wrongly; **major** = a real
barrier for the primary persona (Hodan: limited Norwegian, low literacy,
low digital confidence) or for VoiceOver / AX-size users, or a required
state that Gate 6 cannot be passed without seeing; **minor** = spec gap,
inconsistency or polish.

---

## 1. Phase 5 blockers and majors: status in the mocks

| Phase 5 item | Where to look | Status |
|---|---|---|
| Blocker: Error Card nested scroll at AX sizes | `ax-01-error-unreadable.so.html` | **Resolved.** Exactly one scroller (the sheet); buttons at 2032 and 2268 pt of 2726 (measured); no word breaks. The Processing error card at AX1+ is not mocked (minor 7). |
| M1 Callout → Body | `09b-history-list.so.html`, `06-result.*.html` (link note), `type.css` | **Resolved.** Callout removed from the type system; History dates and `link.note` are Body `text-secondary`. |
| M2 Thumbnail Strip breakpoint, 72 × 96 | `ax-05-thumbnail-strip.so.html`, `04b-multipage-sheet.so.html` | **Resolved.** Cell width = max(72, label); vertical list at the measured breakpoint; dimensions unified. |
| M3 Settings History on: no nested Quiet Link | `10b-settings-history-on.so.html`, `ax-06-settings-history-on.so.html` | **Resolved.** Static row, full-width destructive button with `trash`. |
| M4 Redaction Chip wrap-inside, never clipped | `ax-03-original-text-chips.so.html`, `components.css` 6.13 | **Resolved as a rule** (`max-inline-size: 100%`, label wraps inside). New issue: the lock symbol beside the label leaves ~230 pt and "Lambarka" / "aqoonsiga" break mid-word at AX5 (measured). See major 3. |
| M5 Chip as a language range, not a focus stop | all Original Text Panels | **Resolved.** One `<p>` per paragraph; chip is a `lang="so"` span inside the `nb` paragraph. |
| M6 Language Switcher: group label, row form at AX1+, separators, checkmark | `06-result.so.html`, `ax-04a`, `ax-04b` | **Resolved.** New issue: the row form keeps a leading symbol and a trailing chevron, leaving ~165 pt at AX5; "Luqadda", "sharraxaadda" and the endonym "Soomaali" break mid-word (measured). See major 3. |
| M7 Sender-and-type line as read-back rows when uncertain | none | **Not visible.** No mock shows a medium-confidence Result or a Text Review with "Check this". The amber Confidence Badge appears in none of the 37 files. See major 6. |
| M8 Stop as "Stop and go back", 56 pt, escape gesture, polite wait line | `05c-processing.so.html`, `ax-07-processing-stop.so.html` | **Resolved at default.** At AX5 the button's top is at 844 pt on a 797 pt screen (measured): the only control is below the fold. See major 2. |
| M9 Jump to Send as a Secondary Button | `05b-redaction-preview.so.html`, `ax-08-redaction-preview-jump.so.html` | **Resolved as a component.** At AX5 the Jump button's top is at 1196 pt (second screen) and Send at 6510 pt (measured): the shortcut that exists to save the scroll is itself off the first screen. See major 1. |
| M10 Somali VoiceOver voice gap documented | design-system 3.4; every Somali element carries `lang="so"` | **Resolved** (documented; nothing a mock can show). |
| M11 Forward-path symbols on every primary | every Primary Button | **Resolved**, with one inconsistency: both "Try again" buttons carry `checkmark.circle` although one re-sends and the other re-scans. See major 5. |

---

## 2. Findings

| Rank | Screen file | Element | Issue | Fix |
|---|---|---|---|---|
| **Blocker** | `ax-11-longest-somali-strings.so.html`, `ax-02-result-card-deadline.so.html`; applies to `06-result.so.html` at AX5 | Deadline Banner date `23.01.2027` (Large Title 60 pt, `.num`) and the nested quote `Dato: 12.12.2026` (Body 53 pt) | Both break **inside the digits** at AX5 in the Somali UI (measured). The frame uses `overflow-wrap: anywhere`, which is what iOS does to a word with no break opportunity, so "23.01.2027" can render as "23.01.20" / "27" and the quote as "12.12.20" / "26»". A deadline that can be read as a different date is a G3 failure, and the persona at AX5 is exactly the reader who will take the first line at face value. NB ("23. januar 2027") and EN ("23 January 2027") wrap at their spaces and are fine. | Rule for every `.num` run (dates, phone numbers, counts, amounts): no break opportunity inside a digit group, ever; break opportunities only at the run's own separators (space, dot, hyphen), and no break between the last digit and a closing guillemet (the component binds «» to the quote's first and last character). Until the founder answers D-5, the Somali numeric date may wrap only at a dot ("23.01." / "2027"), never inside a group, and the mock must show which. Preferred: a spelled Somali month (D-5), which wraps at spaces like NB and EN. Add the rule to design-system 3.2/3.5 and to `type.css` (`.num { white-space: nowrap }` plus explicit break opportunities after separators). Re-measure ax-02 and ax-11 after the change. |
| Major | `ax-08-redaction-preview-jump.so.html` (and `05b-*`) | Jump to Send Secondary Button | At AX5 the button's top is at 1196 pt, screen height 797 pt (measured). It sits after the heading, the count Icon Row and the two boundary Icon Rows, which all stack at AX3+. The control that exists so an AX5 user does not have to scroll ten screens is itself on the second screen. design-system 6.2 moved it after the boundary rows; screens.md 2.7 had it under the count line. | Place Jump directly after the count line at every size (restore the screens.md 2.7 order): heading → count line → Jump → boundary rows → Original Text Panel. Estimated top at AX5 about 530 pt, bottom about 690 pt, so it is on the first screen; the lead re-measures. The two boundary rows still precede the letter text, so a user who scrolls still reads "Stays on your phone / Is sent" before the text. Update 6.2 and section 12 item 8; the default-size mocks `05b-*` change order too so the two sizes match. |
| Major | `ax-07-processing-stop.so.html` frame 2 (and `05c-processing.so.html`) | "Stop and go back" | At AX5 the button's top is at 844 pt on a 797 pt screen (measured); at default it is at 177 pt. The only control on the screen is below the fold for the users most likely to need large text. The cause is the order: bar → reassurance → `processing.wait` → Stop, and the wait line is also the line that fades in after four seconds, so at every size the only button moves down under the user's finger when the second line appears. | Order at every size: bar → reassurance line → Stop → `processing.wait` beneath the button in `text-secondary`. Stop is then always on the first screen (estimated top about 400 to 470 pt at AX5, bottom about 630 pt) and nothing that arrives late can shift it. The wait line keeps its polite announcement. Update 6.18 anatomy and screens.md 2.8 block order; re-measure frame 2. |
| Major | `ax-02`, `ax-04a`, `ax-11`, `06-result.so.html` at AX sizes, `10-settings.so.html` at AX sizes | Every component that puts a symbol and a chevron on the same line as its text: Original Text Panel pill (~174 pt left for text at AX5), Language Switcher row (~165 pt), Source Quote label (~218 pt beside `text.quote`), Settings Row label beside the chevron (~240 pt), Redaction Chip beside `lock.fill` (~230 pt), Official Link Row label, card and banner headers beside their symbol | Measured mid-word breaks at AX5: "Qoraalka", "warqadda" (pill); "Luqadda", "sharraxaadda", "Soomaali" (switcher row); "Warqadda" (quote label, under every quote on Result); "Taariikhda", "warqadda:" (anchor label); "sharraxaadda" (Settings row); "Lambarka", "aqoonsiga" (chip). The symbols are 1.2 em, so at 53 pt each one costs 64 pt plus its gap; two of them take half the row. The designers asked for one rule. | **One rule, design-system 5 and 3.3: at AX3 and above no text shares its line with a symbol.** Leading symbols move above the text (the switch buttons, Icon Rows and the AI Disclosure already use); trailing chevrons move below the text at the trailing edge (as the AI Disclosure chevron does); symbols that only decorate a label the words already carry (`text.quote` on quote labels, the Settings Row leading icons, `character.bubble` on the switcher row) hide, as decorative heading icons already do. The text column is then the full content width (318 pt in a card, 350 pt at the margin). Implement once in `components.css` keyed on `data-type-size` ax3/ax5 for `.original-text-panel--pill`, `.language-switcher__row`, `.settings-row__main`, `.official-link-row__label`, `.source-quote__label` (hide icon), `.card__header`, `.deadline-banner__label`, `.original-text-panel__heading`, `.error-card__header`, `.contact-block__provenance`, `.icon-line`, `.redaction-chip` (lock above label inside the chip), `.confidence-badge`. Re-measure ax-11 after the change: "Qoraalka", "warqadda", "Luqadda", "Soomaali", "Warqadda", "Taariikhda", "Lambarka", "aqoonsiga" should all fit in 318 pt; "sharraxaadda" will not (major 4). |
| Major | `ax-11-longest-somali-strings.so.html` | Words still wider than a 318 pt card column at AX5 after major 3: "sharraxaadda" (~337 pt; in `result.lang.header`, `settings.ai_info`), and the Norwegian "Fødselsnummer:" (~400 pt, letter text) | These break by character whatever the layout does. Design-system 3.3 says every such word goes to the founder. ax-11's findings section is still the designer's estimate; the lead now has measurements. | (1) Replace ax-11's estimated list with the measured list so the founder sees facts, not guesses. (2) Founder question Q-B1: a shorter form, or a form with a natural break, for the contexts where "sharraxaadda" is a label (the Language Switcher row and the Settings row), or acceptance of the character break at AX5 for those two labels only. Length only; wording is the founder's. (3) For `nb`-tagged letter text, ios-architect enables the system's Norwegian hyphenation so compounds like "Fødselsnummer" break at a hyphen rather than anywhere; the string itself is unchanged (G4). |
| Major | `05c-processing-error.so.html`, `08-error-unreadable.so.html`, `ax-01`, `ax-09b` | "Try again" primaries | Both carry `checkmark.circle`. On Processing, Try again **re-sends the same text** (the retry note says so); on Error Unreadable it **returns to the camera**. Rule 5.1 says every send primary carries `paperplane` and every scan primary `doc.viewfinder`, then lists "Try again" under confirm/continue, which contradicts its own categories. For the non-reader the symbol is the only thing to learn, and here the same symbol means "send again over the network" and "go back to the camera"; the paper plane is also the G2 signal that something leaves the phone. | Processing error Try again: `paperplane` (matches the "Is sent" row and the Send button the user just tapped). Error Unreadable Try again: `doc.viewfinder` (matches Scan a letter). Amend 5.1 and the 5.2 "Confirm / continue" row to say the symbol follows what the button *does*, not its label; "Try again" is never confirm/continue. |
| Major | missing from `design/mockups/` | Medium-confidence Result and Text Review with "Check this"; Deadline Banner not-found state | No file shows the amber Confidence Badge, the read-back-rows form of the sender line (Phase 5 M7), a badge on a what-the-letter-says item or on the Contact Block, a Text Review "Check this" or "Not found" field, or the Deadline Banner's third state (`calendar.badge.minus`, white, outlined). The badge is the component the contrast ledger and the colour-independence rule worried about most, and the not-found banner is one of the three states the "fill + icon + sentence" rule must be seen on. Gate 6 is final; these cannot be checked from CSS alone. | Add before Gate 6: (a) `06b-result-medium.so.html`: Result, `uncertain_fields = [sender, contact]`, item 2 `uncertain: true`, so the sender line renders as read-back rows with one badge, the Contact Block carries a badge above the Call button, and one item carries a badge read after its claim (6.10); (b) `06c-result-no-deadline.so.html` or a second frame: Deadline Banner not-found; (c) `05-text-review` second frame with one "Hubi tan" field and one "Lama helin" field. The lead then recomputes `uncertain-text` on `uncertain-bg` in situ. |
| Minor | `ax-01-error-unreadable.so.html` | Two controls labelled "Xir" (Close): the sheet bar's Close at the top and the Quiet Link at the end | Same word twice on one screen. The sheet Close elsewhere means "dismiss to the screen beneath" (04b: back to the Scanner, pages kept); `unread.close` means "to Camera Primer" (ax-09b). If the two destinations differ, a low-confidence user has a trap; if they are the same, one is redundant. | In the sheet form keep the sheet-bar Close only, give it `unread.close`'s destination (Camera Primer), and drop the Quiet Link; content parity with the floating card matters less than one unambiguous exit. In the floating card (below AX1) the Quiet Link stays as the only Close. State the destination in the header strip. |
| Minor | `09b-history-list.so.html` | History row VoiceOver order with the "Lama hubo" badge | Markup (and visual) order is sender → badge → type → dates; the designer's stated label omits the badge; screens.md 2.12 and 6.10 say the badge is read last. | Read in visual order: "NAV, Lama hubo, Taariikhda warqadda 28.11.2026, La kaydiyay 30.11.2026, button". The badge next to the sender is the same principle Phase 5 asked for on items (warning beside the thing it qualifies). Update screens.md 2.12 and 6.10 ("badge last" applies to single-value rows only). |
| Minor | `05c-processing.so.html`, `ax-07`, `components.css` 6.18 | Progress bar moving segment in `primary` | Rule 2.6.2: "if it is plum, it is tappable". The bar is plum and not tappable; the design system contradicts its own colour grammar in 6.18. | Segment `text-primary` on the `border` track (the lead confirms ≥ 3:1 for the UI pair); amend 6.18 tokens. Under Increase Contrast the track already becomes `border-strong`. |
| Minor | `05c-processing-error.so.html` | Error Card heading | The whole two-sentence `processing.error.server` string is the Title 2 heading ("Adeegga lama gaari karin. Waxba lama kaydin."). At AX5 that is roughly six lines of 50 pt heading before the first Body line; one idea per heading is the plain-language rule. | Split the slot (product-planner): heading = first sentence, Body = second sentence; same for `processing.error.offline` (three sentences: heading + two Body sentences). No wording change in Somali, only the cut. |
| Minor | `04b-multipage-sheet.so.html` | Sheet Close "Xir" vs "Ku dar bog" (Add page) | Close returns to the Scanner with pages kept, which is what Add page does; two controls, one effect, two names. | product-planner decides: either Close means "back to the Scanner, pages kept" and the header strip says so and VoiceOver hint says "Returns to the camera; your pages are kept", or the sheet has no separate Close and the grabber/swipe is the dismissal (navigation rule 5 would need an exception). Not an a11y barrier; a clarity item for the persona. |
| Minor | `09b-history-list.so.html`, `components.css` 6.10 | Confidence Badge without border (dropped provisionally pending Q-A3) | `chip-bg` on `surface` is about 1.2:1, so on white the "Lama hubo" badge is a word and a symbol on a barely visible tint; acceptable (symbol + word carry it) but under Increase Contrast nothing adds an edge. | Under Increase Contrast add a 1 pt edge: `chip-border` on the neutral badge, `uncertain-accent` on the amber one (same mechanism as `primary-tint` fills in 2.6.7). |
| Minor | `ax-02-result-card-deadline.so.html` | Title 3 header (44 pt) under Body (53 pt) at AX5 | Verdict requested. The card header is smaller than its paragraph but Semibold, separated by 12 pt and, on the AI card, marked by `sparkles`; the banner label sits above a 60 pt date. The weakest case is "Waxa warqaddu sheegayso" (no symbol) above a Regular item at 53 pt. | Accepted: weight, position at the top of the card and the gap carry it. Keep Title 3. Test with two or three AX-size users in Phase 7; if headers are missed, the fallback is Title 2 for card headers (50 pt at AX5, 22 at default). |
| Minor | `ax-09-blur-banner.so.html` | Blur Banner short slot and VoiceOver | Decision requested: the short slot exists for visual space; a listener has no space problem. | Announce the full `scanner.blur_banner` sentence at every size; the short slot is visual only (AX3+). Record in 6.20. |
| Minor | missing from `design/mockups/` | Unmocked components and modes | No mock of: the Privacy Cover (6.25, DPIA R-14) at default and AX5; the Processing error card as a sheet at AX1+ (6.19 second container); any dark-appearance screen (the Deadline Banner inverts to light paper and the nested quote stays light, 8); any `data-contrast="more"` screen; the AI explanation sheet (first result ever, carries "not legal advice", G7); the Language Switcher at xxxLarge where the measured wrap rule may already pick the row form. | Add one file each for the Privacy Cover (two frames) and the AI explanation sheet; one Result frame in dark and one with `data-contrast="more"`; a second frame on ax-07-style two-size mocks is enough for the Processing error sheet. The switcher at xxxLarge can be a note in 06's header strip if the designer measures that the segments still fit. |
| Minor | `04b-multipage-sheet.so.html`, `components.css` 6.21 | Horizontal Thumbnail Strip with more than about four pages at default size | `overflow-x: auto` with no visible cue; the designer's own note calls sideways scroll "easy to miss". Mocks show two and three pages only. | Extend the measured rule: vertical list also whenever the cells do not fit the content width at the current size, not only when a label is wider than its thumbnail. Then the strip never scrolls sideways. |
| Minor | `ax-11-longest-somali-strings.so.html` | Findings section | Still the designer's estimates ("Estimated, not measured"); the lead's measured list differs in places (e.g. the date and "Soomaali" are facts, not "edge"). | Replace the estimates with the measured list and mark it measured; this file is what the founder reads for the length question (Q-B1). |

---

## 3. What works well (keep these)

- **The Phase 5 blocker fix is proven**: ax-01 has one scroller, no nested
  scroll, buttons at the end of a normal page, the sheet Close reachable
  without scrolling, no word breaks at AX5.
- **Type floor**: Callout is gone; nothing a user reads is below Body in
  any of the 37 files, including History dates and the link note.
- **Every icon is paired with a visible word** and every SVG is
  `aria-hidden`; every sheet Close has the word; thumbnails have both a
  visible label and a VoiceOver label; the status bar and camera stand-ins
  are hidden from assistive tech.
- **Forward-path symbols on every primary** (`checkmark.circle`,
  `paperplane`, `doc.viewfinder`, `phone.fill`, `gearshape`) and backward
  symbols on every back/decline secondary. A non-reader can follow scan →
  Allow chip → tick → tick → paper plane → calendar date and phone button.
- **One filled element per screen, always full width, stacked, primary
  first**; Processing has none; Result Low Confidence promotes Call.
- **Language attributes are correct everywhere**: `lang="so"` on every
  Somali range, `lang="nb" dir="ltr"` on every quote and the letter text,
  `nb` isolates for type words, `.num` isolates for digits; the chip is a
  language range inside the paragraph, not a focus stop.
- **Deadline Banner**: one component, date then quote(s), both quotes in
  the `relative_anchored` case, the uncertain state with the same
  `exclamationmark.circle` as the badge, never amber on a found date.
- **Redaction Preview** shows the chip inline in the real letter text,
  with the two boundary rows above and Send only after the text.
- **Settings History on**: static row plus full-width destructive button
  with `trash`; no nested link.
- **Language Switcher**: group label in both forms, 1 pt separators and a
  checkmark on the selected segment, row form at AX1+ with a sheet that
  returns focus to the row and announces the change.
- **Option Rows show selection three ways**; Sender picker rows use a
  chevron, not a selection mark, because they navigate.
- **Fictional data discipline**: no real names, numbers or logos; the ID
  line exists only as a chip; the abstract camera and thumbnails look
  like nothing an agency prints.
- **RTL mock** (ax-10) does what was asked: quotes stay LTR and
  left-aligned, the rule follows the UI side, digits are isolated,
  `phone.fill` and `calendar` do not mirror. The rule-on-the-right /
  text-on-the-left question is correctly left open for an Arabic reviewer;
  no change now.
- **Header strips** state screen, state, size, theme and the Somali-draft
  marker on every page, so a reviewer never has to guess what a frame is.

---

## 4. Questions for the founder

- **Q-B1. Length of a few Somali labels at AX5.** At the largest text size,
  "sharraxaadda" (in the Language Switcher row and the Settings row) is
  wider than a card and breaks in the middle; after the layout fix in
  major 3, the others fit. Is there a shorter form, or a form with a
  natural break, for those two labels, or do you accept the mid-word
  break at AX5 for them? (Length only; the wording is yours. The measured
  list will be in `ax-11-longest-somali-strings.so.html`.)
- **Q-B2. Somali date form (D-5, now urgent).** The numeric "23.01.2027"
  has nowhere to wrap at AX5 and can split inside the digits (blocker
  above). A spelled month ("23 Janaayo 2027" style, your form) wraps at
  the spaces like Norwegian and English do. Until then the mock will wrap
  only at a dot ("23.01." / "2027"). Which do you want shipped?
- **Q-B3. Smaller, heavier card headers at the largest size** (ax-02): the
  header "Sharraxaad, waxaa sameeyay AI" is 44 pt above 53 pt text. Does it
  still read as a heading to the readers you know? If not, headers move up
  one style.
- **Q-B4. New Somali string to review**: `scanner.blur_banner_short` ("Ma
  cadda. Ha dhaqaajin.", two short sentences for the camera at large text
  sizes). Also the three changed placeholders now drafted in Somali:
  `processing.stop`, `settings.history.turn_off_button`,
  `deadline.anchor_label`.

---

## Notes for other agents

- **ui-designer:** the blocker and majors 1 to 3 are three CSS/markup
  changes (`.num` break rule; Jump and Stop reorder; one AX3+ "no symbol on
  the text line" rule) plus re-measurement of ax-02, ax-07, ax-08, ax-11.
  Major 5 is two symbol swaps. Major 6 is three new frames.
- **lead:** after the changes, please re-measure: Jump top (target < 700
  pt at AX5), Stop top (target < 600 pt at AX5), and the full word-break
  list; and compute `uncertain-text` on `uncertain-bg` on the new
  medium-confidence mock.
- **product-planner:** screens.md updates implied here: 2.7 Jump position
  (after the count line, as originally written); 2.8 block order (Stop
  before the wait line); 2.12 History row read order; `processing.error.*`
  split into heading and body slots; the Multi-page sheet Close semantics.
- **ios-architect:** `.num` runs as unbreakable digit groups with break
  opportunities only at separators; Norwegian hyphenation on `nb` letter
  text; confirm SF Symbol sizes at AX5 so the "no symbol on the text line"
  switch is the same on device as in the mocks.
