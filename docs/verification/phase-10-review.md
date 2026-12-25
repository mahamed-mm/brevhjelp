# Phase 10 reviews at the end of the phase

Written on 24 December 2026 at phase-10 `59e5f8d`. All reviews read commit `9d60e8d`, by reading; none used a finger or a phone. "Fixed" names the commit of the fix. "In work" means not joined on `59e5f8d`.

| Review | Verdict | Findings |
|---|---|---|
| Privacy (`docs/privacy-review-phase10.md`) | Does not block | 0 Blocker, 2 Major, 8 Minor |
| Accessibility (`docs/a11y-review-phase10.md`) | Condition of Gate 10 met | 0 Blocker, 9 Major, 9 Minor |
| Somali (`docs/somali-review-phase10.md`) | Nothing approved | 25 flags: 8 could mislead, 10 read oddly, 7 small |
| Design 1 (side by side with Figma) | 22 states | 1 Major |
| Design 2 (side by side with Figma) | 29 states | 2 Major, 4 Minor, 1 more through many screens |
| Final review, core | Ready with fixes | 0 Critical, 4 Important, 9 Minor |
| Final review, app | Ready with fixes | 0 Critical, 2 Important, 11 Minor |

## Privacy

| Finding | What happened |
|---|---|
| Major P10-1: the app promises more than the removal of ID numbers can hold | **Waits for the founder's words** (all three languages). Before a real letter is sent |
| Major P10-2: scanner pictures may stay until the next start | Fixed, `49a2854` (P185, P215). Whether Apple's scanner leaves pictures, and its folder name, only a phone can show |

| Minor | Where it goes |
|---|---|
| P10-3 website data stays after "Delete all data" | Fixed, `49a2854`; to see on a phone |
| P10-4 a failed deletion is not told | Founder's sentence; before TestFlight |
| P10-5 an open letter stays in memory | Founder decides |
| P10-6 counts per letter type, in the backup | Founder decides (with P83) |
| P10-7 no rule against other ways out | Fixed, `23114b0` |
| P10-8 "Privacy policy" is only the promise | Phase 14; DPA and a real policy before a real letter is sent |
| P10-9 a label on the line above a phone number is not seen | Phase 12 in the review; the ledger says before a real letter (open) |
| P10-10 the AI sheet takes a tap at once | Fixed, `8c2eaaa` |

## Accessibility

| Finding | What happened |
|---|---|
| Major M1: a second slow tap can delete | Fixed, `4ba68b2` (P189), and for a page `3ff568f` |
| Major M2: a date split in a quote | Fixed, `2455771` (P190) |
| Major M3: deadline and "not sure" far down at the largest text | Fixed, F6, joined in `b7904a0` (P191, P220) |
| Major M4: Scan button below the first screen at the largest text | Fixed, `4888f0c` (P191) |
| Major M5: Done after the whole letter | Fixed, F6, joined in `b7904a0` (P206, founder's answer) |
| Major M6: Done ends the letter without saying so | Fixed, `84e5ae9` (P192) |
| Major M7: the deadline is no heading for VoiceOver | Fixed, `646768a` |
| Major M8: Camera Denied does not say the camera is off | Fixed, `9a45a5b` |
| Major M9: two things that look like buttons and do nothing | Fixed, `4888f0c` |

| Minor | Where it goes |
|---|---|
| m1 one tap drops every photo | Founder's words for a question (P196) |
| m2 nothing shows a photo can be tapped | Waits; founder's list |
| m3 removal of a page is not said | Fixed, `3ff568f` |
| m4 second tap accepts the promise | Fixed, `01b1b2c`; not proven by a test |
| m5 small titles on Settings and Saved letters at the largest text | Waits; founder's list |
| m6 arrow between title and explanation | Fixed, `646768a` |
| m7 "Open Settings" looks like a button | Fixed, `9a45a5b` |
| m8 words that break badly | Comma: fixed, `2455771`. Soft hyphen: founder's file |
| m9 two fades under Reduce Motion | Camera screen fixed, `4888f0c`. **The fade on Processing is still there** (`ProcessingView.swift`) |

## Somali

No flag changed any word. All 25 wait for the founder, the eight that could mislead first. Flag 17 ("mar" read as March) is handled in code, `a466700`; the founder confirms the words. Flag 20 (a date split in a quote) is fixed, `2455771`.

## Design, side by side

| Finding | What happened |
|---|---|
| Major: `promise`, link out of sight | Fixed, `01b1b2c` and `d401419` (P184); the new picture shows it |
| Major: `result.no_sender` silent | Fixed, `7e06c68` (P186); founder confirms "Lama helin" |
| Major: `settings.support` looks unfinished | **Waits for the founder** (suggestion: hide it) |
| Minor: AI sheet height | Fixed, `8c2eaaa` |
| Minor: titles of three settings pages | Fixed, `089b239` |
| Minor: lines of longer texts; paragraphs run together | Fixed, F19, joined in `b7904a0` (P207) |

## Final review, core

| Finding | What happened |
|---|---|
| Important I1: any date in a true quote accepted as deadline | Fixed in the app: `5fd6dbf`, `2b37811`, `f2619bc` (P199, P203 to P211). **Server: before Phase 9 Part B.** Known wrong dates that pass are in the vectors |
| Important I2: a wrong length passes | Fixed in the app: `b35d518` (P200, P213, P214). **Server: before Part B** |
| Important I3: two typed ID number forms get through | Fixed, `7a23bad` (P201, P216) |
| Important I4: Somali "mar" read as March | Fixed, `a466700` (P202); founder confirms |

| Minor | Where it goes |
|---|---|
| 1 three date readers | Phase 9 Part B |
| 2 letter date and type without a quote | Date fixed with `5fd6dbf`; type in the list fixed, `2827b6f` |
| 3 answer size checked late; 4 test proves nothing; 5 `prepare` speed; 6 word lists kept by hand; 7 dead code | Phase 12 (speed: measure in Phase 11) |
| 8 documents behind the code | Task 20 documents |
| 9 "ilaa" not a limit word | Founder's Somali questions |

## Final review, app

| Finding | What happened |
|---|---|
| Important I1: a double tap after "Did this help" ends the result | Fixed, `84e5ae9` (P197) |
| Important I2: no lock in the scan cover | Fixed, `3ff568f` (page prompt) and `d090424` (unreadable, picker). The locks of the card form and the picker's page are **not proven**: the tests of Task 19-3b are green without them too |

| Minor | Where it goes |
|---|---|
| m1 double tap in the picker | Fixed, `d090424`; not proven |
| m2 a failed save says nothing on "not sure" | Founder's sentence for "saving failed" |
| m3 dead code | Fixed, `49a2854` |
| m4 wrong language mark | Fixed, `4888f0c` |
| m5 four ways to speak to VoiceOver; m6 one question answered twice; m10, m11 drawing cost | Phase 12 (m11: start of Phase 11) |
| m7 comments; m8 `--allow-missing`; m9 unused keys | Fixed, `23114b0` |

## Reviews of the fixes

| Fix | Verdict | Critical and Important |
|---|---|---|
| C1a | Join | 1 Important: a lost right deadline can cost the whole explanation. Accepted and said to the founder (gate list) |
| C1d | Join after changes | 2 Important, fixed `e6fc493` |
| C1e | Join after five changes | Fixed `0cc6221` |
| C2 | Join after changes | Fixed `e860e72` |
| C3 | Join after two changes | Fixed `e6aacbc` |
| F1 | Join | 0; three small changes `4ba68b2` |
| F2 | Join | two changes, `49a2854` |
| F6 and F19 | Join after three changes | 1 Important: a double tap on the AI sheet's button can hit Done. Fixed, `34af3f9`: a result takes no tap while its sheet goes |
| F16 | Join | 0 |
| F3 | First try not joined | Early "Remove this page" not proven; done in `3ff568f` |

F4, F5, F7 to F15, F17a, F17b, F20, F21, C4 and Task 19-3b were read by the coordinator; no separate review file. The last fix (P221, spacing at the largest text sizes, `1245426`) was made by the coordinator after both picture reviews had named the fault, and checked in the new pictures; nobody else read it.
