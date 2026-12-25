# Figma review — creator's fix log

Date: 2026-12-20. Responds to docs/archive/figma-review.md (reviewer pass, 36
findings). These are the CREATOR's claims; the verifier checks them in the
file. Figma file LahLIw3nnbtC8IWQJEDCnA, pages "01 — Design System" and
"02 — UI Screens & Flow".

Context the verifier needs: the founder edited the file while the review and
fixes ran. The founder (a) switched the six iOS text styles to SF Pro after
accepting the Apple font licence, (b) rebuilt the Nav Bar component on Apple's
"Toolbar - Top - iPhone", and (c) restructured page 02 screens to 393 × 852
with an absolutely positioned "Top bar" (status bar) and Home Indicator. The
creator kept all three and built fixes on top of them.

| ID | Status | What was done / why not |
|---|---|---|
| R1 | Fixed | New component "Original Text Panel / Expanded" (page 01, inside Component / Original Text Pill) with heading, letter text and Redaction Chip. Instance appended at the end of 06, 06b, 07, 07b. 07's pill moved directly under the AI Disclosure. New screen "06f Full letter text (sheet)". Every pill on 05, 06, 06b, 07, 07b links to 06f; 06f "Xir" returns to 06. |
| R2 | Fixed | Status Bar on 04 and 08 set to the library "Color Scheme" Dark mode (light glyphs). On sheet screens 04b, 08b, 09c, 06f the founder's Top bar fill was cleared so the scrim covers the status-bar strip. |
| R3 | Fixed | New token `layout/bottom-inset` = 50 (home indicator 34 + 16), bound to Body paddingBottom on the 15 screens whose Home Indicator is absolute. |
| R4 | Partly | Close added, strip dimmed; sheets remain local frames (no Sheet component). Open decision: adopt Apple's "Sheet - iPhone" (content slot) or keep local frames. Sheet heights follow the founder's new frame structure; not normalised further. |
| R5 | Fixed | "Xir" added to the sheet header of 04b and 09c, linked (04b → 04, 09c → 10). |
| R6 | Fixed for 05, 05b | Nav Bar (Inline) added to 05 Text Review and 05b Redaction Preview; back links 05 → 04, 05b → 05. Result screens intentionally have no back: screens.md 1.3 rule 3, Done pops the stack. |
| R7 | Unresolved — founder | Apple's iOS 26/27 toolbar back control is an icon-only Liquid Glass chevron; design-system says every icon has a label and strings.md has `nav.back`. The founder chose the Apple toolbar. Decision needed: keep Apple standard (accessibility label "Dib u noqo" in code) or add the visible label. |
| R8 | Fixed | 03 (19:279), 03b (19:321), 07b (22:843) headings now Title 1; 05c status line (21:499) now Body. |
| R9 | Fixed | Settings Row gains variant "Type=Static". 10: saved-letters row is Value "Dansan" with chevron → 09c sheet. 10b: Static "Shidan", not tappable (interaction removed). Toggle variants stay in the library but are not used for this setting. |
| R10 | Fixed | Three confirmation screens using Apple's Alert: 09d (delete all saved letters), 10c (delete everything), 10d (turn off saving). Cancel "Ka noqo" is the default (blue), the delete action is the destructive (red) one. 09b delete → 09d; 10/10b "Tirtir dhammaan xogta" → 10c; 10b turn-off → 10d; each alert button wired. |
| R11 | Partly | New "03r Camera Primer — returning (saved letters on)" with the Saved letters link → 09b, Dejinta → 10b, Scan → 04; back from 09, 09b, 10b → 03r; flow start "Returning user" now 03r. Still dead ends: sender-picker rows and history rows (their destination screens are not designed — see R12). |
| R12 | Partly | Added 06f, 03r, 09d, 10c, 10d. Not built in Figma: Processing offline / server-error / sent states, Redaction Preview none-found, Text Review uncertain, Result no-deadline (06c), Result NB and EN, AI explanation sheet, sender-picker contact card, Camera Denied manual fallback, Privacy Cover, Language Select from Settings. All exist as reviewed HTML mockups in design/mockups/ and as flat frames on the "Phase 6 mockups" page. Recommended as the next Figma pass. |
| R13 | Fixed | 07b gains Language group, sender-and-type line, "What the letter says" card (items 2 and 3 with their quotes; item 1 depends on the unverified deadline) and Official Link Row. |
| R14 | Fixed | 05b letter text replaced by the Expanded panel with the full running-example letter (heading "Qoraalka la dirayo"). |
| R15 | Fixed | Icon Row Step variant now carries the symbol as well as the number; 03b steps use gearshape, camera, switch.2. |
| R16 | Unresolved — scope | No AX-size or RTL frames in Figma. Figma cannot render Dynamic Type; the 11 required AX/RTL mocks exist and were measured in HTML (docs/archive/phase6-verification.md). |
| R17 | Partly | Original Text Panel Expanded componentised. Error Card, Blur Banner, Thumbnail Strip, history row, items card, read-back card and sheets remain token-bound local frames; Privacy Cover, Understanding Prompt and Confirm Sheet components not built (Confirm uses Apple's Alert). |
| R18 | Fixed | 8 text layers and 8 descriptions/variable notes on page 01 corrected. |
| R19 | Fixed (text) | "Waxaan saarnay 1 lambar aqoonsi." Leading icon not added. |
| R20 | Fixed | "2 bog ilaa hadda." count line added; "Bilow mar kale" is now a Secondary button with arrow.counterclockwise, link kept. |
| R21 | Fixed | Error Card icon swapped to doc.text.magnifyingglass. |
| R22 | Not addressed | Camera Primer Settings link icon, viewfinder illustration and "Not now" styling. |
| R23 | Unresolved — founder | Privacy footer placeholder is the strings.md draft pending the founder/company name. |
| R24 | Partly | Thumbnail radius bound to radius/card. Progress Bar radius 3 left unbound. |
| R25 | Fixed | Option Row padding 12 top/bottom; all three variants 56. |
| R26 | Not addressed | Pressed/disabled on rows and focus states. |
| R27 | Not addressed | More text properties (badge label, contact call label, banner quotes). |
| R28 | Not addressed | Paragraph line-height style (≈25). |
| R29 | Partly | `layout/bottom-inset` added; other 4.1 measures not tokenised. |
| R30 | Not addressed | Settings row order and leading icons. |
| R31 | Not addressed | 01 button placement. |
| R32 | Unresolved — founder | Nav title treatment follows the founder's Apple toolbar variants. |
| R33 | Fixed | Designer note moved off the device as an annotation under 04; system Cancel ("Avbryt", phone language) added and linked to 03. |
| R34 | Partly | Row labels renamed with their row; canvas gap and on-canvas flow arrows not changed. |
| R35 | Unresolved — founder | Status bar variant vs the founder's 393 × 852 resize. |
| R36 | Fixed | Cover accessibility rule now cites the 73-pair computation and where the evidence lives. Apple's toggle is no longer used for the saved-letters setting. |

## Round 2 — after the verifier's report

| Item | Status | Change |
|---|---|---|
| R9 (verifier: not fixed) | Fixed | Settings Row "Type=Static" text layers re-bound to the Label and Value properties (the cloned variant had lost them). 10b now shows "Warqadaha la kaydiyay / Shidan". |
| R18 (verifier: partly) | Fixed | Descriptions use the typographic apostrophe ’; the description field escapes the ASCII apostrophe on write. Settings Row description restored after an accidental clear during this fix. |
| 06f / 09c / 08b sheet returns | Fixed | Close and "Not now" use Go Back, so they return to wherever the sheet was opened from. |
| 03b "Hadda maya" | Fixed | Go Back. |
| 06b "Kaydi warqaddan" | Fixed | Links to 09c. |
| Unreachable screens | Fixed | Flow starts added for 03b, 08, 06b, 07, 07b; returning-user flow starts at 03r. |
| Scanner "Avbryt" contrast | Fixed | Text uses overlay/ink-text on overlay/ink. |
| R13 order | Fixed | 07b: Contact Block, Official Link Row, What the letter says, Original Text Panel. |
| R20 layer name | Fixed | "Sheet". |
| Header text | Fixed | Names 03r and the state flow starts. |
| Still open | — | R4 sheet component/anchoring, R7 icon-only back (founder), R12 missing states incl. NB/EN Result, R16 AX/RTL frames, R17 local frames, R22, R26–R31, R32/R35 (founder toolbar and resize), 15 pt toolbar titles (founder toolbar), dead-end controls whose destination screens are not designed (sender picker rows, history rows, Settings info rows, Language Switcher). |

## Round 3

| Item | Status | Change |
|---|---|---|
| 03b "Hadda maya" (verifier caveat) | Fixed | Navigates to 03 Camera Primer per spec, instead of Go Back (03b is reached from a flow start, so there was no history). |

## Pass 2 — missing states and the Sheet component (2026-12-20)

Creator's claims; to be checked by the pass-2 verifier.

**New on page 01** (frame "Components — containers and overlays (pass 2)"):
- Token `radius/sheet` = 38, read from Apple's iOS 27 "Sheet - iPhone" (design-system 4.2: sheets use the system corner).
- **Sheet** component: Grabber, Title 2 header with a visible Close ("Xir", exposed Quiet Link), `Content` slot, `Actions` slot (boolean "Show actions"), home indicator; surface-elevated, Elevation/Sheet, top corners bound to radius/sheet. Medium detent hugs; Large detent = instance fixed to 780.
- **Error Card** component: Icon (instance swap), Heading (Title 2), `Content` and `Actions` slots.
- **Privacy Cover** component (design-system 6.25), overlay/privacy-cover-bg, app name only.
- **Understanding Prompt** component (6.24). Not placed on any screen: founder Q20 is open.

**Page 02 changes**:
| Item | Change |
|---|---|
| R4 sheets | 04b, 08b, 09c, 06f now use Sheet instances; content moved into slots; the dimmed area grows so each sheet ends at the bottom edge (y + h = 852); 09c no longer overflows; 06f is the large detent. Close interactions kept. |
| R12 states | New: 05t Text Review check-this / not found; 05bn Redaction none-found; 05cs Processing sent; 05co offline and 05ce service error (Error Card instances); 06n Result Norsk; 06e Result English; 06c Result no deadline (second running example, Deadline Banner "Not found", result.asks.none); 06a AI explanation sheet; 11 Privacy Cover; 08c sender contact card; 01s Language Select from Settings. Copy from strings.md and the HTML mockups. |
| 05b | Panel heading corrected to `original.heading` ("Qoraalka warqadda, sidii aan u akhrinnay"); "Qoraalka la dirayo" was the creator's own wording in pass 1 and is not in strings.md. |
| 06 / 06n / 06e | Explanation card carries all three summary paragraphs (06n and 06e had briefly lost two paragraphs during translation; fixed). |
| Prototype | Language switcher moves between 06, 06n, 06e. AI Disclosure on 06, 06b, 06c, 06n, 06e, 07, 07b opens 06a; 06a Close and "Waan fahmay" go back. 05c → (after delay) 05cs → (after delay) 06. 05co / 05ce: Try again → 05cs, Back to the letter → 05b. 08b NAV row → 08c; 08c "Ku noqo liiska" → 08b, Close goes back. Settings Language row (10, 10b) → 01s; 01s back and option rows go back. 13 flow starts. |

**Creator's own calls in this pass** (not in the spec; flag if wrong):
- Symbols on the four AI-sheet Icon Rows: sparkles, exclamationmark.circle, building.columns, doc.text (screens.md says Icon Rows but names no symbols).
- "Waan fahmay" carries checkmark.circle.
- On 08c the provenance line sits after the Contact Block (the block's nested quote is hidden) instead of inside it, because an instance's internal layout cannot take an extra row.
- Processing sent is reached by an After-delay trigger from 05c ("bytes sent" event), not by a tap (screens.md 1.3 rule 4 allows a response arriving).

**Still not built**: Camera Denied manual fallback (`denied.manual_heading` has no Somali or Norwegian copy yet: founder); AX-size and RTL frames (R16); Understanding Prompt placement (Q20); Support / Privacy policy / About sub-pages of Settings (no designed content).

### Pass 2, round 2 — after docs/archive/figma-verification-pass2.md

| Finding | Status | Change |
|---|---|---|
| Language Switcher swapped the whole interface language | Fixed | Switcher links removed on all Result screens. Per screens.md 2.9 block 4 and Flow 7b it changes only the explanation; explanation-language variants are not mocked, so the switcher is not wired. 06n and 06e remain interface-language screens (Gate 6) with their own flow starts. Their onward links still land on Somali screens: only the Result is mocked in NB and EN. |
| Sheet Close 39 × 44, no xmark | Fixed | Sheet's Close rebuilt as xmark + the word (TEXT property "Close label", default "Xir"), height bound to size/touch-min (44), min width 44 (renders 67 × 44). All six sheets re-wired: 04b → 04, 08c → 08, others Go Back. |
| 08c Close went back to the list | Fixed | 08c Close → 08 Error (the screen under the sheet). |
| 06f content overflow | Fixed | Content slot fills the large-detent sheet and clips (scrolls); home indicator at y 746 of 780. |
| 01s toolbar title "Qoraalka warqadda" | Fixed | Title empty, as on the other pushed screens. |
| No-ID path showed reassure.some | Fixed | New 05cn (sending) and 05csn (sent, processing.reassure.none). 05bn Send → 05cn → 05csn → 06; Stop → 05bn. |
| Offline / service retry skipped sending | Fixed | Try again → 05c (sending). |
| Sheet paddingTop unbound | Fixed | Bound to space/2. |
| 08 used the old local Error Card | Fixed | Error Card instance; tips and buttons moved into the slots, button links kept. |
| radius/sheet description entities | Fixed | Typographic apostrophe. |
| Understanding Prompt label overrun | Fixed | Answer buttons stacked (6.24: stack whenever a label would wrap). |
| 08c provenance outside the card | Fixed | Contact Block gains a Source axis: Source=Letter (existing) and Source=Allowlist (provenance line inside the card, no quote). 08c uses Allowlist. |
| Count line without lock.shield (05b, 05bn) | Fixed | Count line row with lock.shield. |
| 06c letter text paragraph break | Fixed | |
| Settings "About the AI explanation" row unwired | Fixed | 10 and 10b → 06a. |
| AI-sheet symbols exclamationmark.circle, building.columns | Founder / ui-designer | 5.2 reserves the first for "check this" and the second for "official sender". |

### Pass 2, round 3 — after the round-2 re-verification

| Finding | Status | Change |
|---|---|---|
| Understanding Prompt buttons clipped | Fixed (checked by the creator, not re-verified) | Answer buttons hug their height instead of filling; Answers 192 pt, component 344 pt, all three buttons visible. |
| 08 status strip light behind light glyphs | Fixed (checked by the creator by screenshot, not re-verified) | Top bar and its spacer filled with overlay/ink, as on 04. |
| Sheet paddingTop / Close padding bound to primitives (space/*) | Left (minor) | No layout/* token of 8 or 4 has that meaning; flagged for the next token review. |

## Founder decisions applied (2026-12-20)

R7 kept as Apple icon-only chevron (design-system exception recorded) · R32 Apple toolbar title, 03b switched to the leading Title style used on 09/10 · AI sheet rows numbered 1–4, symbols hidden · Understanding Prompt placed after the Original Text Panel on 06, 06b, 06c (SO), 06n (NB), 06e (EN) · Privacy Promise footer now "Brevhjelp waxaa loogu talagalay dadka waaweyn." · all 39 page-02 screens resized to 402 × 874 (home indicators and sheets end at 874; large detent 802; alerts re-centred; Privacy Cover component 402 × 874) · R22: Quiet Link gains Show icon + Icon properties (default off), gearshape on 03/03r Settings, dashed viewfinder outline · 03c Camera Denied manual fallback (heading `denied.manual_heading`, Primary removed, Not now → 03, own flow start) · duplicate flow start from cloning 03b renamed.
Still open: "Not now" style on 03/03b (screens.md 2.3/2.4 say Secondary Button, design-system 6.3 says Quiet Link: docs disagree); Understanding Prompt answers are not wired (no answered state is designed); `about.body` still carries the maker placeholder.
After the founder-decision verification: five doc passages aligned (screens.md 2.2 privacy.footer and F-5; design-system "Do not" icon-only exception and 5.2 AI-sheet symbol; 02 mockup review note). Toolbar title "Kamarada" on 03b and 03c emptied: it had no strings.md slot. Checked by the creator by read-back; not re-verified.
R22 "Not now": founder chose Secondary Button. 03, 03b, 03c now use Secondary Button "Hadda maya" with chevron.backward (56 pt); 03b and 03c keep their link to 03; on 03 it has no link, as screens.md 2.3 says it stays on the screen. The reviewer's "docs disagree" was a misreading: design-system 6.2 lists Not now under Secondary Button. Checked by the creator by read-back and screenshot; not re-verified.

## Pass 3 — open design items (2026-12-20)

Creator's claims; to be checked by the pass-3 verifier.

| Item | Change |
|---|---|
| Language Switcher dead | New 06xn and 06xe: Somali interface, explanation in Norsk / English (summary and the three item sentences only; quotes, letter text, interface unchanged, screens.md 2.9 block 4). Switcher on 06, 06xn, 06xe moves between them. Other Result screens: switcher still unwired, noted on canvas under 06b. |
| Understanding Prompt | Now a variant set: State=Ask / Thanks / Hidden. Answers change to Thanks (feedback.thanks, TEXT property "Thanks": SO Mahadsanid., NB Takk., EN Thank you.), Not now changes to Hidden. Interactions live in the component (CHANGE_TO). |
| R31 | 01 Language Select: actions at the bottom like the other screens (Body space-between, Actions top padding layout/block-gap). |
| R30 | Settings order now Language and saving · Delete · About (spec 2.13); each footnote stays under its own group; 10b turn-off button stays with the saved-letters section. Settings Row gains Show icon + Icon (default off); Support shows heart, About Brevhjelp info.circle. Version line belongs to the About Brevhjelp sub-page (not designed). |
| R24 | Progress Bar segment radius bound to radius/chip. |
| R28 | New text style iOS/Body Paragraph 17/25; applied in Card body, Original Text Panel, Source Quote quote and Icon Row text, and to 21 loose screen paragraphs of three or more lines. |
| R26 | Option Row: State=Pressed (primary-tint) and State=Focused. Settings Row: State axis added (Default), plus Type=Navigate Pressed and Focused. Button: Focused for Primary, Secondary, Destructive. Focus ring = 2 pt spread in action/focus-ring (no gap; approximation of "2 pt outside"). |
| R27 | Nested Button and Source Quote instances exposed on Contact Block and Deadline Banner. 07b Uncertain banner: Show letter-date quote reset to off. Confidence Badge label still fixed per variant. |
| R17 | New components from the local frames: Letter Item (Text + exposed quote), What the Letter Says (Heading + Items slot), Read-back Card (Rows slot), Thumbnail (Label), History Row (Sender, Type, Letter date, Saved date, Show badge, Show type), Blur Banner (Text). Swapped on page 02: 8 cards / 20 items, 2 read-back cards, 2 thumbnails, history rows, blur banner (tap kept). 06n/06e item quote labels restored to Fra brevet: / From the letter:. |
| 09b | Rows set to the 09b mockup (four rows; the NAV row with an uncertain type shows the Not sure badge instead of the type). Earlier Figma rows did not match the mockup. |
| R34 | Rows 4 and 5 moved up (row y 160, 1274, 2612, 3850, 5088; labels 120 above). Designer notes and branch notes under 06n, 06e, 06xn, 06b, 08b, 05co, 05ce, 11. |

Not done: R16 (AX-size and RTL frames), Confidence Badge label property, primitive spacing on the Sheet, Read-back (sender and type uncertain) on 07 still local, `about.body` maker (founder, before release).

### Pass 3, round 2 — after docs/archive/figma-verification-pass3.md

| Finding | Status | Change |
|---|---|---|
| B1 Blur Banner 362 × 874, wrong symbol | Fixed | Component hugs (70 pt); symbol hand.raised (design-system 6.20/5.2). 04 Scanner shows the banner and shutter again. |
| B2 Pressed/Focused variants unlinked | Fixed | Property references copied from the source variants: Option Row Pressed/Focused (Label), Settings Row Navigate Pressed/Focused (Label, Show icon, Icon), Button Focused ×3 (Label, Show icon, Icon). |
| B3 06b item badge | Fixed | Letter Item gains Show badge (Confidence Badge ‘Check this’); on 06b item 2. |
| R17 read-back frames on 06b and 07 | Fixed | Both are Read-back Card instances now (rows moved into the slot). |
| R30 Support line and group | Fixed | Four groups as in the 10/10b mockups: Language and saving · Delete · Support · About; each explanation line (and the 10b turn-off button) inside its group; settings.support_line restored. |
| Settings icons | Fixed | character.bubble, clock.arrow.circlepath, heart, lock.shield, sparkles, info.circle (from the 10 mockup and 5.2); Delete keeps trash. |
| R28 coverage | Fixed | Paragraph style also set inside AI Disclosure, Deadline Banner (Uncertain), Empty State and Contact Block (Allowlist) components, and 5 loose texts. |
| Thanks state as a card | Fixed | One line of Body text, no card (6.24). |
| 09b badge position | Fixed | History Row: badge on the sender line. |
| 01s layout | Fixed | Same space-between Body as 01. |
| Hidden state leaves a block gap | Open | Auto-layout keeps the gap around a zero-height instance; in code the view is removed. |
| 02 content longer than the frame | Accepted | Privacy Promise scrolls; the bottom inset keeps "Waan fahmay" clear once scrolled. |

### Pass 3, round 3 — after the round-2 re-verification

| Finding | Status | Change |
|---|---|---|
| 09b Not sure badge clipped | Fixed (checked by the creator by screenshot, not re-verified) | History Row sender text hugs and the sender line no longer clips; the badge shows after "NAV". |
| 07 read-back copy | Fixed (checked by the creator, not re-verified) | Card "Waxa aan akhrin karnay" now holds `low.from` "Waxaa soo diray NAV." and `low.date` "Taariikhda warqadda: 12.12.2026" with calendar, as in the 07 mockup. |
