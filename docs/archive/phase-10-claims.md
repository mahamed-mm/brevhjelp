# Phase 10 claims (creator's claims, not yet checked)

Written on 24 December 2026 at phase-10 `59e5f8d`, **not pushed**, before the last run. Rows say what is claimed and which test or file proves it. "Simulator" means the iOS Simulator only, never device evidence. A test named here was green in the run of its task; the run on the final commit goes into `phase-10-verification.md`.

Joined after `59e5f8d`: F6 and F19 (order of a result, more air, `b7904a0`), F17b (weak tests, `bb32a3a`), F21 (a test of the saved list, `a2b5d05`), F18 (all pictures again, `6c6d593` and `b368142`), Task 19-3b (user flow 5, `ae244a5`).

Short names: `App…` suites are in `AppTests/`, `…UITests` in `AppUITests/`, package suites in `DocumentCore/Tests/`.

## Screens and flows

| Claim | Proof |
|---|---|
| First start: language, promise, camera screen, camera refused, next start opens the camera screen | `Flow1FirstLaunchUITests.testFirstLaunchThenTheAppOpensOnThePrimer`; `OnboardingTests` (`continueStoresLanguage`, `thePromiseHasFourRowsInOrder`, `deniedShowsTheManualSteps`) |
| The hint that names Apple's camera button shows only on an English or Norwegian phone | `OnboardingTests.unknownPhoneLanguageHidesHint`, `LocalizationTests.noSystemWord` |
| Scan, check the text, preview, send, result with the deadline and its sentence, Done | `Flow2ScanUITests.testResultHasTheDeadlineWithItsQuoteAndDoneEndsTheLetter` |
| An ID number is removed before the letter is sent, and the preview shows the mark | `Flow2IDNumberUITests.testIDNumberIsRemovedBeforeTheLetterIsSentAndTheDeadlineHasBothQuotes`; `LetterPipelineTests.idNumberNeverInRequest`; `ReviewTests.theBytesThatArriveAreTheTextThatWasShown` |
| Stop returns to the preview and a late answer changes nothing | `Flow2ScanUITests.testStopReturnsToThePreviewAndTheLateAnswerChangesNothing`; `ScanSessionTests.lateAnswerAfterStopIsIgnored` |
| A failed send can be tried again with the same bytes, and the letter is kept | `Flow2ScanUITests.testFailedSendCanBeTriedAgainAndTheLetterIsKept`; `ScanSessionTests.retrySendsIdenticalBytes` |
| Nothing is sent without a press | `ReviewTests.nothingIsSentWithoutAPress`, `ScanSessionTests.nothingIsSentBeforeSend` |
| "Not sure" shows no AI text; the partial result warns and names no date | `Flow3LowConfidenceUITests` (both tests); `LowConfidenceTests.variantANeverShowsWhatTheAIWrote`, `variantBNamesNoDate` |
| An unreadable photo: tips, a second tip, a way to the sender | `Flow4UnreadableUITests.testSecondFailureAddsATipAndThePickerLeadsToTheSender` |
| One blurred page of several is told, the good pages are kept, a blank back page does not block | `ScanSessionTests.blurryUnreadableSecondPageIsUnreadable`, `blankBackPagePasses`, `noPageLeavesTheLetterUnnoticed` |
| Pages: remove one, start over | Unit: `ScanCoverTests.thePageActionsBelongToTheTappedPage`, `ScanFlowTests.startOverReplacesTakeAgainFromTwoPages`. As a UI flow: `Flow5PagesUITests.testPagesCanBeAddedRemovedAndStartedOver` |
| Saved letters: keep, turn on, list, open, delete one, delete all, turn off | `Flow6HistoryUITests` (4 tests); `FreshResultTests`, `HistoryViewTests`, `OpenedLetterTests` |
| "Delete all data" asks, then leaves a new app; a stopped deletion goes on at the next start | `DeleteEverythingUITests.testDeleteAllDataAsksAndThenLeavesANewApp`; `DeleteEverythingTests.deleteEverythingRunsAllSevenSteps`, `aStopBeforeTheLettersAreGone`, `lateAnswerAfterDeleteAllSavesNothing` |
| The app's language changes every screen and stays; the language of the explanation holds for one result | `Flow7LanguageUITests` (2 tests) |
| Settings that cannot be read before the first unlock are not written over | `AppStartTests.nothingIsDecidedOrWrittenWhileLocked`, `theFirstWriteAfterUnlockingKeepsTheRest`. Behaviour on a real locked phone: **not proven** |

## Guardrails

| Guardrail | Proof |
|---|---|
| 1 ID numbers removed on the phone | `RecallSetTests.recallModeV`, `recallModeI`; `NegativeControlTests.negativeControls`; `BoxesWithASignTests`, `PrintedFormsTests`, `BlanksBesideASignTests`. Some printed forms are **still missed**: `ai-pipeline.md` 2.6 |
| 1 No storage by default; no letter content on disk or in logs | `HistoryTests.withHistoryOffNothingIsWritten`, `NoDiskWriteTests.noDiskWriteDefaultPath`, `NoContentInLogsTests.noContentInLogs`. On a phone: **not proven** |
| 1 No letter in the app switcher | `PrivacyCoverTests.noLetterTextIsInThePicture`. The real switcher on a phone: **not proven** |
| 3 A date is shown only with its sentence | `ResultContentTests.noLetterShowsADateWithoutItsSentence`; `DeadlineLimitTests.timeLimitVectors` (app; **the server does not have this rule yet**) |
| 3 A wrong date or length in the AI's text is noticed | `UnprovenDatesTests.aWrongDateIsCaughtInEveryTextAndEveryWay`, `LengthGuardTests.vectors`. Known limits stay (`ai-pipeline.md` 7.2); not on the server yet |
| 4 The letter's text is on every result | `GuardrailUITests.testEveryResultNamesTheAIAndOpensTheLetterAndQuotesItsDeadline`. It is the last block of the page (F6, `b7904a0`) |
| 5 Safe fallback | `ResultRoutingTests.row2LowOrHumanHelpIsA`, `LowConfidenceTests.schemaInvalidUsesUnknownSender` |
| 6 Links only from the list | `AllowlistTests.nonCanonicalURLDropsLink`, `LetterComponentTests.safariViewOpensTheListedAddress`, `GuardrailUITests.testTheOfficialLinkOpensSafarisPageInTheAppAndClosesAgain` |
| 7 AI disclosure on every result | `GuardrailUITests` (first test), `ResultViewTests.theSheetComesWithTheFirstResultOnly` |
| 8 Reusable core | `tools/check_architecture.py`, `tools/check_app_rules.py --check` |
| No sender is named that the letter does not prove, and no website without it | `ResultContentTests.anUnprovenNameIsNotShown`, `theLinkNeedsAProvenSender`; `HistoryTests.aSenderWithoutProofIsNotInTheIndex`, `aTypeWithoutProofIsNotInTheIndex` |
| Nothing leaves by another door (pasteboard, sharing, Spotlight, other addresses); debug code stays out of Release | `tools/tests/test_check_app_rules.py` (`test_nothing_leaves_by_another_door`, `test_release_leaves_the_debug_folder_out`); `tools/app-tests.sh release` on the Gate 10 commit |

## Quick and slow taps

| Claim | Proof |
|---|---|
| A screen that comes takes no tap for a moment; quick taps send nothing | `ScreenLockTests.everyScreenThatComesTakesNoTapAtFirst`; `QuickTapUITests` (4 tests) |
| A red button pressed within 1 s deletes nothing and asks again | `DeletionQuestionTests.aPressInTheFirstSecondAsksAgain`, `PageActionsTests.aPressInTheFirstSecondAsksAgain` |
| The AI sheet and the history question cannot be answered by a quick tap | `ResultViewTests.theSheetTakesNoTapWhenItComes`, `FreshResultTests.theSheetsButtonsTakeNoTapAtFirst` |
| The end of a result takes no tap right after "Did this help" | `ResultViewTests.aFingerWhereAnAnswerWasReachesNoButtonAtFirst` |
| "I understand" at the first start waits 1.1 s | **Not proven** by any test: a pinned button cannot be told from a locked one by a hit test (phone list) |
| The unreadable card inside a page, and the page of the sender picker, take no quick tap | **The locks are not proven.** `QuickTapUITests` shows that a double tap does nothing wrong at these two places, but the tests are green without the locks too: the second tap never reached a button (phone list) |
| The two-finger scrub | Parts by unit test (`SettingsPagesTests.aTwoFingerScrubLeaves`, `FullTextTests.closeAndTheScrubBothCloseIt`). The gesture itself **not proven**: a UI test cannot send it |
| The swipe back | `WayBackUITests.testTheSwipeFromTheLeadingEdgeGoesBackAndTheOneFromTheTrailingEdgeDoesNot` |

## Not proven at all in this phase

- Anything on a phone: the camera and Apple's scanner, a finger, VoiceOver, Switch Control, a keyboard, a locked phone, speed. See `phase-8-device.md`, "Added in Phase 10".
- iOS 17 to 26. Everything ran on iOS 27.2.
- A real AI answer. All answers are fixtures or the mock proxy.
- Somali wording. Nothing is approved (Gate 12).

## Screens against Figma

Two comparisons at `9d60e8d`, Somali light beside the Figma frame, dark pictures alone. Norwegian, English, the largest text and movement were not compared. `design/snapshot-coverage.md` holds no result column; the result stands here and in `phase-10-review.md`.

| Comparison | States | Match | Accepted difference | Difference |
|---|---|---|---|---|
| 1: `lang.first` to `picker.contact` | 22 | 0 | 21 | 1 Major |
| 2: `result.found` to `cover` | 29 | 11 | 12 | 6 (2 Major, 4 Minor) |

One more Minor difference ran through many screens (lines of longer texts too close). 0 matches in the first half because five accepted differences return on almost every screen.

| Difference | Since then |
|---|---|
| `promise` (Somali): the link to the privacy policy was below the screen | Rows 8 pt apart (`01b1b2c`), scroll bar flashes (`d401419`). The new picture shows the link above the button, with about 6 pt to spare on a screen 874 pt high; not seen on a phone |
| `result.no_sender`: the screen did not say that the sender is unknown | Row "From: Not found" (`7e06c68`) |
| `settings.support`: asks for support, only button "No thanks" | **Open**: founder decides |
| `result.ai_sheet`: full height, a third empty | As high as its text (`8c2eaaa`) |
| `settings.policy`, `.ai_info`, `.about`: title in the page | Title in the top bar (`089b239`) |
| Lines and paragraphs of longer texts too close | F19, joined in `b7904a0` |

The fix wave also changed, after the comparisons: the first screens (`4888f0c`, `9a45a5b`), the list and "not sure" results (`7e06c68`, `2827b6f`), the end of a result (`84e5ae9`), small buttons (`93c4d7c`), headings and settings rows (`646768a`), dates in quotes (`2455771`), and F6 when joined (order of a result). The pictures were recorded again (F18) and two helpers read them beside the old ones: no text cut, no button missing. One fault, the letter's paragraphs at the largest text size, was fixed (P221). **They were not compared with Figma again.**

## Gate 10 criteria (creator's view)

| Criterion | Status |
|---|---|
| Every coverage row is `match` or an accepted difference | **Not yet**: `settings.support` waits for the founder; the changed pictures were compared with the old ones, not with Figma again |
| Flows 1 to 7 and the guardrail tests pass | All seven flows and the guardrails are written; the result of the last run stands in `phase-10-verification.md` |
| `check_app_rules.py` clean | Yes at this commit |
| Accessibility review has no blocker | Yes: 0 blockers |
| Privacy review does not block | Yes: does not block |
| Founder replies "APPROVED" | Pending |
