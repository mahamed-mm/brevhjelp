# Accessibility review, Phase 10 (before Gate 10)

Reviewed: branch `phase-10` at 9d60e8d, 2026-12-24. Reviewer: accessibility-reviewer.
One pass, reading only. I ran no tests, no simulator and no VoiceOver.

## 1. Verdict

**0 blockers, 9 majors, 9 minors.** No screen stops a user from finishing, as far as pictures and
code can show. The accessibility condition of Gate 10 ("no blocker") is met.

The majors have three themes:

- **Slow taps.** The locks stop quick double taps. They do not stop a second tap after about 0.6 s.
- **Distance.** At the largest text the deadline, the "not sure" heading and the Scan button are
  below the first screen.
- **Silence.** Some steps do not say what happened or what will be lost.

Fix M1 and M2 first. M1 can delete letters. M2 can make a date look like another date.

## 2. What I looked at

| What | How much |
|---|---|
| Pictures at AX5 | All 167, ticked off in section 6 |
| Dark | 48 at AX5 (in the 167), and 13 at normal size |
| Increase Contrast | All 3 |
| Right-to-left | All 3 |
| Normal size, light | 9, to judge an AX5 finding |
| Code | All of `App/Screens`, `App/DesignSystem/Components`, `RootView`, `TapLock`, `AppModel`; the text views in `PrivacyUI` |
| Rulings | P1 to P183 and the "final wave" lines. Known points are left out, unless I judge them more serious |

Limits of this review:

- Long pictures were shown to me much reduced (18,000 pt high, about 57 pixels wide). I could read
  words, order and line breaks. I could not judge a cut of one or two points at an edge.
- Positions marked "about" are measured on those reduced pictures.
- I did not open the other normal-size dark pictures.
- There are no pictures of AX1 to AX4, of a narrower phone, of Bold Text, of dark with Increase
  Contrast, or of right-to-left at AX5.

## 3. Findings

### Blocker

None.

### Major

| No. | Screen and place | What happens to the user | Smallest fix |
|---|---|---|---|
| M1 | Every "Delete" question. `DeletionQuestion.swift:48`, `:135` | The alert opens 0.5 s after the last tap. Nothing shows that the first tap was taken. Someone who waits a moment and taps again, 0.6 to 1 s later, can hit the red button, unread. The ledger says the button can lie under the finger in 62 of 72 cases in Settings, and that an alert takes taps after 43 to 65 ms. P182 covers taps closer than 0.5 s only. From the code; not tried with a finger. | In `confirm(_:)`: when less than 1 s has passed since `opened`, delete nothing and ask again. |
| M2 | Quotes at AX5: `components.deadline_banner`, `components.source_quote`, all `result.*` with a deadline. `SourceQuote.swift:44`, `:54` | "Dato: 12.12.2026" is drawn as "Dato: 12." and then "12.2026". The second line reads as December 2026. In `result.absolute` the deadline itself is split: "23.01." and "2027.". On the final-wave list; I judge it more serious, because it is the proof of the deadline. | Begin a date on a new line when it does not fit on the rest of this one. If it is still too wide, break before the year only (design-system 3.5). A smaller trailing padding from AX3 may be enough at 402 pt: about 1 to 2 pt are missing. |
| M3 | Result and Low Confidence at AX5. `ResultView.swift:171-174`, `LowConfidenceView.swift:90-96` | The deadline begins about 4,400 pt down in Somali: 5 screens (3.5 in Norwegian, 4 in English). "We're not sure what this letter means" begins at about 1,070 pt, on the second screen. The first screen shows only the AI line and "Letter text". | At accessibility sizes: Deadline Banner before the explanation card. On Low Confidence: heading before the letter pill, as VoiceOver already reads it (P130). Changes the order in screens.md, so it needs a ruling. |
| M4 | Start screen at AX5: `primer.returning`, `primer.first`. `CameraPrimerView.swift:78-112`, `:291` | A phone screen is 874 pt high. "Scan a letter" begins at 877 pt for a returning Somali user, 1,184 pt on first use, 1,084 pt with "Camera is on". The first screen shows no button, and nothing shows that there is more. | At accessibility sizes, when the camera is allowed: put the button right under the app name and the sentence after it. First use can stay. |
| M5 | Fresh result, every size. `ResultView.swift:160`, `:187-204`; `LowConfidenceView.swift:100` | There is no Back. Done and "Keep this letter" stand after the whole letter text: about 4 screens down at normal size, 20 at AX5. VoiceOver's two-finger scrub does nothing. A VoiceOver user must pass every paragraph of Norwegian to get out. | Put the button group before the expanded letter text, at every size. The letter text then ends the page. Needs a ruling (screens.md 2.9, 2.10). |
| M6 | Fresh result with history off. `ResultView.swift:188` | Done ends the letter for good. The explanation and the deadline are gone, and the screen does not say so. The user must scan and send again. | Show the existing text `settings.history.off_line` ("Nothing is saved. Each letter is forgotten when you close it.") right above Done, while the letter is not saved. No new words. The founder decides. |
| M7 | Deadline Banner with VoiceOver. `DeadlineBanner.swift:71-73` | The explanation, "What the letter says", the contact and the letter text are headings. The deadline is not. Someone who moves by headings jumps over it and may never hear that there is one. | Add `.accessibilityAddTraits(.isHeader)` to the banner. |
| M8 | Camera Denied, the form in use. `CameraDeniedView.swift:14`, `:53` | After "Don't Allow" the screen says "Open the Settings app yourself and find Brevhjelp". It never says that the camera is off. That sentence stood on the other form (03b), which is not shown now. | Show `denied.sentence` as the heading, and `denied.manual_heading` as text under it. Both texts exist. |
| M9 | Start screen, first use: `primer.first`. `CameraPrimerView.swift:235-243`, `:301` | Two things look like buttons and do nothing. "Tap [Tillat]" shows a white box with plum words; plum means "you can tap this" everywhere else. "Not now" is a full button with an empty action. A new user taps, sees nothing, and may think the app is broken. | Draw the word with the `chip-*` colours, as design-system 9 says. Leave out "Not now" here, as on `primer.returning`. The second part changes screens.md 2.3. |

### Minor

| No. | Screen and place | What happens to the user | Smallest fix |
|---|---|---|---|
| m1 | Page prompt with two or more pages. `PagesSheet.swift:67-70`, `:120-124` | Cancel has an X, which elsewhere only closes a sheet. Here one tap drops every photo, and so does "Start over". Known as P109 for one tap; I add the X and "Start over". | Ask first from two pages on, with the question component that exists. The words are the founder's. |
| m2 | Page prompt, thumbnails: `pages.several`. `ThumbnailStrip.swift:86` | Nothing shows that a page can be tapped. Someone with one bad page may choose "Start over". VoiceOver does say it. | In the list form, add the `chevron.forward` that other rows have. For the row form, ask the designer. |
| m3 | Page prompt with VoiceOver, after "Remove this page". `PagesSheet.swift:74` | The page goes, and no code tells VoiceOver. | Announce the existing `multipage.count` when a page has been removed. |
| m4 | First launch. `RootView.swift:31` | "I understand" comes to about the same place as "Continue". A second tap after 0.6 s accepts the promises unread. | Lock that button for 1.1 s, as on the history sheet (P173). |
| m5 | Settings and Saved letters at AX5. `ScreenScaffold.swift:45-46` | The title stays at about 17 pt beside text of 53 pt. The founder chose the system title on 2026-12-20, perhaps without seeing AX5. | At accessibility sizes, show the title as a `SentenceHeading` in the page on these two screens. |
| m6 | Settings rows from AX3. `SettingsRow.swift:74-76` | The arrow stands between the title and its explanation, so the explanation looks like a new row. | Draw the arrow after the explanation. |
| m7 | Camera Denied, step 1. `CameraDeniedView.swift:49` | "Open Settings" has an arrow in a plum circle. It looks like a button and is none. | Use `gearshape`. It looks like the icon of the Settings app, which helps someone who does not read. |
| m8 | Words that break badly at AX5 | Norwegian: "Personvernerk-læring" on `promise` (right in Settings: "Personvern-erklæring"). On results a line begins with a comma, after "(arbeidssøker)". For the founder to judge: "taleefankaa-ga" (`primer.*`), "Taageer-adaadu" and "kombiyuutar-ka" (`settings.*`). | A soft hyphen in the Norwegian text. For the comma: `LineBreaks.swift:104-106` protects marks only after the last word; do it for every word. |
| m9 | Reduce Motion. `CameraPrimerView.swift:106`, `ProcessingView.swift:168` | Two short fades still run. Design-system 7 says they become immediate. Harmless. | No animation when Reduce Motion is on. |

## 4. Answers to the questions

**Can everything be done with VoiceOver, Switch Control and a keyboard while a lock is on?**
By the code, yes. The lock only stops touches. `FirstScreenTests.theLockIsForFingersOnly` presses a
locked button the way VoiceOver does, and it works. Nobody has tried it on a phone.

**Do the locks confuse someone who taps slowly or twice?**

| Lock | Quick double tap | Slow second tap |
|---|---|---|
| 0.6 s after a new screen | Safe | Counts. Matters on the first launch (m4) |
| 1.1 s on the history sheet | Safe | Enough, as far as I can judge |
| 0.5 s before a delete question | Safe | **Not safe (M1)** |

- Someone who keeps tapping faster than twice a second never sees the delete question. Nothing
  explains why.
- A lock also stops scrolling for 0.6 s. I accept that.

**Touch sizes.** Buttons and rows are 56 pt, language segments 48 pt. The two that are too small
("Xir" 37 pt wide, Close 42 pt) are on the final-wave list. I found no others in the code.

**Too much at once.** Redaction Preview is the heaviest screen: five texts and a button before the
letter. Each is there for privacy, so I propose no change. Watch it in the Phase 13 sessions.

**Settings of the phone**

| Setting | Result |
|---|---|
| Increase Contrast | Works in the 3 pictures: stronger edges, darker grey text, edges on badges and links |
| Differentiate Without Colour | Nothing depends on colour alone: tick, icon and word are always there |
| Reduce Motion | Right for the bar and for Jump. See m9 |
| Bold Text | Not confirmed. At AX5 some words fill the line already ("sharraxaadda", "«Klagefristen") and may break |

**Right-to-left.** The 3 pictures mirror well. Quotes, dates and the letter stay left-to-right. The
sheets that do not mirror are known (final wave).

## 5. Only a phone can show (Phase 11)

1. Where VoiceOver lands after: Text Review, a failed send, Error Unreadable after the page sheet, a
   closed sheet, a closed alert.
2. Whether "Sending…" is heard, or cut off by the change of screen.
3. "Jump to the Send button": the code moves VoiceOver only. Does Switch Control or a keyboard follow?
4. M1 with real fingers: second tap after 0.6, 0.8 and 1 s, at normal and largest text.
5. The focus ring with a keyboard. No picture shows it.
6. Voice Control: does "tap" work during a lock, and can Somali button names be used at all?
7. Which voice reads Somali, and whether quotes switch to Norwegian.
8. Bold Text together with AX5, and AX5 on the narrowest phone.
9. The system scanner and the camera question with VoiceOver and at AX5.

## 6. The AX5 pictures

x = opened and looked at. "–" = there is no such picture. 96 + 42 + 29 = 167.

**Six pictures each (16 states, 96 pictures)**

| State | so light | nb light | en light | so dark | nb dark | en dark | Findings |
|---|---|---|---|---|---|---|---|
| lang.first | x | x | x | x | x | x | |
| promise | x | x | x | x | x | x | m8 |
| primer.first | x | x | x | x | x | x | M4, M9, m8 |
| denied.manual | x | x | x | x | x | x | M8, m7 |
| pages.one | x | x | x | x | x | x | |
| unread.first | x | x | x | x | x | x | |
| review.found | x | x | x | x | x | x | |
| redact.found | x | x | x | x | x | x | |
| sending.some | x | x | x | x | x | x | |
| result.found | x | x | x | x | x | x | M2, M3, M5, M6, m8 |
| result.not_found | x | x | x | x | x | x | M5, M6 |
| result.ai_sheet | x | x | x | x | x | x | |
| low.a | x | x | x | x | x | x | M3, M5 |
| low.b | x | x | x | x | x | x | M3, M5, m8 |
| history.list | x | x | x | x | x | x | m5 |
| settings.off | x | x | x | x | x | x | m5, m6, m8 |

**One picture each, Somali light (42 pictures)**

| Group | Opened |
|---|---|
| Start (4) | x lang.settings, x primer.returning (M4), x primer.camera_on (M4), x denied.link (m7) |
| Scan (7) | x pages.several (m1, m2), x pages.soft_cap, x pages.reading, x unread.second, x picker.list, x picker.contact, x picker.fallback |
| Review and send (9) | x review.check_this, x review.not_found, x fulltext.live, x fulltext.saved, x redact.none, x sending.none, x sending.error, x sent.some, x sent.none |
| Result (10) | x absolute (M2), x expl_nb, x expl_en, x medium, x no_contact, x no_link, x no_sender, x prompt_thanks, x saved_on_arrival, x saved_copy |
| Low Confidence (4) | x low.a.no_contact, x low.a.unknown_sender, x low.a.saved, x low.b.no_contact |
| History and Settings (7) | x history.empty (m5), x history.sheet, x settings.on (m5, m6), x settings.about, x settings.ai_info, x settings.policy, x settings.support |
| Cover (1) | x cover |

**Components, Somali light (29 pictures)**

x primary_button, x secondary_button, x quiet_link, x sheet_header, x icon_row, x option_row, x card,
x settings_row (m6), x empty_state, x screen_scaffold, x sentence_heading, x source_quote (M2),
x deadline_banner (M2), x confidence_badge, x letter_text_pill, x read_back_row, x contact_block,
x link_row, x letter_text, x disclosure_line, x error_card, x error_card_over_screen, x error_sheet,
x language_sheet, x language_switcher, x reading_progress, x thumbnail_strip (m2),
x understanding_prompt, x send_progress

I saw no text cut off, no "…" from a lack of room, no text under a bar and no button out of reach.
The back arrow is white on light paper in the tall pictures. That comes from how they are drawn
(P41), not from the app.

## 7. Works well: keep it

- The deadline and its quote are one block and one VoiceOver element. A date cannot be shown without
  its quote.
- "Check this" is heard right after the claim, before the Norwegian quote.
- Quotes and letter text are marked as Norwegian. An ID chip is read inside its paragraph.
- "Continue" on the first screen follows the language of the marked row.
- Stop never moves while the letter is sent, and is on the first screen at AX5.
- "Jump to the Send button" is on the first screen at AX5.
- From AX3 symbols stand above the words, so words get the full width.
- The three deadline states differ in fill, icon and sentence. Red always comes with a trash symbol.
- VoiceOver is told or moved after saving, deleting, turning history on or off, and a new first screen.
