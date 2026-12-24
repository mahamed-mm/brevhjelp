PASS: DOES NOT BLOCK Gate 10. No guardrail is broken in the code I read. Two Major findings must be closed before the first real letter: P10-2 before one is scanned, P10-1 before one is sent.

# Privacy review: Phase 10 (the app)

Reviewer: privacy-reviewer. Date: 2026-12-24. Branch `phase-10`, commit 9d60e8d.

This is not legal advice. Questions for the founder or a lawyer are named as questions.

**Why it does not block.** The app that ships has no address to send to: `Config/App-Release.plist` is empty there, and a Debug build sends only to the phone or Mac it runs on (`Config/App-Debug.plist`, `App/Debug/DebugLaunch.swift:69`). So nothing in this build can bring a real letter to us or to an AI provider. The two Majors are about what is true once that changes.

## 1. What I looked at, and how

I read code. I ran nothing: I had no shell, so no test, build or simulator run in this review is mine. Where I name a test, I read it or its name; I did not see it pass.

| Area | Read |
|---|---|
| Who holds the letter | `App/Model/` (AppModel, ScanSession, Dependencies, FullText, SendPress, SentText, Route), `App/AppStart.swift`, `App/RootView.swift`, `App/BrevhjelpApp.swift`, the scan, review, processing, result, history and settings screens |
| What leaves the phone | `ExplainClient`, `ExplainRequest`, `LetterPipeline`, `LiveExplainer`, `App/TapLock.swift` |
| What is written | `App/History/`, `AppSettings`, `UsageCounters`, `RecordStore`, `ContainerPurge`, `DeletionQuestion` |
| ID number removal | `NorwegianIDRule`, `PrintedForms`, `RedactionEngine`, `PageLimits`, `VisibleText`, pipeline 2.4 to 2.6. `CandidateScanner` was not opened |
| Links and numbers | `Allowlist`, `QuoteGuard`, `LinkRow`, `ContactBlock`, `PhoneLink`, `SafariView`, `SenderPickerView` |
| Debug, logs, tests | `App/Debug/`, `Log`, `project.yml`, both plists, `check_app_rules.py`, `app-tests.sh`, `ci.yml`, the UI tests, parts of `AppTests` |
| Papers | CLAUDE.md, architecture 3 to 5, DPIA, decisions, plan Task 20, ledger P1 to P183, Gate 10 list, strings.md |

Not opened: most test files, the snapshot pictures, `DateGuard`, `WrittenDates`, `LetterReader`, the proxy. Dates and deadlines were judged only where the result screen draws them.

## 2. Findings

0 Blocker, 2 Major, 8 Minor.

### Major

| # | Where | What happens to the user | Smallest fix |
|---|---|---|---|
| P10-1 | `App/DesignSystem/Components/SendProgress.swift:36` ("Sent without your ID number."), `App/Screens/Onboarding/PrivacyPromiseView.swift:37` ("ID numbers are removed on your phone before anything is sent."), `App/Screens/History/HistorySheetView.swift:14` (`hsheet.row2`), `App/Screens/Review/RedactionPreviewView.swift:93`; words in strings.md lines 72, 141, 149, 265 | The app promises more than it can know. Pipeline 2.6 lists printed forms where a number stays (section 5). If one number is removed and another is missed, the app says "Sent without your ID number" and that is false. And the preview, the last place to stop, never says what to do when the reader still sees their number | Words only, no new code path. Say what we know: "Sent. The ID numbers we found were removed.", and the same idea in the promise and the history sheet. Add one sentence on the preview: "If you still see an ID number here, go back and do not send." The founder writes and approves all three languages |
| P10-2 | `App/Model/AppModel.swift:66` and `:360-363` (the only two places that empty the working folders), `:295-304` (`endSession` does not) | It is not known whether Apple's scanner writes page pictures to the app's temporary folder (V-B, never run on a phone). If it does, the photo, with the ID number on it, stays after Done until the app is started anew, which can take days. "Nothing is saved. Each letter is forgotten when you close it." would be false. A failed clean-up at start is also silent (`try?`) | Empty the working folders in `endSession()` too, off the main thread, and in `scanAgain()` before the scanner opens. One test beside `DeleteEverythingTests.plantScratch`. **Not confirmed by reading:** I rate it Major because the photo is the most sensitive thing we hold; if the phone shows an empty folder (Phase 8 list, item 4), it becomes Minor |

### Minor

| # | Where | What happens to the user | Smallest fix |
|---|---|---|---|
| P10-3 | `App/Model/AppModel.swift:359-369`, `App/Handoff/SafariView.swift:13` | Official sites open in Safari's page inside the app. As far as I know, such a page keeps its cookies for our app, apart from Safari. "Delete all data" does not touch them, and the note says only that "your browser history" is not affected. On a shared phone the next person could meet a site that remembers the last one | In `wipe()`, also call Apple's clearing of website data for this view (`SFSafariViewController.DataStore`, iOS 16 and later). To confirm in Apple's documentation and on a phone |
| P10-4 | `App/Screens/Settings/SettingsView.swift:119`, `App/Screens/History/HistoryView.swift:110`, `App/Model/AppModel.swift:347-355` | When a deletion fails, the app says nothing. After "Delete all data" it looks new, while a letter can still be on the phone. It is tried again each time the app comes to the front, and "Saved letters" stays visible, so nothing is hidden, but the user is not told | One sentence for a failed deletion (Gate 10 list A3). Before TestFlight. Rare on an unlocked phone |
| P10-5 | `App/Model/AppModel.swift:16`, `App/RootView.swift:44-46` | A letter that is not closed with Done stays open in memory, with its photos, until iOS ends the app. Someone who borrows the phone hours later and opens the app sees it | A founder decision: end the letter after a long time in the background, for example an hour, or accept it and say so in the DPIA. I prefer ending it: these phones are often shared. The cost is a new scan |
| P10-6 | `App/Model/UsageCounters.swift:25` and `:81-88` | Totals for each type of letter (a decision, a payment claim) are stored and, like all settings, go into the phone's iCloud backup. They come from the AI's answer. No screen shows them, so today they serve nobody. P83 allows them; that is a decision, not a fault. But architecture 4.1 says that no stored setting derives from letter content, and that is no longer true | Either decide how the totals are read in the moderated sessions (traceability gap 9), or leave the six type counters out until then. I prefer the second: data without a use should not be kept. Correct architecture 4.1 in both cases |
| P10-7 | `tools/check_app_rules.py:139-171` | No harm today: I searched `App/` and `DocumentCore/Sources` and found no pasteboard, Spotlight, Siri, sharing or photo library call. But no rule stops a later change from adding one, or from opening another address with `openURL` | Ban those names, and allow `openURL` only in `ContactBlock`, `CameraDeniedView` and `SensitiveText` (traceability gap 1). Also check there that `project.yml` still leaves `App/Debug` out of Release: today only a person who runs `tools/app-tests.sh release` finds out |
| P10-8 | `App/Screens/Settings/PrivacyPolicyView.swift:20-28` | "Privacy policy" opens the four promise lines. No controller, no provider, no rights, no counters. "Not used for training" is not backed by a contract yet. Known: R13, Gate 10 list C4 and C5 | Before the first real letter is sent: DPA in force, and a real policy in Somali, Norwegian and English. Until then the row should not carry that name in a build that others get |
| P10-9 | `DocumentCore/Sources/LetterSchema/QuoteGuard.swift:267-268` (open point 3) | A label alone on the line above ("Faks:", then the number) is not seen. The user may call a fax or a customer number and, at worst, begin to tell a stranger about their letter. The number does come from the letter, and iOS asks before it calls (to be seen on a phone) | Look at the line above when it holds nothing but a label. Can wait for Phase 12 |
| P10-10 | `App/Screens/Result/ResultView.swift:229-231` (open point 5) | The sheet that explains the AI comes by itself and takes a tap at once. A quick finger can close it unread, and it never comes by itself again (`aiSheetSeen`). The disclosure line stays on every result, so guardrail 7 holds | The lock that the history sheet has: `tapLock(on: true, lockedAtFirst: true)`. One line and a test |

## 3. Who holds the letter, and when it goes

| Data | Held by | Goes |
|---|---|---|
| Photos | `ScanSession.pages` only. Thumbnails and the text viewer read them from there | `startOver()` (`ScanSession.swift:85-99`), called by `endSession()` before the session is let go (`AppModel.swift:299`) |
| Text with ID numbers | `ScanSession.document`, `readBack` | As soon as there is a result (`ScanSession.swift:299-300`), which is earlier than architecture 3.2 asks; else with the letter |
| Redacted text and request | `ScanSession.letter` | With the letter |
| Answer | `ScanSession.result` | With the letter |
| Saved copy on screen | `SavedLetterView.record` | When the screen is left (`SavedLetterView.swift:27-29`) |
| Letter waiting for the phone to be unlocked | `HistoryStore.waiting`, memory only, history on | When written, deleted or history is turned off |

- A read or a send that ends late is thrown away: `generation` (`ScanSession.swift:177`, `:293`).
- The screens turn blank when the letter ends, also while they slide out, and so does the text sheet (`FullTextView.swift:15-25`).
- No letter text in a stored view state, a user activity or the pasteboard. The path holds only a random id of a saved letter and is never stored.
- The cover for the app switcher comes from two sides (`RootView.swift:35-38`). Its one exception is the system's camera question, when no letter can be on the screen (`AppModel.swift:180`).
- Types that hold letter text describe themselves by counts, so a stray log or dump shows none.
- Released memory is not wiped. Accepted (architecture L27).

## 4. What leaves the phone, and are the app's promises true?

**Sending.** There is one way out: `ScanSession.send()`, only from the preview or after a failed send (`ScanSession.swift:273-274`). The preview shows the text read back from the very bytes that are sent (`SentText.swift:7`). "Try again" sends the same bytes. A press counts once (`SendPress.swift:18-26`), a new screen takes no tap for the first half second (`RootView.swift:31`), and an old failure sheet can no longer send (`ProcessingView.swift:67-75`). The body has three fields. Redirects and login questions are refused, because both would send the letter again (`ExplainClient.swift:63-90`). No cache, no cookies, fixed headers.

| Promise | True in the code? |
|---|---|
| `privacy.row1`, read on your phone | Yes, as far as code shows. That Apple's reader sends nothing is not proven (V-C) |
| `privacy.row2`, ID numbers are removed | Mostly. See P10-1 |
| `privacy.row3`, not stored, not used for training | Stored by us: nothing in the app does it. Training: needs the DPA |
| `privacy.not_office`, `privacy.footer`, `aisheet.*` | Yes |
| `settings.history.off_line`, nothing is saved | Yes for our own code. Open for Apple's scanner (P10-2) |
| `hsheet.row1`, on this phone only | Yes. No code sends a saved letter |
| `hsheet.row2`, no photo, no ID numbers | No photo: yes, the record is made from a type that has none. ID numbers: P10-1 |
| `hsheet.row3`, delete one or all at any time | Yes, also a letter that cannot be read. A failure is silent (P10-4) |
| `hsheet.row4`, not in the backup, a new phone starts empty | The mark is set on the folder and on each file (`RecordStore.swift:133`, `:146-147`). A real backup, and a direct move from phone to phone, must be tried. The setting "On" does move with a backup |
| `settings.delete_all_line`, `confirm.delete_everything.*` | Yes: letters, settings, language and counts go, and a stopped deletion goes on at the next start (`AppModel.swift:69-76`). Website data: P10-3 |
| "Turn off and delete" | Yes. Saving stops at once, before the files go (`HistoryStore.swift:198`) |

**Opt-in.** History is off until the user presses "Turn on history" on the sheet with the four promises. "Keep this letter" opens the same sheet. Its buttons take no tap for 1.1 seconds. Good.

**Protection.** Each file is written with complete protection and takes its place only when it is whole. A locked phone means the letter waits in memory.

## 5. ID numbers that can still get through

The removal is strong for the ordinary case: a number in type, with or without its label. A valid number is found by its check digits; a misread one is found when a label stands near. What is left, with the figures of pipeline 2.6 (test pictures, not measured by me):

| Gap | Direction | Likely on a real letter? | When |
|---|---|---|---|
| One box for each digit: 46 of 360 left with narrow boxes, 136 of 360 with wide ones | **Number is sent** | Rare in letters, common on forms | Before a real letter is sent |
| A misread digit and no label near | **Number is sent** | Low to medium; depends on the photo and the layout | Before: measure on a phone |
| Birth date with a four-digit year and five digits, no label (2.6) | **Last five digits are sent** | Low | Before: founder decides |
| Open point 7: a sign twice in boxes, "/" or ":" as the sign | **Number is sent** | Low to medium on forms | Before: founder decides, cover or accept |
| Open point 9: boxes with a sign and one more boxed digit behind, about 3.6 % of that shape | **Number is sent** | Low | Before: accept in writing |
| Open point 6: a boxed date loses its year | Safe for the number. The deadline is not found, and the app says so | Low | Can wait, Phase 12 |
| Open point 8: a boxed date near a label loses four digits | Safe for the number, same effect | Low | Can wait, Phase 12 |
| Open point 3: a label on the line above a phone number | Not about ID numbers (P10-9) | Medium | Can wait, Phase 12 |
| Open point 5: the AI sheet takes a tap at once | Not about ID numbers (P10-10) | Medium | Can wait, but it is one line |

**The risk that is left.** For a typed letter it is low. For a form with boxes it is not low: with wide boxes more than one number in three got through in the test pictures. The user is the last check, in a language they may not read well. That is why P10-1 matters.

**My view of the rulings.** I found no ruling that is wrong for privacy. Two need the founder's own yes, because the user bears the cost: P100 (nine boxes and not five; five would also remove deadlines) and P83 (P10-6). I would keep P100, because a lost deadline also hurts, and put the sentence of P10-1 on the preview.

### What must be closed, and when

1. **Before any real letter is scanned, also without sending:** V-C on a phone; the look at the temporary folder and P10-2; file protection on a phone (Phase 8 list, items 1, 4 and 5).
2. **Before any real letter is sent:** DPA in force; DPIA V1 to V11; retention `none` (R-21, still missing in the founder's checklist); P10-1; a decision on each "number is sent" row above, after a test on a phone with made-up forms; a plan for what we do when a number got through (legal question 5); a real policy (P10-8).
3. **Before TestFlight:** P10-3 to P10-7. The rest can go to Phase 12.

## 6. Debug doors, tests and logs

- **Can a debug door ship?** Two walls: every file in `App/Debug` stands inside `#if DEBUG`, and `project.yml:72` leaves the folder out of Release. The ledger says a Release build on commit 1764709 held none of the 11 debug names. That was before this commit; run it again on the commit of Gate 10.
- **What a debug door can do:** `BH_ENDPOINT` accepts only an address on the same machine, and a refused one sends nothing.
- **ID numbers in tests:** they are made at run time, may belong to someone, and stay in memory. The tests I read compare first and report only yes or no. The UI tests in this commit use letters without a number, and automatic screenshots are off (`project.yml:208`). Task 19-2, which uses a number, is not in this commit: it needs the same look.
- **Numbers in files:** the search of code, tests and letters found the marked test numbers, which can never be valid, and a few run and control numbers. Those I checked by hand fail the check digits. The list was cut at 200 hits, so it is not complete.
- **Logs:** the one log facade takes fixed text and whole numbers only (`Log.swift:13-21`). The app itself logs one fixed sentence, in Debug. No letter text, no ID number, no id of a letter.
- **Links and phone numbers:** a website comes from a key of our list, never from an address in the answer, and only for a sender the letter proves. A number must stand whole in its proven quote and in the letter. The picker offers no number yet.

## 7. Guardrails

| # | Holds? | Where |
|---|---|---|
| 1 Privacy first | Yes in code, with the known misses of section 5; Apple's parts open | `LetterPipeline.prepare`, `ScanSession`, `HistoryStore`, `RecordStore` |
| 2 EU provider, no training, no logging | Not decided in this phase. The app holds no key and has no live address | `AppEndpoint`, `App-Release.plist`; Phase 9 Part B |
| 3 Deadline with its sentence | Yes. No quote, no date | `ResultContent.swift:85-97`, `DeadlineBanner.swift:20-28` |
| 4 Original text beside it | Yes, on sure, unsure and saved results | `ResultView.swift:178`, `LowConfidenceView.swift:97` |
| 5 Safe fallback | Yes. Without a number in the letter there is a website or the picker | `LowConfidenceContent.swift:82-94` |
| 6 Links from the list | Yes | `Allowlist.swift:81-96`, `SafariView.swift:7-10` |
| 7 AI disclosure | Yes, first on every result, in the app's language | `ResultView.swift:226` |
| 8 Reusable core | Yes. The app uses the core only through its pipeline | `DocumentCore`, `check_app_rules.py:161` |

## 8. What only a phone can show (Phase 11)

1. V-C: the reader works in airplane mode and sends nothing.
2. Whether Apple's scanner leaves pictures in the temporary folder: look after Done, **before** the app is started again.
3. File protection and the backup mark on a locked phone; a save while it locks; a move to a new phone.
4. The app switcher picture on every screen, above the camera, above a sheet and above Safari's page.
5. Website data after "Delete all data" (P10-3).
6. Made-up forms with boxes, wide and narrow, with the fake number only. **Its limit:** the fake number fails the check digits, so paper tests only the label rule.
7. A restart of the phone, then the app: language and saved letters as before.
8. The oldest iOS we support. All of this phase ran on iOS 27.2 only.

## 9. What the DPIA must say anew

| Part | Change |
|---|---|
| 2 | Controller: the founder as an individual. Provider: Claude on Amazon Bedrock, EU profile. Host: AWS Lambda in the same Region. It still says "to confirm" and "TBD" |
| 3, D1 | The photo is held for the whole open letter, without a time limit (P10-5). Apple's temporary files are open until the phone test |
| 3, D2 to D4 | They go as soon as there is a result, not only at Done |
| 3, D11 | What a record holds today. A letter can wait in memory for the unlock. A failed deletion is tried again and not yet told |
| 3, D12 and D13 | One more stored key, `deletionAsked`. The letter types in the counters, their place in the iCloud backup, and who reads them |
| 3, D14 | The cover's one exception: the camera question |
| 3, D17, and 8 | Website data of the page inside the app (P10-3) |
| 7, R1 | The forms now covered, those still missed with their figures, and that the user is told what to do. "Low-medium" is right for letters in type, not for boxed forms |
| 7, R13 | Which promises still wait for the DPA |
| Register | R-18 confirmed by the founder. R-26: there is no offline sentence any more. Add: redirects and login questions are refused; no tap counts right after a screen has come |
| 10 | New question for the founder or a lawyer: may the promise say "are removed" when we know that some printed forms are missed? |

Legal questions 3 (explicit consent), 5 (a missed number), 6 (other people's letters), 10 (Somali policy) and 18 (DPA by reference) are still open. This review closes none of them.

## 10. Not confirmed

- Everything in section 8.
- That the suites pass on 9d60e8d. The ledger has that run queued; the last whole run it reports as passed was on 39292f7.
- P10-3: how long Safari's page inside the app keeps website data. From my own knowledge, not from a source in this repository.
- The figures in section 5. They come from pipeline 2.6 and the ledger.
