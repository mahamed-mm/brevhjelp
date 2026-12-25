# Figma verification — Verifier pass (role 3 of 3)

Status: **NOT YET APPROVED.** Approval belongs to the founder.

- File `LahLIw3nnbtC8IWQJEDCnA`, pages `01 — Design System` (11:2) and
  `02 — UI Screens & Flow` (11:3). Verified 2026-12-20.
- Inputs: docs/archive/figma-review.md (R1–R36), docs/archive/figma-fixes.md (creator log),
  checked against CLAUDE.md, design/design-system.md, design/screens.md,
  docs/user-flows.md and design/mockups/strings.md.
- Method: read-only `use_figma` scripts (structure, bindings, component
  properties, text content), inline node screenshots of 21 of the 25 screens,
  and `get_interaction_context` on page 02 (59 interactions). Nothing in the
  file was changed. Node IDs below were current at the time of reading.
- Screens on page 02 now: 01, 02, 03, 03b, 03r, 04, 04b, 05, 05b, 05c, 06,
  06b, 06f, 07, 07b, 08, 08b, 09, 09b, 09c, 09d, 10, 10b, 10c, 10d (25).

## A. Findings: reviewer validity and creator status

"Creator accurate?" means: does the status in figma-fixes.md match what the
file shows now.

| ID | Reviewer valid? | Creator status → accurate? | Evidence (verifier) |
|---|---|---|---|
| R1 | Yes (screens.md 2.9 blocks 3 and 11, guardrail 4) | Fixed → **Yes** | Component `Original Text Panel / Expanded` (31:179) exists. One instance at the end of 06, 06b, 07 and 07b, and in 05b and 06f. 07 pill sits at y=114 directly under AI Disclosure. All five pills (21:364, 22:435, 22:580, 22:787, 22:836) → 06f (32:1189). Caveat: 06f "Xir" always returns to 06 (22:407), even when opened from 05, 06b, 07 or 07b. No collapsed/expanded variant set; no Page Marker. |
| R2 | Yes | Fixed → **Mostly** | 04 Status Bar uses the library's dark colour-scheme mode; screenshot shows white glyphs on dark. On 04b, 08b, 09c and 06f the top strip is now dimmed. On 08 the glyphs read as faint grey under the dimmed layer. |
| R3 | Yes (design-system 4.1) | Fixed → **Yes (token)** | `layout/bottom-inset` = 50 exists; bound to Body paddingBottom on 17 bodies. Caveat: on 02 the Body is 828 pt from y=62, so before scrolling the "Waan fahmay" button (bottom 840) still sits under the home indicator (818–852) on the canvas. |
| R4 | Yes | Partly → **Yes** | Still no Sheet component. Sheet bottoms: 04b 808 (44 pt gap below), 08b 760 (92 pt gap), 09c 912 (runs 60 pt past the frame; "Hadda maya" is cut off in the screenshot), 06f 1059 (the whole frame scrolls). Sheet paddingTop 8 is unbound on all four. |
| R5 | Yes (screens.md 1.3 rule 5) | Fixed → **Yes** | "Xir" in the headers of 04b (33:1247 → 04) and 09c (33:1250 → 10). Visible in the screenshots. |
| R6 | Partly. Valid for 05 and 05b. For Result, screens.md 1.3 rule 3 ("Done … pops the whole stack") supports having no back control. | Fixed for 05/05b → **Yes** | Nav Bar on 05 (back → 04) and 05b (back → 05). Results have no bar, which matches the spec. Result reached from History (saved copy) is not designed, so its Back cannot be checked. |
| R7 | Yes (design-system "never an icon without a visible label"; `nav.back`) | Unresolved — founder → **Yes** | Nav Bar set 16:131 variants still show only "􀯶" plus title. Founder decision pending. |
| R8 | Yes | Fixed → **Yes** | 19:279, 19:321, 22:843 = `iOS/Title 1`; 21:499 = `iOS/Body`. All eight Large Sentence Headings checked are Title 1. |
| R9 | Yes (screens.md 2.13, Flow 6) | Fixed → **No** | 10: row 24:1167 is Type=Value, "Warqadaha la kaydiyay / Dansan", → 09c. That part is correct. **10b: row 24:1240 (Type=Static) has props Label="Warqadaha la kaydiyay", Value="Shidan", but renders "Luqadda / Soomaali"**: the Static variant's text layers are not bound to the Label/Value properties. 10b now shows two "Luqadda" rows and no saved-letters row (screenshot). The interaction was removed correctly. |
| R10 | Yes | Fixed → **Yes** | 09d (33:1337), 10c (33:1409), 10d (33:1457) use Apple Alert instances. The copy matches strings.md `confirm.delete_all.*`, `confirm.delete_everything.*` (including `.note`) and `confirm.turn_off.*`. Wiring: 09b delete → 09d → 09b (Cancel) / 09 (Delete). 10/10b delete-all → 10c → 10 / 01 Language Select. 10b turn-off → 10d → 10b / 10. Note: the alerts sit on a plain scrim, not over the screen that opened them. |
| R11 | Yes (screens.md 2.3 "Back from Settings and History"; 2.4 "Not now → Camera Primer"; Flow 6) | Partly → **Incomplete** | 03r (33:1307) exists: Saved letters → 09b, Dejinta → 10b, Scan → 04. Back from 09, 09b and 10b → 03r. Flow start "Returning user" = 03r. **Not in the creator's remaining list:** 06b "Kaydi warqaddan" (22:720) has no interaction (R11d). **03b, 06b, 07 and 07b have zero inbound links and no flow start, so they cannot be reached in the prototype (R11e).** 08 is reachable only by tapping the Blur Banner. Sender-picker rows and history rows are still dead, as the log says. |
| R12 | Yes | Partly → **Yes** | Added: 06f, 03r, 09d, 10c, 10d. Absent as listed: Processing offline/server error/sent; Redaction none-found; Text Review uncertain; 06c no-deadline; Result NB and EN (needed for CLAUDE.md Gate 6 "one NB + one EN"); AI explanation sheet; sender contact card; Camera Denied manual fallback; Privacy Cover; Language Select from Settings; saved-copy Result. Not checked: the claim that these exist on the "Phase 6 mockups" page (out of scope). |
| R13 | Yes | Fixed → **Mostly** | 07b now has Language (33:1260), heading, sender/type line, Card, Deadline Banner Uncertain, "What the letter says" (33:1270), Contact Block Primary, Official Link Row (33:1292), Expanded panel, Done. **Order differs from screens.md 2.10 B:** "What the letter says" (y 1003) comes before Contact Block (y 1522). The spec puts it as block 10, after the Official Link Row. |
| R14 | Yes | Fixed → **Yes** | Panel text in 05b, 06, 06b, 07, 07b and 06f is identical (578 chars). It contains "1 180 kroner", the meldekort paragraph, "Du har rett til å klage", the phone sentence and "Med vennlig hilsen". Every «…» quote on 06 (6), 06b (6), 07 (1) and 07b (3) appears verbatim in it (script check, 0 missing). |
| R15 | Yes | Fixed → **Yes** | Icon Row Style=Step now has number + icon slot. 03b screenshot shows gearshape, camera and switch.2 on steps 1–3. |
| R16 | Yes (design-system 12) | Unresolved — scope → **Yes** | No AX or RTL frames on page 02. docs/archive/phase6-verification.md exists (HTML evidence, not checked in this pass). |
| R17 | Yes | Partly → **Yes** | Only the Expanded panel was componentised. Local stand-ins remain: Error Card 24:838, Blur Banner 21:283, Thumbnail Strip 21:314, 3 History rows (24:1024/1032/1046), 4 sheets, 3 "What the letter says" frames, 3 read-back frames, 06b "Contact (uncertain)", 2 Camera circles, the hand-built 03/03r top bar. No Privacy Cover, Understanding Prompt or Confirm Sheet component. |
| R18 | Yes | Fixed → **Partly** | No text layer on page 01 contains `&#39;`/`&amp;` (0 found). **Settings Row 14:220 description reads "Apple&amp;#39;s … &amp;#39;Toggle - Switch&amp;#39;", so a literal entity is still stored.** Seven more descriptions (Nav Bar, Quiet Link, Source Quote, AI Disclosure, Language Switcher, Empty State, Progress Bar) read back with `&#39;`. That may be API escaping, but no description reads back a raw apostrophe. Check in the Figma UI. |
| R19 | Yes | Fixed (text) → **Yes** | 05b reads "Waxaan saarnay 1 lambar aqoonsi." No `lock.shield` icon, as the log says. |
| R20 | Yes | Fixed → **Mostly** | Count line "2 bog ilaa hadda." and "Bilow mar kale" as Secondary with arrow.counterclockwise are present (screenshot). The layer is still named "Sheet (large detent)" (21:309), and its top at y=202 is not a medium detent. |
| R21 | Yes | Fixed → **Yes** | The 08 card header uses Icon/doc.text.magnifyingglass (screenshot and instance list). |
| R22 | Yes. Its point that screens.md and design-system disagree on "Not now" is correct. | Not addressed → **Yes** | 03 screenshot: "Dejinta" has no gearshape, the illustration is a camera in a circle, "Hadda maya" is a Quiet Link, and the top bar is hand-built (19:271). |
| R23 | Yes | Unresolved — founder → **Partly** | The placeholder is visible on 02 (screenshot). The log does not mention the second half: 02 still has no Back to Language Select (screens.md 1.2 allows it). |
| R24 | Yes | Partly → **Yes** | Thumbnail radii are bound (only 04 "Letter in view" 21:282, r=4, is unbound on page 02). Progress Bar 16:132 radius 3 is unbound. |
| R25 | Yes | Fixed → **Yes** | Option Row variants are all 56 pt. |
| R26 | Yes | Not addressed → **Yes** | Option Row = Unselected/Selected/Navigate; Settings Row has no Pressed/Disabled; there are no focus variants. |
| R27 | Yes | Not addressed → **Yes** | Confidence Badge has only Type; Contact Block has only Title + Emphasis; Deadline Banner has only Date + Show letter-date quote. The 07b Uncertain banner 22:851 still carries Date=23.01.2027 and Show letter-date quote=true. |
| R28 | Yes | Not addressed → **Yes** | The six styles are unchanged; only Body is 17/22. |
| R29 | Yes | Partly → **Yes** | The Spacing collection has 19 variables; `layout/bottom-inset` is the only addition. |
| R30 | Yes | Not addressed → **Yes** | 10 screenshot: Language, Saved letters, Support, Privacy, About AI, About, then Delete all data last. No leading icons, no version line. |
| R31 | Yes | Not addressed → **Yes** | 01 Actions bottom at y=546 (mid-screen); 03, 03b, 03r and 09b at 768. |
| R32 | Yes | Unresolved — founder → **Yes** | 03b, 05 and 05b use a centred inline title. 09, 09b, 10 and 10b use a leading title at **15 pt**. |
| R33 | Yes | Fixed → **Yes, with a new defect** | Annotation 34:1399 is outside the frame. "Avbryt" (34:1400) → 03. **New:** "Avbryt" uses `action/primary` #5B4A8A on the #2A2622 scanner background, about **2.0:1** (computed), below 4.5:1. It is also placed top-centre. |
| R34 | Yes | Partly → **Yes** | Labels are renamed ("Row label / 4 Errors and fallback", "… / 5 Saved letters …"). Result row ends at y 3464 and row 4 starts at 5419, so the gap remains. No flow arrows. |
| R35 | Yes | Unresolved — founder → **Yes** | Status Bar prop iPhone="iPhone 18 Pro" on every screen; the header says "iPhone 16, 393 × 852". |
| R36 | Yes | Fixed → **Yes** | Cover text cites the 73-pair computation and points to docs/decisions.md and design-system 2.5. docs/decisions.md line 67 records the 73-pair check. Apple's toggle is no longer used on any screen. |

**Disagreements.** The creator's status is wrong for R9 (10b renders the
wrong row). It is overstated for R18 (Settings Row description) and
incomplete for R11 (06b Keep is still dead, and 03b, 06b, 07 and 07b cannot
be reached). R13, R20, R2 and R3 are "Fixed" with residual defects. The
reviewer is partly wrong on R6: Result screens without back are consistent
with screens.md 1.3 rule 3.

**New issues found by the verifier**

- V1: 10b saved-letters row renders "Luqadda / Soomaali". The Settings Row
  Static variant does not wire its text to its properties.
- V2: 06f Close always goes to 06, whatever screen opened the sheet.
- V3: Scanner "Avbryt" contrast is about 2.0:1.
- V4: The page 02 header says the returning flow starts at 03; it starts
  at 03r.
- V5: 03 and 03b "Hadda maya" and 02 "Siyaasadda asturnaanta" have no
  interaction.

## B. Final checklist

| # | Item | Result | Evidence |
|---|---|---|---|
| 1 | Both pages exist and are clearly named | **PASS** | Pages `01 — Design System` (11:2) and `02 — UI Screens & Flow` (11:3). Two other pages exist (Phase 6 mockups, Import tests) and are out of scope. |
| 2 | Design system editable and reusable; screens propagate foundation changes | **FAIL** (foundations pass; component coverage fails) | **Variables:** 4 collections. Primitives: 40, empty scopes. Color: 38, Light/Dark. Spacing: 19, layout/* scoped GAP. Shape & Size: 12, CORNER_RADIUS/WIDTH_HEIGHT/STROKE_FLOAT. **Styles:** 6 text styles (SF Pro), 1 effect style (Elevation/Sheet). The effect is used 5 times, hard-coded 0 times. **Components:** 13 component sets with variants and properties, plus 50 standalone components (43 icons). **Screens:** 0 main components on page 02; 200 top-level instances (146 local, 54 Apple library). **Text style use:** 72 of 72 screen-level text nodes (100%); 211 of 257 text nodes inside instances. **Solid fills bound:** 137 of 137 (100%); strokes 20 of 20 (100%). **Auto layout:** 151 of 155 frames have every non-zero gap/padding bound; the 4 exceptions are sheet paddingTop=8. Corner radii 22 of 23 bound. **Hard-coded or local stand-ins:** about 22 local frames replace spec components (R17 list). The Progress Bar radius is unbound. The Settings Row Static variant is broken (V1), so overrides do not propagate. |
| 3 | Consistent spacing, sizing, typography, layout, component use | **FAIL** | Headings are now consistent (R8). Remaining inconsistencies: four sheet geometries (R4); two nav-title treatments, one at 15 pt (R32); 01 button placement (R31); 03 and 03r hand-built top bars vs the Nav Bar elsewhere (R22); "Not now" as a Quiet Link vs the spec's Secondary (R22); 07b block order (R13). |
| 4 | Apple iOS patterns and accessibility | **FAIL** | Touch targets: 0 interactive instances under 44 pt (PASS). Text at least 17 pt: 4 user-facing nav titles at 15 pt on 09, 09b, 10 and 10b (FAIL). The 25 nodes at 17.67 pt are status-bar clocks. Status bars: 04 is fixed; 08 glyphs are faint under the scrim. Contrast: "Avbryt" about 2.0:1 (FAIL). Back control is icon-only, against design-system rule (R7, founder). Sheets are not bottom-anchored and 09c is cut off (R4). States are not colour-only: badge, option row and switcher pass; the saved-letters setting now uses words. No Dynamic Type, RTL or dark frames (R16); not verifiable in Figma. |
| 5 | Grounded in product docs; nothing invented | **PASS** | Every screen traces to screens.md 1.2/2.x or user-flows: 03r = Camera Primer with the History link (Flow 6 step 4); 06f = Full text viewer; 09d/10c/10d = Confirm dialogs (1.2); 04 Avbryt = system scanner; 08 "Ma qaadi karo sawir ka fiican" = 2.11; 09b "Lama hubo" tag = Flow 6 step 5. No untraceable feature was found. The duplicate "Luqadda" row on 10b is a defect (V1), not a feature. Gaps are omissions (R12), not inventions. |
| 6 | Review and verification passes done; every finding addressed or explicitly unresolved | **PASS** (coverage) | figma-review.md has 36 findings. figma-fixes.md has 36 rows (R1–R36, none missing): 15 Fixed, 7 Partly, 5 Unresolved, 7 Not addressed, plus R6 "Fixed for 05/05b" and R19 "Fixed (text)". This file is the verification pass. Status accuracy is a separate matter: R9 is wrong and R11/R18 are incomplete (section A). |

## Prototype

Flow starts: "First launch" → 01 (19:139); "Returning user — scan a letter"
→ 03r (33:1307). There are 59 interactions; every destination exists.

| Screen | Interactions (trigger → destination) |
|---|---|
| 01 | Sii wad → 02 |
| 02 | Waan fahmay → 03 |
| 03 | Dejinta → 10; Sawir warqad → 04 |
| 03b | Back → 03; Fur Dejinta → 03 (stand-in for the iOS Settings round trip) |
| 03r | Saved letters → 09b; Dejinta → 10b; Sawir warqad → 04 |
| 04 | Avbryt → 03; Blur Banner → 08; Shutter → 04b |
| 04b | Xir → 04; Dhammaatay → 05; Ku dar bog → 04; Bilow mar kale → 04 |
| 05 | Back → 04; pill → 06f; Haa → 05b; Maya → 04 |
| 05b | Back → 05; Jump to Send → scroll to 21:463; Send → 05c; Back button → 05 |
| 05c | After delay → 06; Stop → 05b |
| 06 | pill → 06f; Done → 03; Keep → 09c |
| 06b | pill → 06f; Done → 03 |
| 06f | Xir → 06 (always) |
| 07 | pill → 06f; Scan again → 04; Done → 03 |
| 07b | pill → 06f; Done → 03 |
| 08 | Try again → 04; Better photo → 08b; Xir → 03 |
| 08b | Xir → 08 |
| 09 | Back → 03r |
| 09b | Back → 03r; Tirtir dhammaan → 09d |
| 09c | Xir → 10; Shid kaydinta → 10b; Hadda maya → 10 |
| 09d | Ka noqo → 09b; Tirtir dhammaan → 09 |
| 10 | Back → 03; Saved letters (Off) → 09c; Delete all data → 10c |
| 10b | Back → 03r; Turn off and delete → 10d; Delete all data → 10c |
| 10c | Ka noqo → 10; Tirtir → 01 |
| 10d | Ka noqo → 10b; Tirtir oo dami → 10 |

**Matches user-flows.md:** Flow 1 (01 → 02 → 03). The core scan loop
(Flow 2, 03 → 04 → 04b → 05 → 05b → 05c → 06). Flow 6 confirms and
delete-everything → Language Select. Settings Off → explanation sheet →
On. Camera Primer (history on) → History.

**Unreachable screens** (no inbound link, no flow start): **03b, 06b, 07,
07b.** 08 is reachable only through the Blur Banner hotspot.

**Dead ends and dead controls:**

- 02 Privacy-policy link.
- 03 and 03b "Hadda maya" (spec: 03b Not now → 03).
- 06b "Kaydi warqaddan" (spec → 09c).
- 08b's seven sender rows (contact card not designed).
- 09b's three history rows (saved-copy Result not designed).
- On 10 and 10b: the Language row (→ Language Select from Settings, not
  designed), Support, Privacy, About AI and About.
- Language Switcher on 06, 06b and 07b (no NB/EN states).
- Contact Block and Official Link Row hand off to the system; acceptable
  with no destination.

**Wrong returns:**

- 06f Xir always → 06 (wrong from 05, 06b, 07 and 07b).
- 09c Xir and Hadda maya → 10, also when the sheet was opened from 06 Keep
  (Flow 6 diagram allows Not now → Settings, but Close from Result should
  return to Result).

Not verified: prototype playback (transitions, scroll and delay behaviour
were read, not run), dark mode, Dynamic Type, VoiceOver, RTL.

## Re-verification after creator fixes (round 2)

Re-checked read-only on 2026-12-20, the same way as before: scripts,
screenshots of 10b and 04, and `get_interaction_context` on page 02 (now
61 interactions). Sections A, B and Prototype above describe round 1 and
are left unchanged.

| # | Creator claim | Verified? | Evidence |
|---|---|---|---|
| 1 | Settings Row Static text bound to Label/Value; 10b shows "Warqadaha la kaydiyay / Shidan" (R9, V1) | **Yes, fixed** | In variant `Type=Static` of 14:220, text "Label" references `Label#14:38` and "Value" references `Value#14:44`. Instance 24:1240 renders "Warqadaha la kaydiyay" / "Shidan". In the 10b screenshot, Luqadda appears once and the second row reads "Warqadaha la kaydiyay … Shidan" with no chevron. |
| 2 | No `&#39;`/`&amp;#39;` in descriptions; ’ used; Settings Row description restored (R18) | **Yes, fixed** | 0 entity matches in component and component-set descriptions on page 01, in all variable descriptions, and in text-style and effect-style descriptions. 0 matches in page-01 text layers. 8 descriptions contain U+2019. No non-icon component has an empty description. The Settings Row description is present ("…Apple’s iOS 27 Toggle - Switch…"). |
| 3 | 06f Xir, 09c Xir, 09c Hadda maya, 08b Xir, 03b Hadda maya use GO_BACK (V2, part of V5) | **Yes** | Interactions 38:1391 (32:1197, 06f), 38:1392 (33:1250, 09c), 38:1393 (24:1123, 09c), 38:1394 (24:911, 08b) and 38:1395 (19:342, 03b) are all ON_CLICK → GO_BACK. Caveat: 03b has no inbound link, only a flow start. When the prototype starts at 03b, GO_BACK has no history, so "Hadda maya" does nothing there. Spec 2.4 says Not now → Camera Primer. |
| 4 | 06b "Kaydi warqaddan" → 09c (R11d) | **Yes** | Interaction 38:1396: 22:720 → 24:1060. |
| 5 | Flow starts for 03b, 08, 06b, 07, 07b (R11e) | **Yes** | `flowStartingPoints` has 7 entries: First launch → 19:139; Returning user → 33:1307; "State — camera permission denied" → 19:293; "State — unreadable photo" → 24:821; "State — result, medium confidence" → 22:552; "State — low confidence A (not sure)" → 22:728; "State — low confidence B (partial)" → 22:808. Every one of the 25 screens is now reachable. |
| 6 | Scanner "Avbryt" uses overlay/ink-text on overlay/ink (V3) | **Yes, fixed** | 34:1400 text fill is bound to `overlay/ink-text` (#F8F6F3). The 04 frame fill is bound to `overlay/ink` (#2A2622). Computed WCAG ratio: L(fg) ≈ 0.923, L(bg) ≈ 0.020, so **≈ 13.9:1** (needs 4.5:1). The screenshot shows white "Avbryt". It is still placed top-centre rather than where VisionKit puts it; this is a minor fidelity point, not a failure. |
| 7 | 07b block order (R13) | **Yes, fixed** | Content order in 07b: AI Disclosure → Original Text Pill → Language (Switcher) → heading "Waxaan fahannay cidda soo dirtay…" → Sender and type → Card → Deadline Banner (Uncertain) → Contact Block → Official Link Row → What the letter says → Original Text Panel / Expanded, then Actions with one Done button. This matches screens.md 2.10 B blocks 1–12 exactly; the Language Switcher (block 3) sits before the heading (block 4), as the spec says. |
| 8 | 04b sheet renamed "Sheet"; header names 03r and the state flows (R20 name, V4) | **Yes** | 04b frames are "Sheet" (21:309), "Sheet content" and "Sheet header". The page-02 header now reads "'Returning user — scan a letter' starts at 03r (saved letters on)" and mentions the state flow starts. 04b's sheet top is still at y=202, which is taller than a medium detent (R20 remains minor). |

**Findings now closed in the file:** R9, R13 and R18. V1, V2, V3 and V4 are
also closed. R11 is closed for (d) Keep and (e) reachability; (a)–(c) were
already done or remain as listed below.

**Checklist re-count (only items these changes touch)**

- **Item 2 (design system reusable): still FAIL.** V1 is fixed: the Settings
  Row Static variant now propagates overrides. Descriptions are clean. The
  failure stands on the about 22 local stand-ins for spec components (R17),
  the unbound Progress Bar radius (R24) and the unbound sheet paddingTop on 4
  sheets (R4). Foundation metrics are unchanged: 100% of screen text styled,
  100% of solid fills and strokes bound.
- **Item 3 (consistency): still FAIL.** 07b order (R13) is fixed. Still
  failing: sheet geometry (04b gap below, 08b 92 pt gap, 09c runs past the
  frame; R4), two nav-title treatments (R32), 01 button placement (R31), and
  the hand-built 03/03r top bar plus the "Not now" style (R22).
- **Item 4 (iOS patterns and accessibility): still FAIL.** The "Avbryt"
  contrast now passes (≈ 13.9:1), and 10b states the saved-letters setting
  in words. Still failing: 15 pt nav titles on 09, 09b, 10 and 10b;
  icon-only back control (R7, founder); 09c sheet cut off and sheets not
  bottom-anchored (R4). Dynamic Type, RTL and dark mode remain NOT
  VERIFIABLE (no frames, R16).
- **Prototype:** no unreachable screens remain. Remaining dead controls:
  - 02 privacy-policy link
  - 03 "Hadda maya"
  - 08b's seven sender rows
  - 09b's three history rows
  - the Language, Support, Privacy, About AI and About rows on 10 and 10b
  - the Language Switcher on the result screens

  03b "Hadda maya" does nothing when 03b is entered from its flow start.

## Overall status

**NOT YET APPROVED.** Approval is the founder's. Failing or unverified items
after round 2:

1. Checklist 2: FAIL. About 22 local component stand-ins (R17), Progress
   Bar radius unbound (R24), sheet paddingTop unbound (R4).
2. Checklist 3: FAIL. Sheet geometry (R4), nav-title treatments (R32),
   01 button placement (R31), hand-built 03/03r top bar and "Not now" style
   (R22).
3. Checklist 4: FAIL. 15 pt nav titles; icon-only back (R7, founder); 09c
   sheet cut off and sheets not anchored (R4). Dynamic Type, RTL and dark
   mode are NOT VERIFIABLE (R16).
4. Prototype dead controls: the list above. 03b "Not now" has no effect from
   its flow start.
5. Missing inventory states (R12), including the NB and EN Result required
   by Gate 6, the AI explanation sheet, Processing errors, 06c, the
   saved-copy Result, the sender contact card, Language Select from Settings
   and Privacy Cover.
6. Founder decisions open: R7, R23 (placeholder; 02 still has no Back to
   Language Select), R32, R35, R4 Sheet approach, R22 "Not now" doc
   conflict, R16 scope.
7. Minor and open: R3 (02 button under the home indicator before scrolling),
   R20 (sheet height is not a medium detent), R26, R27, R28, R29, R30, R34
   (canvas gap, no flow arrows).
