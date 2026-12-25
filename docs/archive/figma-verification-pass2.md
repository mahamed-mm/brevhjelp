# Figma verification, pass 2 (missing states and the Sheet component)

Status: **NOT YET APPROVED.** Approval belongs to the founder.

- File `LahLIw3nnbtC8IWQJEDCnA`, pages `01 — Design System` (11:2) and
  `02 — UI Screens & Flow` (11:3). Verified 2026-12-20 by an independent
  verifier. The creator's log (docs/archive/figma-fixes.md, "Pass 2") was treated as
  a list of claims.
- Sources of truth: CLAUDE.md, design/screens.md, design/design-system.md,
  design/mockups/strings.md, the HTML mockups named in the brief,
  docs/user-flows.md. Context only: docs/archive/figma-verification.md.
- Method: read-only `use_figma` scripts (structure, component properties,
  variable bindings, every visible text node, geometry, interactions,
  flow starts), `get_interaction_context` on page 02 (108 interactions),
  and screenshots of 18 frames (04b, 05t, 05bn, 05cs, 05co, 05ce, 06c top,
  06n top, 06a, 06f, 08b, 08c, 09c, 11, 01s, and the page-01 pass-2 frame
  43:188). HTML mockup text was extracted with a parser and compared line
  by line. Nothing in the file was changed.

## A. Claims checked

### A1. Page 01: new token and components

| Claim | Result | Evidence |
|---|---|---|
| Token `radius/sheet` = 38 | **Confirmed** (value); source **not verified** | Variable 43:187 = 38, scope CORNER_RADIUS. I did not open Apple's "Sheet - iPhone" to confirm 38. New defect: its description contains `&#39;` entities ("Apple&#39;s iOS 27 &#39;Sheet - iPhone&#39;"), the same encoding bug closed under R18. |
| Sheet component: Grabber, Title 2 header, visible Close ("Xir", exposed Quiet Link), Content slot, Actions slot with "Show actions", home indicator | **Confirmed** | Component 43:189. Properties: `Title#43:0` (TEXT), `Content#43:1` (SLOT), `Actions#43:2` (SLOT), `Show actions#43:3` (BOOLEAN, bound to the Actions slot's visibility). Title 43:193 uses `iOS/Title 2`, fill `text/primary`. Close 43:194 is a Quiet Link instance with `isExposedInstance = true`, label "Xir". Grabber and Home Indicator are Apple library instances. |
| Sheet is surface-elevated, Elevation/Sheet, top corners bound to radius/sheet | **Confirmed** | Fill `base/surface-elevated`; effect style `Elevation/Sheet` (drop shadow, 8 blur, y 2, 12 %, matching design-system 4.4); `topLeftRadius` and `topRightRadius` bound to `radius/sheet`, bottom corners 0. Gap bound to `layout/block-gap` (24 = design-system 4.1 "Sheet top inset 24"). **Not bound:** paddingTop = 8 (the R4 item from round 2 now lives inside the component). |
| Medium detent hugs; large detent = instance fixed to 780 | **Confirmed** | 04b, 08b, 09c, 06a, 08c instances are HUG; 06f is FIXED at 780 (852 − 62 − 10). |
| Sheet Close meets the touch target | **New defect** | Close is **39 × 44**. design-system 4.3: "Sheet Close / Cancel control 44 × 44". It inherits Quiet Link's "text + 16" width. Every sheet instance shows 39 × 44. Close also has no `xmark` symbol (design-system 5.2 lists `xmark` for Close, "Always with the word"). |
| Error Card component: Icon (instance swap), Heading (Title 2), Content and Actions slots | **Confirmed** | Component 43:200. Properties `Heading#43:4`, `Icon#43:5` (INSTANCE_SWAP), `Content#43:6`, `Actions#43:7`. Fill `base/surface-elevated`, radius `radius/card`, padding `layout/card-padding`, Elevation/Sheet (design-system 4.4 gives the Error Card the sheet shadow). **But** 08 still uses the old local frame "Error Card" (FRAME, not an instance), so the component is used on 05co and 05ce only. |
| Privacy Cover component (6.25), overlay/privacy-cover-bg, app name only | **Confirmed** | Component 43:209: fill `overlay/privacy-cover-bg`; one text "Brevhjelp", `iOS/Title 1`, SF Pro Semibold, `overlay/privacy-cover-text`, centred. Nothing else. |
| Understanding Prompt (6.24), not placed | **Confirmed**, with a defect | Component 43:211 is not instanced on page 02. Question = `feedback.question` SO; buttons "Haa" / "Qayb ahaan" / "Maya" and Quiet Link "Hadda maya" match strings.md. Defect: each button is 98 pt wide with 16 pt side padding (66 pt inner), and the "Qayb ahaan" label is 95 pt. In the screenshot the label touches the button outline. design-system 6.24 says the buttons stack "at any size at which a label would wrap inside its third"; in Somali that is already the case at default size. |

### A2. Page 02: Sheet instances (R4)

| Screen | Sheet top → bottom | Close wiring | Result |
|---|---|---|---|
| 04b More pages? (21:292) | 238 → **852** | Close → 04 (21:264) | **Confirmed.** Screenshot shows the sheet on the bottom edge with the home indicator. |
| 08b Sender picker (24:886) | 206 → **852** | GO_BACK | **Confirmed.** |
| 09c Saved letters, turn on (24:1060) | 114 → **852** | GO_BACK; "Hadda maya" GO_BACK | **Confirmed.** The round-1 overflow is gone; "Hadda maya" is visible. |
| 06f Full letter text (32:1189) | 72 → **852** (fixed 780) | GO_BACK | **Partly.** The sheet ends at 852, but its content runs to y ≈ 959 and the sheet's own Home Indicator sits at y ≈ 1009–1017, so it is clipped: the screenshot shows no home indicator and text cut mid-line. This is acceptable as "content scrolls", but the claim "nothing overflows" does not hold here. |
| 06a AI sheet (48:2076), new | 226 → **852** | Close and "Waan fahmay" GO_BACK | **Confirmed.** |
| 08c contact card (48:2206), new | 281 → **852** | Close GO_BACK; "Ku noqo liiska" → 08b | **Confirmed**, with a defect: 08c replaces the list inside the same sheet, so GO_BACK from Close returns to the 08b list (the same as "Ku noqo liiska") instead of closing the sheet (screens.md 1.3 rule 5; 08c mockup: "Close in the sheet bar"). |

On all six, the Sheet fill is `base/surface-elevated`, the radius is `radius/sheet` (38), the dimmed area is the frame fill `overlay/scrim`, and the Top bar has no fill, so the scrim covers the status-bar strip. No sheet's descendants go below 852, except on 06f (see above).

### A3. Page 02: new screens, text checked against strings.md and the HTML mockups

Every visible text node was read, including text inside instances. Hidden layers were checked separately on 06n and 06e (none hold text).

| Screen | Text vs strings.md and HTML | Variants | Result |
|---|---|---|---|
| 05t Text Review, check this / not found (46:1711) | Word for word identical to `05-text-review-uncertain.so.html` (status, pill, heading, three read-back rows, "Hubi tan", "Lama helin", both buttons). | Badge on the date row = Confidence Badge "Hubi tan" with `exclamationmark.circle`; "Lama helin" is plain text, no badge, as the mockup says. | **Confirmed** |
| 05bn Redaction, none found (46:1767) | Identical to `05b-redaction-preview-none.so.html`, including the letter without the Fødselsnummer line. | No chip. | **Confirmed**, one gap: the mockup puts `lock.shield` on the count line; neither 05b nor 05bn has it (R19 "leading icon not added", carried over). |
| 05cs Processing, sent (46:1826) | Identical to `05c-processing-sent.so.html`. `paperplane` on the reassurance, `stop.circle` on Stop. | — | **Confirmed** |
| 05co Processing, offline (46:1846) | Identical to `05c-processing-offline.so.html`: `processing.error.offline_title`, `.offline_body`, `.retry_note`, `.retry`, `.back`. | Error Card instance, `wifi.slash`; Try again carries `paperplane`. | **Confirmed** |
| 05ce Processing, service error (46:1898) | Identical to `05c-processing-error.so.html`: `server_title`, `server_body`, retry note, buttons. | Error Card instance, `exclamationmark.triangle`. | **Confirmed** |
| 06c Result, no deadline (48:1911) | Identical to `06c-result-deadline-not-found.so.html`: `type.informasjon` line, `example2.summary.p1/p2`, `deadline.none`, `result.asks.none`, contact quote, link, panel heading. | Deadline Banner `State=Not found` with `calendar.badge.minus`; Language Switcher `Selected=Soomaali`; Contact Block `Emphasis=Secondary`. | **Confirmed**, one detail: in the letter panel "…27.12.2026." and "Dagpengene for denne perioden…" are separated by a single line break; strings.md and the mockup (two `<p>`) have a blank line between them. |
| 06n Result, Norsk (44:1463) | Identical to `06-result.nb.html` (every NB slot: disclosure, pill, switcher header, sender line, summary label, three paragraphs, Frist, 23. januar 2027, both quote labels, Hva brevet sier, three items, Kontakt/Ring, Åpne nav.no, link note, panel heading, ID-nummer fjernet, Ferdig, Behold dette brevet). | Switcher `Selected=Norsk`. | **Confirmed.** No Somali except the endonym "Soomaali" in the switcher, which the mockup also has. |
| 06e Result, English (44:1627) | Identical to `06-result.en.html`. | Switcher `Selected=English`. | **Confirmed.** Same Somali check as 06n. |
| 06a AI explanation sheet (48:2076) | `aisheet.heading`, `aisheet.row1`–`row4`, `aisheet.cta`, `sheet.close`: word for word. No HTML mockup exists for this sheet; screens.md 2.9 copy slots are the source. | Four Icon Rows (Style=Icon), Primary button. | **Confirmed** (symbols: see B). |
| 08c Sender contact card (48:2206) | Identical to `08c-sender-picker-contact.so.html`: "NAV", "Xir", "La xiriir NAV", "Wac 12 34 56 78", `picker.provenance`, "Fur nav.no", link note, "Ku noqo liiska". | Contact Block `Emphasis=Primary` (filled Call). | **Confirmed**, with the placement noted in B. |
| 11 Privacy Cover (48:2188) | "Brevhjelp" only. | Privacy Cover instance. | **Confirmed.** Status bar uses an explicit colour-scheme mode; the screenshot shows white glyphs on plum, legible. |
| 01s Language Select from Settings (48:2302) | Icon, the three headings (`lang.heading` SO/NB/EN), three Option Rows, back, no Continue: matches screens.md 2.1 "From Settings". | Soomaali row `State=Selected` with checkmark and tinted outline. | **Wrong in one place:** the toolbar title reads **"Qoraalka warqadda"** ("Letter text"). That string belongs to `original.pill`; it is not a title for this screen and appears in no mockup or slot for 2.1. |

Earlier-screen corrections claimed in this pass:

| Claim | Result | Evidence |
|---|---|---|
| 05b panel heading is `original.heading` | **Confirmed** | 05b Expanded panel heading = "Qoraalka warqadda, sidii aan u akhrinnay". |
| 06 / 06n / 06e explanation card has all three paragraphs | **Confirmed** | 06 card text = `example.summary.p1`–`p3` SO; 06n and 06e carry the NB and EN p1–p3 (see above). |
| Copy taken from strings.md and the mockups | **Confirmed except 01s** | One string not grounded (01s title). No other invented copy found on the 11 new screens or in the moved sheet content (04b, 08b, 09c, 06f re-read: all match `multipage.*`, `picker.*`, `hsheet.*`, `fulltext.*`, `page.marker`). |

### A4. Prototype

Interactions were read with `get_interaction_context` (108 on page 02) and `getInteractionsAsync`.

| Claim | Result | Evidence |
|---|---|---|
| Language switcher moves between 06, 06n, 06e | **Confirmed as wired**, but **contradicts the spec** | 06 Norsk → 06n, English → 06e; 06n Soomaali → 06, English → 06e; 06e Soomaali → 06, Norsk → 06n. screens.md 2.9 block 4: the switcher "Changes only the summary … and the text of each 'What the letter says' item … Does not change the UI". user-flows Flow 7b says the same. 06n and 06e are full NB/EN UI states (their mockups say "UI and explanation"), which belong to Flow 7a (Settings → Language). Tapping "Norsk" on the Somali Result therefore shows behaviour the product will not have. |
| AI Disclosure on 06, 06b, 06c, 06n, 06e, 07, 07b → 06a; 06a Close and "Waan fahmay" go back | **Confirmed** | 7 interactions (22:428, 22:573, 48:1915, 44:1467, 44:1631, 22:749, 22:829) → 48:2076; 06a Close and button GO_BACK. |
| 05c → (after delay) 05cs → (after delay) 06 | **Confirmed** | 21:476 AFTER_DELAY 2 s → 46:1826 (dissolve); 46:1826 AFTER_DELAY 2 s → 22:407. 05cs Stop → 05b. |
| 05co / 05ce: Try again → 05cs, Back to the letter → 05b | **Confirmed** | 49:2183/49:2185 → 46:1826; 49:2184/49:2186 → 21:403. Back matches user-flows ("→ Redaction Preview"). |
| 08b NAV row → 08c; 08c "Ku noqo liiska" → 08b; Close goes back | **Confirmed** | 49:2187, 49:2188, 49:2189. See A2 for the Close problem. |
| Settings Language row (10, 10b) → 01s; 01s back and option rows go back | **Confirmed** | 49:2190, 49:2191 → 48:2302; 49:2192, 49:2195–2197 GO_BACK. |
| 13 flow starts | **Confirmed** | First launch, Returning user, and 11 "State — …" starts (03b, 05t, 05bn, 05co, 05ce, 06b, 06c, 07, 07b, 08, 11). Every new screen is reachable. |

Path problems that are new in this pass:

1. **Wrong reassurance on the none-found path.** 05bn Send → 05c → 05cs, and 05cs says "Waa la diray, lambarkaaga aqoonsi la'aantiis" (`processing.reassure.some`). For a letter with no ID number the spec line is `processing.reassure.none`. No none-found sent state exists.
2. **Offline retry skips the sending state.** 05co Try again → 05cs ("sent"). After an offline failure nothing has been sent yet, so the honest next state is 05c (sending), which then advances by itself.
3. **06n and 06e exits land on Somali screens.** Their AI Disclosure → 06a, pill → 06f, "Behold dette brevet" / "Keep this letter" → 09c, and Ferdig / Done → 03 are all Somali.
4. **08c Close** returns to the list instead of closing the sheet (A2).

Dead ends that are new in this pass (no interaction on a control of a new screen):

- 06c Language Switcher, Norsk and English segments (06b, 07 and 07b switchers were already dead).
- 08c Call button and "Fur nav.no"; 06n/06e/06c Call and link. These go to the Phone app and Safari, so this is expected for a prototype.
- 11 Privacy Cover has no exit (it is a system overlay; acceptable).

Not closed although now possible: Settings "Ku saabsan sharraxaadda AI" (24:1183, 24:1262) still has no interaction, even though 06a now exists. The other six sender rows on 08b are still dead (only NAV has a card; screens.md gives the fallback-sentence form for kommune, bank and "I don't know", which is not built).

### A5. Consistency on new screens

- **Text styles:** every local text node on the 16 new or changed screens has a text style (0 without). Font family: SF Pro throughout; one mixed-font node per screen, which is the Apple Status Bar clock.
- **Variable bindings:** 0 unbound solid fills on local nodes; 0 local text with an unbound fill; 0 unbound gaps or paddings in local auto-layout frames on these 16 screens. The one unbound value is inside the Sheet component (paddingTop 8).
- **Instances vs local frames:** the new screens are built from instances (Sheet, Error Card, Privacy Cover, Card, Deadline Banner, Contact Block, Source Quote, Official Link Row, Original Text Panel, Icon Row, Option Row, Button). Local frames remain for "What the letter says" item lists and the 08c provenance line. 08 still uses a local Error Card, so the same pattern now exists in two forms.

### A6. Accessibility basics on new screens

| Check | Result | Evidence |
|---|---|---|
| Interactive targets ≥ 44 pt | **FAIL (one control, six screens)** | Sheet Close 39 × 44 on 04b, 08b, 09c, 06f, 06a, 08c. All buttons 56 tall; Option Rows 56; Language Switcher 50 (segment minimum 48). |
| User-facing text ≥ 17 pt | **PASS** | No text below 17 pt on the 16 screens (the status bar clock is 17.67). |
| No colour-only state | **PASS** | "Hubi tan" badge has symbol and word; switcher and Option Row carry a checkmark plus tint; Deadline Banner "Not found" has its own symbol and sentence; error cards use symbol plus heading, no red. |
| Status bar legible on the Privacy Cover | **PASS** | White glyphs on plum (explicit colour-scheme mode on the Status Bar instance; screenshot). |
| Dynamic Type, RTL, dark mode | **NOT VERIFIABLE** | No AX, RTL or dark frames (R16, still open). |

## B. The creator's own calls

| Call | Verdict | Reason |
|---|---|---|
| AI-sheet Icon Row symbols: `sparkles`, `exclamationmark.circle`, `building.columns`, `doc.text` | **Two grounded, two for the founder / ui-designer** | design-system 5.2 lists `sparkles` for the AI explanation sheet and `doc.text` for "Letter text": grounded. `exclamationmark.circle` is defined in 5.2 as the "check this" symbol, "so 'check this' has one symbol everywhere"; using it for "It can misread the letter" weakens that one-meaning rule. `building.columns` means "Official sender" in 5.2; on the "not legal advice" row it is a stretch. Neither is wrong enough to block, but the symbol table should name these rows. |
| "Waan fahmay" carries `checkmark.circle` | **Grounded** | design-system 5.2: "I understand" is listed under Confirm / continue → `checkmark.circle`. |
| 08c provenance line after the Contact Block, not inside it | **Acceptable as an interim; should be fixed in the component** | The reason given ("an instance's internal layout cannot take an extra row") is not the real limit: design-system 6.16 defines a "from allowlist (provenance beneath)" state of the Contact Block, which can be added as a variant. Outside the card the line breaks 6.16's VoiceOver rule ("One container") and differs from the mockup, where the line sits where the quote would be. The visible reading order is the same. |
| Processing sent reached by an After-delay trigger | **Grounded** | screens.md 1.3 rule 4 allows "a response arriving"; the 2 s delay stands for the client's bytes-sent event (privacy F6-2). It is a prototype stand-in, not a timer in the product. |

## C. Checklist, restated where this pass changed something

| # | Item | Status | Evidence |
|---|---|---|---|
| 2 | Design system reusable and central | **FAIL** (improved) | New: Sheet, Error Card, Privacy Cover, Understanding Prompt components with slots and token bindings; `radius/sheet` token; sheets now propagate from one component (round-2 R4 geometry closed). Still failing: Sheet paddingTop 8 unbound; 08 keeps a local Error Card although the component exists; Contact Block lacks the 6.16 from-allowlist state, so 08c needs a local line; other R17 stand-ins (Blur Banner, Thumbnail Strip, history rows, items card, read-back card) and the Progress Bar radius (R24) are unchanged; `&#39;` entities are back in the `radius/sheet` description. |
| 3 | Consistency | **FAIL** (improved) | Sheet geometry is now consistent: all six sheets end at 852, same radius, fill, shadow and scrim. New inconsistencies: 01s toolbar title "Qoraalka warqadda"; Error Card in two forms (08 local vs 05co/05ce instance); 06f sheet loses its home indicator. Carried over and not touched by this pass: R32 nav titles, R31, R22. |
| 4 | Apple patterns and accessibility | **FAIL** | New: Sheet Close 39 × 44 on six screens (design-system 4.3 asks 44 × 44); Understanding Prompt "Qayb ahaan" overruns its third (not placed yet). Passing on the new screens: text ≥ 17 pt, no colour-only states, Privacy Cover status bar legible, sheets bottom-anchored with a visible Close. Carried over: icon-only back (R7, founder); 15 pt nav titles on 09/09b/10/10b (not re-measured in this pass). Dynamic Type, RTL, dark: NOT VERIFIABLE (R16). |
| 5 | Grounded in docs, no invented features | **FAIL** | Copy on the 11 new screens matches strings.md and the mockups, with one exception (01s title). The fail is behavioural: the prototype's Language Switcher changes the whole UI language (06 ↔ 06n ↔ 06e), but screens.md 2.9 block 4 and user-flows Flow 7b say it changes only the summary and the items. The none-found path also shows `processing.reassure.some` instead of `.none`. |

Gate 6 inventory note: CLAUDE.md asks for "one NB + one EN" screen. 06n and 06e satisfy that as UI-language states; only their wiring to the switcher is wrong.

## Re-verification, round 2

Checked read-only on 2026-12-20 against the creator's section "Pass 2,
round 2 — after docs/archive/figma-verification-pass2.md" in docs/archive/figma-fixes.md.
Same method as above: scripts (structure, bindings, every visible text
node, geometry, interactions, flow starts), `get_interaction_context` on
page 02 (108 interactions), and screenshots of 08c, 06f, 08, 05csn, 01s
and the Understanding Prompt component (43:211). Nothing in the file was
changed. Sections A–C above describe the first check and are left as they
were.

| # | Creator claim | Verified? | Evidence |
|---|---|---|---|
| 1 | Language Switcher links removed on all Result screens; 06n/06e kept as interface-language screens with their own flow starts | **Confirmed** | 0 interactions on the Language Switcher instance and its children on 06, 06b, 07b, 06n, 06e and 06c; the interaction list has no "Segment / …" entries. New flow starts "Interface language Norsk — result" → 06n and "Interface language English — result" → 06e (15 flow starts in total). As the creator says, 06n/06e onward links still land on Somali screens. |
| 2 | Sheet Close = xmark + word, TEXT property "Close label" (default "Xir"), height bound to size/touch-min, min width 44, renders 67 × 44; six sheets re-wired | **Confirmed** | Sheet 43:189 has `Close label#55:0` (TEXT, "Xir"). Close 55:199 is a frame with `Icon/xmark` and "Xir" (iOS/Headline, `action/primary`); height and minWidth bound to `size/touch-min`. All six sheet instances render **67 × 44** with "Xir". Wiring: 04b Close → 04 (21:264); 08c → 08 (24:821); 08b, 09c, 06f, 06a GO_BACK. Screenshots of 08c and 06f show "✕ Xir". Note: Close's padding and gap are bound to the primitives `space/2` and `space/1` (empty scopes), not to a `layout/*` token. |
| 3 | 08c Close → 08 Error | **Confirmed** | Interaction 56:2173 on I48:2209;55:199 → 24:821. |
| 4 | 06f content clips inside the large-detent sheet; home indicator at y 746 of 780 | **Confirmed** | Sheet 72 → 852, `clipsContent` true; its Home Indicator sits at 746–780 within the sheet and is visible in the screenshot. The letter panel still runs to y ≈ 959 but is clipped by the sheet (scroll content). |
| 5 | 01s toolbar title empty | **Confirmed** | 01s title text = "" (screenshot: back chevron only). |
| 6 | New 05cn (sending) and 05csn (sent, reassure.none); 05bn Send → 05cn → 05csn → 06; Stop → 05bn | **Confirmed** | 05cn 56:2174 and 05csn 56:2185 exist. 05bn Send (46:1781) → 56:2174; 05cn AFTER_DELAY → 56:2185; 05csn AFTER_DELAY → 06 (22:407); both Stop buttons (56:2180, 56:2193) → 05bn. Copy: see the strings check below. |
| 7 | Offline / service Try again → 05c (sending) | **Confirmed** | 56:2245 (05co) and 56:2246 (05ce) → 21:476. |
| 8 | Sheet paddingTop bound | **Confirmed** | paddingTop 8 bound to `space/2`. This is a Primitives variable with empty scopes, bound directly; the other sheet paddings use the semantic `layout/*` tokens. It works, but it skips the semantic layer. |
| 9 | 08 uses the Error Card instance; tips and buttons in the slots; links kept | **Confirmed**, with a defect on the same screen | 08 now has "Error Card" as an INSTANCE (353 × 504): heading "Ma aannaan akhrin karin sawirkan." with `doc.text.magnifyingglass`, `unread.tip1`–`tip3` as Icon Rows, "Isku day mar kale" (Primary) → 04, "Ma qaadi karo sawir ka fiican" (Secondary) → 08b, "Xir" (Quiet Link) → 03. The text matches `08-error-unreadable.so.html` and strings.md 2.11. **Defect:** the 08 Top bar is filled `base/bg` (light) while its Status Bar is in the dark colour-scheme mode (light glyphs). In the screenshot the time and icons are near-invisible white on a light strip above the dark scrim. In round 1 these glyphs were already called faint; now they are illegible. |
| 10 | radius/sheet description without entities | **Confirmed** | "…read from Apple’s iOS 27 Sheet - iPhone. …": typographic apostrophe, no `&#39;`. |
| 11 | Understanding Prompt answer buttons stacked | **Wrong as rendered** | The three buttons are now 319 × 56 each in a vertical "Answers" frame, but that frame is still FIXED at 56 pt tall and the component is still 208 tall. The screenshot shows only "Haa"; "Qayb ahaan" and "Maya" are clipped out of view. The component is still not placed on any screen (Q20). |
| 12 | Contact Block gains Source axis; 08c uses Source=Allowlist with the provenance line inside the card | **Confirmed** | Set 14:187 variants: `Emphasis=Secondary, Source=Letter`, `Emphasis=Primary, Source=Letter`, `Emphasis=Primary, Source=Allowlist` (55:243). The Allowlist variant has the title, the Call button, and a "Provenance" row (`building.columns` + `picker.provenance`, iOS/Body, `text/secondary`) with no quote, matching design-system 6.16. All its spacing, radius, stroke and fill values are bound. 08c uses that variant (screenshot: the line is inside the card). There is no Secondary + Allowlist combination; 6.16 needs none. |
| 13 | Count line with lock.shield on 05b and 05bn | **Confirmed** | Both have a "Count line" frame with `Icon/lock.shield` before the text. |
| 14 | 06c letter text paragraph break | **Confirmed** | "…27.12.2026.\n\nDagpengene for denne perioden…": blank line, as in strings.md. |
| 15 | Settings "About the AI explanation" row → 06a on 10 and 10b | **Confirmed** | 56:2286 (24:1183) and 56:2287 (24:1262) → 48:2076. |
| 16 | AI-sheet symbols left to the founder / ui-designer | **Confirmed as open** | No change in the file; it remains a founder or ui-designer item. |

**New screens checked against strings.md**

| Screen | Visible text | Result |
|---|---|---|
| 05cn Processing, sending, no ID (56:2174) | "Qoraalka ayaa la dirayaa…" (`processing.sending`), "Jooji oo dib u noqo" (`processing.stop`, `stop.circle`), "Tani badanaa waxay qaadataa wax ka yar hal daqiiqo." (`processing.wait`) | **Matches strings.md.** It is identical to the existing 05c. Both show the wait line, which the 05c sending mockup (`05c-processing.so.html`) does not show; user-flows says it appears "after a few seconds". This is a minor fidelity point, not invented copy. Text styles set; fills and spacing bound. |
| 05csn Processing, sent, no ID (56:2185) | "Waa la diray. Warqaddan lambar aqoonsi lagama helin." (`processing.reassure.none`, with `paperplane`), Stop, wait line | **Matches strings.md.** Text styles set; fills and spacing bound. |

**Checklist items affected by these changes**

| # | Item | Status | What changed |
|---|---|---|---|
| 3 | Consistency | **FAIL** (narrower) | Fixed: the 01s title, the Error Card is now one component on 08, 05co and 05ce, 06f keeps its home indicator, and every sheet shows the same Close. New or remaining: the 08 status bar strip is light (`base/bg`) above the dark scrim, unlike every other overlay screen. Carried over and not touched: R32 nav titles, R31, R22. |
| 4 | Apple patterns and accessibility | **FAIL** (narrower) | Fixed: the Sheet Close is 67 × 44 with `xmark` and the word on all six sheets. New: the 08 status bar is illegible (white glyphs on `base/bg`). The Understanding Prompt still fails as rendered (two of three answers clipped), but it is not placed on a screen. Carried over: icon-only back (R7, founder); 15 pt nav titles on 09/09b/10/10b (not re-measured). Dynamic Type, RTL and dark mode: NOT VERIFIABLE (R16). |
| 5 | Grounded in docs, no invented features | **PASS for the items in this pass** | The switcher no longer changes the interface language; 06n/06e are reached as interface-language states (Flow 7a). The no-ID path now shows `processing.reassure.none`. 01s carries no ungrounded title. No invented copy on 05cn or 05csn. Still open: the AI-sheet symbol choice (founder). Not covered: explanation-language states for the switcher are not mocked, so screens.md 2.9 block 4 is not shown in the prototype at all. |

## Founder-decision round

Checked read-only on 2026-12-20 against "Founder decisions applied
(2026-12-20)" in docs/archive/figma-fixes.md and the new rows at the end of
docs/decisions.md. Method: scripts over all 40 top-level frames on page 02
(size, absolute Top bar, Status Bar, Home Indicator, Sheet and Alert bounds,
horizontal overflow), component-property reads on page 01, text reads, flow
starts, and screenshots of 02, 03, 03b, 03c, 04b, 06, 06a, 08, 10, 10c and
11. That covers all five rows. Nothing in the file was changed. The round-2
status block above is replaced by the one at the end of this section.

| # | Item | Verified? | Evidence |
|---|---|---|---|
| 1 | Every page-02 screen 402 × 874; nothing clipped or mispositioned | **Confirmed** | All **40** top-level frames are 402 × 874: the 39 screens plus the new 03c. On every screen with one, the Top bar is ABSOLUTE at (0,0), 402 wide (62 tall, or 116 where it holds the toolbar), and the Status Bar is 402 wide at (0,0). Home Indicators end at y = 874 on every screen: full-width on normal screens, inset 20/362 inside sheets. Sheets end at 874: 04b 260, 08b 228, 09c 136, 06a 292, 08c 293, and 06f 72 → 874 (large detent **802**). Alerts are centred to the pixel (offset 0,0): 09d (51,333) 300 × 208, 10c (51,251) 300 × 372, 10d (51,322) 300 × 230. 11 Privacy Cover instance = 402 × 874 at (0,0); the component (43:209) is 402 × 874. 0 visible nodes overflow horizontally on any frame. The screenshots (rows 1–5 plus 11) show no clipped or shifted element. Round-2 item: 08's Top bar is now `overlay/ink`, so the status bar reads white on dark (**fixed**). |
| 2 | AI sheet 06a rows numbered 1–4, no visible symbol | **Confirmed** | Four Icon Rows, all `Style=Step`, numbers "1"–"4", 0 visible `Icon/*` instances in any row. Copy is unchanged (`aisheet.row1`–`row4`). Screenshot shows four numbered circles. |
| 3 | Understanding Prompt on 06, 06b, 06c, 06n, 06e: placement, copy, buttons | **Confirmed** | On each, it is the last child of Content, directly after "Original Text Panel / Expanded", 24 pt below the panel and 24 pt above Done (06: panel ends 3059, prompt 3083–3427, Done 3451; same pattern on 06b, 06c, 06n, 06e). Not on 07 / 07b, which matches screens.md (block 12 of 2.9 only). Copy: SO "Tani ma kaa caawisay inaad fahanto warqadda?" / "Haa" / "Qayb ahaan" / "Maya" / "Hadda maya"; NB "Hjalp dette deg å forstå brevet?" / "Ja" / "Delvis" / "Nei" / "Ikke nå"; EN "Did this help you understand the letter?" / "Yes" / "Partly" / "No" / "Not now". All equal `feedback.*` in strings.md. Buttons: "Answers" is now HUG (192 = 3 × 56 + 2 × 12); each button is 328 × 56 and inside the instance (instance 344 tall; NB 319). The round-2 clipping is **fixed**. The node screenshot is blank because the prompt lies below the 874 frame crop, so this is structural evidence, not visual. The answers are not wired (creator says so; no answered state is designed). |
| 4 | 02 footer equals strings.md `privacy.footer` (SO) | **Confirmed** | 02 text "Brevhjelp waxaa loogu talagalay dadka waaweyn." = strings.md row 75 SO cell. Visible in the screenshot, above the privacy-policy link. |
| 5 | 03b toolbar uses the same Nav Bar style as 09/10, title intact | **Confirmed**, with a copy caveat | 03b, 03c, 09, 09b, 10 and 10b all use Nav Bar `Style=Title` with Apple toolbar `Style=Title 2 Line Left`, inside the 116 pt Top bar. Titles: 03b/03c "Kamarada", 09/09b "Warqadaha la kaydiyay", 10/10b "Dejinta", all 15 pt (the founder accepted the Apple toolbar title, R32). **Caveat:** "Kamarada" has no slot in strings.md or screens.md 2.4. The word appears only inside `denied.step2`, so the title is ungrounded copy, and it now also sits on 03c. |
| 6 | 03 and 03r: gearshape on Settings link; viewfinder outline replaces the camera circle; Quiet Link Show icon / Icon default off; no other Quiet Link changed | **Confirmed** | Quiet Link set 17:142 gains `Show icon#62:0` (BOOLEAN, default **false**) and `Icon#62:3` (INSTANCE_SWAP, default Icon/gearshape); variants stay 116 × 44. On 03 and 03r, "Dejinta" has Show icon = true and shows `Icon/gearshape` (101 × 44). Of the 9 Quiet Link instances on page 02, only those two show an icon; every other instance (e.g. "Hadda maya", "Warqadaha la kaydiyay", "Xir" on 08) has Show icon = false. Both screens have "Viewfinder outline (illustration)", a 160 × 112 frame with a dashed stroke [10, 8], and no camera circle (screenshot of 03). |
| 7 | 03c matches screens.md 2.4 "Settings link failed"; `denied.manual_heading`; Not now → 03; flow start; no duplicate flow starts | **Confirmed**, with the known doc conflict | 03c (63:2632): heading "Adigu fur barnaamijka Dejinta oo raadi Brevhjelp." = `denied.manual_heading` SO; the three numbered rows "Fur Dejinta" / "Taabo Kamarada" / "Shid" = `denied.step1`–`3`; no Primary (Open Settings) button; "Hadda maya" → 03 (19:250); toolbar back → 03. Flow start "State — camera denied, Settings link failed" → 63:2632. There are 16 flow starts with unique names and unique nodes (03b and 03c appear once each). Caveat: screens.md 2.4 says "a single **Secondary Button**, Not now"; the screen uses a Quiet Link, as 03/03b do. The creator lists this doc conflict (screens.md vs design-system 6.3) as open. |
| 8 | Docs reflect the decisions without contradicting each other | **Wrong (partly)** | Consistent: strings.md `privacy.footer` (all three languages, with a decision note); design-system line 45 (R7 exception) and 3.1 Title 2 row (toolbar title, R32); screens.md 1.2 AI-sheet row ("numbered 1–4, no symbol"); screens.md 2.9 block 12 (Q20 yes); 02 HTML footer text; user-flows (understanding question, numbered rows). **Contradictions left:** (a) screens.md 2.2 copy-slot table, line 348: `privacy.footer` is still "Brevhjelp is for adults. Made by [founder / company to confirm]."; (b) design-system "Don'ts" line 1692: "No icon-only controls" with no mention of the back-chevron exception; (c) 02 HTML review note (line 21) still says "The footer keeps the '[founder / company to confirm]' placeholder"; (d) design-system 5.2 still lists `sparkles` for the "AI explanation sheet", which now has no symbols in its rows; (e) screens.md F-5 still lists Q20 as an open founder question. Not a contradiction: the HTML mockups stay 390 × 844 by design (HTML is the reviewed source); the 402 × 874 size applies to Figma only (decisions.md). |

**Checklist items affected**

| # | Item | Status | What changed |
|---|---|---|---|
| 3 | Consistency | **FAIL** (narrower) | Fixed: one screen size across all 40 frames; one toolbar treatment on 03b, 03c, 09, 10 (R32 closed by the founder's decision); the 08 status strip now matches the other overlays. Remaining: "Not now" is a Quiet Link where screens.md 2.3/2.4 say Secondary Button (doc conflict); the "Kamarada" title has no slot; R31 not re-checked. |
| 4 | Apple patterns and accessibility | **FAIL** (narrower) | Fixed: the 08 status bar is legible; Understanding Prompt buttons are not clipped (56 pt each, stacked); the Settings link carries the gearshape with its word. Closed by founder decision: the icon-only back chevron (R7) and 15 pt toolbar titles (R32) are now the documented standard, not failures. Remaining: Dynamic Type, RTL and dark mode NOT VERIFIABLE (R16); 08's "Xir" Quiet Link is 39 × 44, which matches design-system 4.3's Quiet Link rule (44 hit area, text + 16 width) but is narrower than Apple's 44 × 44. |
| 5 | Grounded in docs, no invented features | **FAIL** (doc drift only) | The file follows the decisions. Failing: screens.md still prints the old `privacy.footer`; design-system's "No icon-only controls" line contradicts its own R7 exception; the "Kamarada" toolbar title has no copy slot. |

Overall status: NOT YET APPROVED

Failing or unverified items after the founder-decision round:

1. Doc drift (checklist 5):
   - screens.md 2.2 `privacy.footer` still has "Made by [founder / company to confirm]".
   - design-system line 1692 "No icon-only controls" ignores the R7 exception.
   - The 02 HTML review note still mentions the footer placeholder.
   - design-system 5.2 still lists `sparkles` for the AI explanation sheet.
   - screens.md F-5 still lists Q20 as open.
2. Toolbar title "Kamarada" on 03b and 03c has no strings.md / screens.md slot.
3. "Not now" style: Quiet Link on 03, 03b, 03c vs "Secondary Button" in screens.md 2.3/2.4 (docs disagree; the creator lists it as open).
4. Understanding Prompt answers are not wired, and no answered or "thanks" state is designed (`feedback.thanks` pending Q20 follow-up). The prompt was checked structurally only (below the frame crop).
5. `about.body` still carries the maker placeholder (founder: name the maker before release).
6. Carried over from round 2: Sheet Close padding/gap and Sheet paddingTop bound to Primitives (`space/1`, `space/2`), not `layout/*`; 06n/06e onward links land on Somali screens; switcher explanation-language states are not mocked (switcher is a dead control on every Result).
7. Carried over from earlier passes: R17 stand-ins (Blur Banner, Thumbnail Strip, history rows, items card, read-back card); R24 Progress Bar radius; 08b's six other sender rows and their fallback form; R31.
8. NOT VERIFIABLE in Figma: Dynamic Type, RTL and dark mode (R16); the Apple source of `radius/sheet` = 38; VoiceOver behaviour (Privacy Cover hidden, Contact Block one container, back chevron label `nav.back`).
