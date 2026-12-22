# Snapshot coverage

Every state the app can show has one row here. `tools/check_snapshots.py` compares this file
with the pictures in `SnapshotTests/References/` and with the Figma frames listed below: a
picture without a row, a row without its pictures, or a frame that nothing names is an error.

- **Tier M**: 12 pictures (Somali, Norwegian and English × light and dark × default and AX5
  text size). The main state of each screen and every guardrail state.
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
