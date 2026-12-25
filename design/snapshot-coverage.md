# Snapshot coverage

Every state the app can show has one row here. `tools/check_snapshots.py` compares this file
with the pictures in `SnapshotTests/References/` and with the Figma frames listed below: a
picture without a row, a row without its pictures, or a frame that nothing names is an error.

- **Tier M**: 9 pictures (light, dark, and light at the AX5 text size, each in Somali, Norwegian
  and English). The main state of each screen and every guardrail state. Dark at AX5 is not
  drawn since 25 December 2026: the dark colours and the large layout each have a picture.
- **Tier S**: 3 pictures (Somali light, Somali dark, Somali light at AX5).
- **Tier 1**: 1 picture (Somali light at the default size). `rtl.` forces right-to-left
  layout, `contrast.` turns on Increase Contrast.
- **—** in the Figma column: `screens.md` defines the state and Figma has no frame for it.
- `components.<name>` shows one component in its states. `code-map.md` names the Figma component
  it is compared with, which is not a screen frame.

One `snapshot("<state id>", .<tier>)` call in `SnapshotTests/` makes the pictures of a state, and
the checker compares its tier with the row. A screen that is too high and does not scroll fails;
only a state id that starts with `components.` may be higher than a screen. Ids that start with
`test.` belong to the helper's own tests and never stand here.

The pictures show the running example of `design/mockups/strings.md` and nothing else.

In a picture higher than 2,730 pt, such as a long screen at AX5, the glass of the system's
navigation bar is missing and its back button is white. That is a limit of the drawing method,
not of the app: compare the bar in the default-size picture.

## States

| State id | Figma | Tier |
|---|---|---|
| `lang.first` | 19:139 | M |
| `lang.settings` | 48:2302 | S |
| `promise` | 19:183 | M |
| `primer.first` | 19:250 | M |
| `primer.returning` | 33:1307 | S |
| `primer.camera_on` | — | S |
| `denied.manual` | 63:2632 | M |
| `denied.link` | 19:293 | S |
| `pages.one` | 21:292 | M |
| `pages.several` | — | S |
| `pages.soft_cap` | — | S |
| `pages.reading` | — | S |
| `review.found` | 21:342 | M |
| `review.check_this` | 46:1711 | S |
| `review.not_found` | 46:1711 | S |
| `fulltext.live` | 32:1189 | S |
| `fulltext.saved` | — | S |
| `redact.found` | 21:403 | M |
| `redact.none` | 46:1767 | S |
| `sending.some` | 21:476 | M |
| `sending.none` | 56:2174 | S |
| `sent.some` | 46:1826 | S |
| `sent.none` | 56:2185 | S |
| `sending.error` | 46:1898 | S |
| `unread.first` | 24:821 | M |
| `unread.second` | — | S |
| `picker.list` | 24:886 | S |
| `picker.contact` | 48:2206 | S |
| `picker.fallback` | — | S |
| `result.found` | 22:407, 44:1463, 44:1627 | M |
| `result.absolute` | — | S |
| `result.medium` | 22:552 | S |
| `result.not_found` | 48:1911 | M |
| `result.no_contact` | — | S |
| `result.no_link` | — | S |
| `result.no_sender` | — | S |
| `result.saved_on_arrival` | — | S |
| `result.saved_copy` | — | S |
| `result.expl_nb` | 70:2356 | S |
| `result.expl_en` | 70:2535 | S |
| `result.prompt_thanks` | — | S |
| `result.ai_sheet` | 48:2076 | M |
| `low.a` | 22:728 | M |
| `low.a.no_contact` | — | S |
| `low.a.unknown_sender` | — | S |
| `low.a.saved` | — | S |
| `low.b` | 22:808 | M |
| `low.b.no_contact` | — | S |
| `history.empty` | 24:943 | S |
| `history.list` | 24:986 | M |
| `history.sheet` | 24:1060 | S |
| `settings.off` | 24:1125 | M |
| `settings.on` | 24:1198 | S |
| `settings.support` | — | S |
| `settings.policy` | — | S |
| `settings.ai_info` | — | S |
| `settings.about` | — | S |
| `cover` | 48:2188 | S |
| `rtl.result.found` | — | 1 |
| `rtl.low.b` | — | 1 |
| `rtl.settings.off` | — | 1 |
| `contrast.result.medium` | — | 1 |
| `contrast.promise` | — | 1 |
| `contrast.history.list` | — | 1 |
| `components.primary_button` | — | S |
| `components.secondary_button` | — | S |
| `components.quiet_link` | — | S |
| `components.sentence_heading` | — | S |
| `components.sheet_header` | — | S |
| `components.icon_row` | — | S |
| `components.option_row` | — | S |
| `components.card` | — | S |
| `components.settings_row` | — | S |
| `components.empty_state` | — | S |
| `components.screen_scaffold` | — | S |
| `components.source_quote` | — | S |
| `components.deadline_banner` | — | S |
| `components.confidence_badge` | — | S |
| `components.letter_text` | — | S |
| `components.letter_text_pill` | — | S |
| `components.read_back_row` | — | S |
| `components.contact_block` | — | S |
| `components.link_row` | — | S |
| `components.disclosure_line` | — | S |
| `components.language_switcher` | — | S |
| `components.language_sheet` | — | S |
| `components.send_progress` | — | S |
| `components.reading_progress` | — | S |
| `components.error_card` | — | S |
| `components.error_card_over_screen` | — | S |
| `components.error_sheet` | — | S |
| `components.thumbnail_strip` | — | S |
| `components.understanding_prompt` | — | S |

## Frames without a picture

| Figma | Reason |
|---|---|
| 21:264 | The document scanner is Apple's own screen (VisionKit). |
| 46:1846 | The offline state was dropped: the app cannot know that nothing was sent (V-G). |
| 33:1337 | A system alert (R4). Its text is checked in the UI tests. |
| 33:1409 | A system alert (R4). Its text is checked in the UI tests. |
| 33:1457 | A system alert (R4). Its text is checked in the UI tests. |

## Figma frames

The 42 screen frames of page `02 — UI Screens & Flow` (`11:3`), read on 2026-12-22.

| Figma | Name |
|---|---|
| 19:139 | 01 Language Select |
| 48:2302 | 01s Language Select — from Settings |
| 19:183 | 02 Privacy Promise |
| 19:250 | 03 Camera Primer |
| 19:293 | 03b Camera Denied |
| 63:2632 | 03c Camera Denied — Settings link failed |
| 33:1307 | 03r Camera Primer — returning (saved letters on) |
| 21:264 | 04 Scanner (system — VisionKit) |
| 21:292 | 04b More pages? (sheet) |
| 21:342 | 05 Text Review |
| 21:403 | 05b Redaction Preview |
| 46:1767 | 05bn Redaction Preview — no ID number found |
| 21:476 | 05c Processing (sending) |
| 46:1898 | 05ce Processing — service error |
| 56:2174 | 05cn Processing — sending (no ID number found) |
| 46:1846 | 05co Processing — offline (nothing left the phone) |
| 46:1826 | 05cs Processing — sent, waiting |
| 56:2185 | 05csn Processing — sent (no ID number found) |
| 46:1711 | 05t Text Review — check this / not found |
| 22:407 | 06 Result |
| 48:2076 | 06a About the explanation (AI sheet) |
| 22:552 | 06b Result — medium confidence |
| 48:1911 | 06c Result — no deadline found |
| 44:1627 | 06e Result — English (en) |
| 32:1189 | 06f Full letter text (sheet) |
| 44:1463 | 06n Result — Norsk (nb) |
| 70:2535 | 06xe Result — explanation in English (Somali UI) |
| 70:2356 | 06xn Result — explanation in Norsk (Somali UI) |
| 22:728 | 07 Result — low confidence A (not sure) |
| 22:808 | 07b Result — low confidence B (partial) |
| 24:821 | 08 Error — unreadable photo |
| 24:886 | 08b Sender picker (sheet) |
| 48:2206 | 08c Sender picker — contact card (NAV) |
| 24:943 | 09 Saved letters — empty |
| 24:986 | 09b Saved letters — list |
| 24:1060 | 09c Saved letters — turn on (sheet) |
| 33:1337 | 09d Confirm — delete all saved letters |
| 24:1125 | 10 Settings |
| 24:1198 | 10b Settings — saved letters on |
| 33:1409 | 10c Confirm — delete everything |
| 33:1457 | 10d Confirm — turn off saving |
| 48:2188 | 11 Privacy Cover (app sent to background) |

## Compared with Figma, 24 December 2026

One look at each state beside its Figma frame, on the pictures of commit 9d60e8d
(`ui-review-1.md` and `ui-review-2.md` of Phase 10). "DS" is `design-system.md`. A state
without a frame could still be judged `match`: the same app, finished. The `components.*`
pictures were not compared. Longer texts stood closer in every picture than in Figma; that
is changed (P207).

The pictures were taken anew after this, on 24 December at 23:55 (commit b7904a0): 353 of 411
changed, in every state except `lang.first`, `cover` and some of the `components.*`. Most changes
come from the line spacing (P207), the touch area of the Back button, and Close and Cancel (F14).

56 pictures at the largest text size were taken once more on 25 December (commit 693de3d), after
the paragraphs of the letter got a wider gap there (P221).

| State id | Verdict | Ruling or document, and what became of a difference |
|---|---|---|
| `lang.first` | accepted | DS 6.4 (symbol and headings), 4.1 (bottom margin) |
| `lang.settings` | accepted | DS 6.4 |
| `promise` | difference | Somali: the policy link lay under the button. Fixed: 8 pt above and below the rows (P184). Also accepted: Back (screens.md 2.2), shield on row 1 (DS 5.2) |
| `primer.first` | accepted | the hint stands above the sentence (P90); DS 6.2, 4.1. "Not now" has since gone (P195) |
| `primer.returning` | accepted | the links on their own line, with symbols (DS 5.2) |
| `primer.camera_on` | not compared | no frame |
| `denied.manual` | accepted | symbol in the circle, then number (P48). Since then: a new heading (P194) and a gear on step 1 (P196) |
| `denied.link` | accepted | as `denied.manual` |
| `pages.one` | accepted | "Cancel" instead of "Xir" (P109); count and photo before the instruction (screens.md 2.5) |
| `pages.several` | not compared | no frame |
| `pages.soft_cap` | not compared | no frame |
| `pages.reading` | not compared | no frame |
| `review.found` | accepted | values not bold (DS 6.7); date written out (R12) |
| `review.check_this` | accepted | as `review.found`; the badge is a little lower |
| `review.not_found` | accepted | as `review.found`; "Not found" as plain text (DS 6.7) |
| `fulltext.live` | accepted | panel heading, edge and photo (DS 6.14, P108); paragraphs 12 pt apart (DS 3.2) |
| `fulltext.saved` | not compared | no frame |
| `redact.found` | accepted | DS 6.2, 6.14; order of screens.md 2.7 |
| `redact.none` | accepted | as `redact.found` |
| `sending.some` | accepted | Stop does not move (P111); the bar moves (DS 6.18) |
| `sending.none` | accepted | as `sending.some` |
| `sent.some` | accepted | as `sending.some` (P111) |
| `sent.none` | accepted | as `sent.some` |
| `sending.error` | accepted | card padding and shadow (DS 6.19, 4.4) |
| `unread.first` | accepted | DS 6.19; the card is about 30 pt higher |
| `unread.second` | not compared | no frame |
| `picker.list` | accepted | the chevron is level with the first line |
| `picker.contact` | accepted | website only, no number yet (R5) |
| `picker.fallback` | not compared | no frame |
| `result.found` | accepted | dates written out (R12), DS 6.2, 6.11, 6.14, 6.17, 6.24. Lines and paragraphs since changed to Figma's air (P207) |
| `result.absolute` | match | DS 6.8 |
| `result.medium` | accepted | DS 6.7, 6.16, 4.1 |
| `result.not_found` | accepted | as `result.found` |
| `result.no_contact` | match | screens.md 2.9 |
| `result.no_link` | match | — |
| `result.no_sender` | difference | nothing said that the sender is unknown. Fixed: the "From" row with "Not found" (P186) |
| `result.saved_on_arrival` | match | — |
| `result.saved_copy` | match | — |
| `result.expl_nb` | accepted | as `result.found` |
| `result.expl_en` | accepted | as `result.found` |
| `result.prompt_thanks` | match | DS 6.24 |
| `result.ai_sheet` | difference | the sheet had full height. Fixed: as high as its text (P188) |
| `low.a` | accepted | date written out (R12), DS 6.17 |
| `low.a.no_contact` | match | — |
| `low.a.unknown_sender` | match | since then the "From" row with "Not found" (P186) |
| `low.a.saved` | match | no "Scan again" (P174) |
| `low.b` | accepted | as `result.found` |
| `low.b.no_contact` | match | — |
| `history.empty` | accepted | DS 6.22 |
| `history.list` | accepted | DS 6.7, screens.md 2.12, dates (R12), a row without sender and type (P157) |
| `history.sheet` | accepted | "Not now" as a button with an arrow (screens.md 2.13, DS 5.1, 6.5) |
| `settings.off` | accepted | DS 6.23 |
| `settings.on` | accepted | DS 6.23, 6.2 |
| `settings.support` | difference | asks for support and offers only "No thanks". The title moved to the top bar (P188); whether to hide the page is open for the founder (Gate 10 list) |
| `settings.policy` | difference | title in the page. Fixed: in the top bar (P188) |
| `settings.ai_info` | difference | as `settings.policy`; fixed (P188) |
| `settings.about` | difference | as `settings.policy`; fixed (P188). The maker's name is still missing (R13) |
| `cover` | match | — |
| `rtl.result.found` | not compared | no frame |
| `rtl.low.b` | not compared | no frame |
| `rtl.settings.off` | not compared | no frame |
| `contrast.result.medium` | not compared | no frame |
| `contrast.promise` | not compared | no frame |
| `contrast.history.list` | not compared | no frame |
