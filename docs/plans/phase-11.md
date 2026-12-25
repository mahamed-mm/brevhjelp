# Phase 11 — Integration and Privacy Verification Implementation Plan

> **Order:** `docs/plans/refactor-before-phase-11.md` comes first (approved 2026-12-25).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** show with evidence, first on the Mac, then on a real phone, then with the real AI, that the app keeps every privacy promise it makes.

**Architecture:** the app and the proxy exist. This phase adds the tools that look for leaks, a capture inside the Debug app that shows exactly what leaves the phone, and the checks the proxy still lacks. The phase has two halves: Parts A to E need no AWS account and no AI; Part F waits for Gate 9.

**Tech Stack:** Swift 6, SwiftUI, Network framework (Debug only), Swift Testing, XCUITest; Python 3 standard library. No new dependency.

**Spec:**

- `docs/implementation-plan.md` Phase 11 and section 6
- `docs/architecture.md` 3.6, 4, 5 (L1–L32) and 9.4–9.8
- `docs/ai-pipeline.md` 7.2 and 9.1; `docs/dpia-draft.md` (R-1 to R-30)
- `docs/preparation/traceability.md` and `docs/preparation/phone-checklist-phase-11.md` (called **P11**)
- `docs/verification/phase-8-device.md` (called **P8**), `docs/privacy-review-phase10.md` sections 5, 8 and 9

Where they disagree: `docs/decisions.md` (latest row) wins, then the DPIA, then the architecture.

## Global Constraints

- **Synthetic letters only.** No real letter is scanned before P8 item 1 (V-C) passes on a phone, and none is sent before the list in `docs/privacy-review-phase10.md` section 5 is closed.
- **No real AI call** until the DPA is in force and V1–V11 are answered (`proxy/config/approval.json`). Claude never deploys, never pushes, never calls AWS.
- **ID numbers:** committed ID-like strings use only the prefixes `010203 123`, `450607 101`, `311299 124`. Valid numbers are made at run time, stay in memory, and are never printed, logged, attached, pictured or written. A tool that finds one reports the file and a count, never the digits.
- **Paper** carries only `010203 12345`.
- **No server address is committed.** Debug stays on `127.0.0.1`, Release stays empty.
- **Debug code never ships.** `tools/app-tests.sh release` must stay green.
- **Copy:** no new sentence for the user, in any language. A missing sentence goes to the founder.
- **No new dependency and no download** without the founder's yes.
- **Phone captures** (`.pcap`, backups, container copies) stay in `~/phase11`, outside the repository. Claude never opens a `.pcap` file or a backup folder.
- **Helpers:** one look, one fix, one more test run, then hand back. At most three builders. A fault that can show a false deadline, let an ID number out or send a letter unseen is never joined open.
- **One Xcode run at a time.** The nine quick checks run before every commit.
- **Disk space:** `tools/app-tests.sh` does not start with less than 15 GB free. No new helper folder then either: tell the founder. At most three helper folders; a joined one is handed to the clean-up before the next three start.
- **Helper folders without pictures:** only a task that changes a screen gets `SnapshotTests/References` (`git sparse-checkout`).
- **Pictures are taken once,** at the end of the phase. Until then a changed picture is looked at and not committed.
- **Few documents:** one evidence file, `docs/verification/phase-11.md`, and one list for the founder.
- **Git:** branch `phase-11`, one commit for each task. The founder pushes.

## Rulings made while writing this plan (founder may overturn)

They go into `docs/decisions.md` when the plan is approved.

- **P222, two halves.** Phase 11 needs Gates 9 and 10. Gate 9 waits for the AWS account and the DPA. Everything that needs neither is done now; Part F waits.
- **P223, the proxy's missing checks are built here (Part C).** They are Claude's own list for Phase 9 Part B (`docs/ai-pipeline.md` 9.1, points 1 to 7 and 14). Nothing in them waits for the founder, and the first real answer may not come before they exist.
- **P224, capture inside the Debug app** (P11, option A). Option B needs a test certificate trusted by the phone, which weakens it. Cost: the headers iOS adds over HTTPS are seen only in Part F.
- **P225, the capture answers with the letter most like the scanned text.** The mock proxy knows only the exact text of the files, so every scanned page would end as "not sure".
- **P226, one word file.** The words for dates and time limits move to `evals/written-words.json`. The Swift table is generated from it and the proxy gets a copy, as with colours and copy keys. The words themselves do not change; the founder's Somali answers later change one file.
- **P227, no second try by the AI** when a date or a length in its own texts has no proof. The proxy does what the app does: confidence `low`, reason `quote_not_found`, `needs_human_help` true. A second try costs up to 45 s and money; the first eval shows whether it is worth it.
- **P228, no sample app for guardrail 8.** `tools/check_architecture.py` already fails when a generic target reaches a letter target. The sentence about a sample target leaves `docs/implementation-plan.md` section 6.
- **P229, the leak audit may use a letter with an ID number.** Until now only `Flow2IDNumberUITests` could. An audit without a number could not find one.
- **P230, one phone sheet.** Three lists (P8, its "Added in Phase 10", and P11) become one, in the order of the day. The old files keep their text and point to it.

## What the founder does, and when

| When | What |
|---|---|
| Before Task 21 | A bundle id for the app and one for SpikeLab, to replace `com.example.brevhjelp` |
| Before Task 21 | A yes or no: may Claude build, install and start the test apps on your iPhone (iOS 26.5)? Scanning, airplane mode, `sudo` and passwords stay yours |
| Tasks 21 and 22 | Print the letters; two sittings with the phone |
| Before a real letter is sent | The words for "ID numbers we found" (`phase-10-founder.md`, part 1) |
| Before Part F | `phase-9-founder.md`, items 1 to 9 |

The other answers in `phase-10-founder.md` can come at any time. Each becomes a small task of its own, with its own test.

## Review Focus

1. **A leak in a form the scanner does not read** (UTF-16, a binary property list, a picture without a file ending). It must be found. (Task 4: `test_finds_every_planted_leak`)
2. **The app is stopped in the middle of a letter,** not closed with Done. Nothing may be left on disk. (Task 5: flow D and flow I)
3. **A text that breaks the proxy's new readers** (one endless word, 24,000 characters, broken Unicode). It must answer in time or refuse, never hang or crash. (Tasks 9 and 12: `test_long_text_is_fast`, `test_odd_unicode_never_raises`)
4. **App and proxy disagree about a date.** Then a right explanation is lost, or a wrong one passes one side. (Tasks 12 to 15: the same vector files on both sides)
5. **The capture in a build that ships,** or the capture taking a letter that was meant for a real server. (Task 3c: `release` looks for it; Task 3a: `captureListensOnlyOnThisDevice`)

## File Structure

| File | Responsibility |
|---|---|
| `tools/print_letters.py` | Writes the pages to print from `evals/letters/` and the made-up forms |
| `App/Debug/DebugCapture.swift` | Listens on this device, keeps requests in memory, answers |
| `App/Debug/DebugReplies.swift` | Chooses the letter most like the text it was sent |
| `App/Debug/DebugCaptureView.swift` | Shows the requests and sets the kind of answer |
| `tools/leak_audit.py` | Looks through a copy of the app's folder |
| `tools/leak-audit.sh` | Runs each flow in the simulator, then the scan |
| `AppUITests/LeakFlowsUITests.swift` | Flows A to I |
| `evals/written-words.json` | Every word that means a date, a month, a unit or a limit |
| `tools/gen_words.py` | Makes `DocumentCore/Sources/LetterSchema/WrittenWords.swift` from it |
| `proxy/brevhjelp_proxy/written_lengths.py`, `written_dates.py`, `own_texts.py` | The readers, and the rule for the AI's own texts |
| `docs/verification/phase-11-phone.md` | The one phone sheet |

---

## Part A — Ready for the phone

### Task 1: Letters and forms to print

**Files:** Create `tools/print_letters.py`, `tools/tests/test_print_letters.py`.

**Interfaces:** Produces `build/print/letters.html` and `build/print/forms.html` (git-ignored); `python3 tools/print_letters.py` prints both paths.

- [ ] **Step 1: Tests.** `test_every_letter_is_there` (L01 to L20, L05 on two pages); `test_only_the_letter_text_is_printed` (no "Expected output", no JSON, no letter id on the page); `test_the_token_becomes_the_fake_number` (`[ID number removed]` → `010203 12345`, and no other 11-digit run that passes the check digits); `test_every_page_breaks` (one `break-after: page` for each page); `test_forms` (five forms: boxes narrow, boxes wide, two boxes with a heading between, two-column letterhead with "Faks:" above its number, invoice table with invoice date, due date, amount and KID).
- [ ] **Step 2:** Run `python3 -m unittest tools/tests/test_print_letters.py`. Expected: FAIL, no module.
- [ ] **Step 3: Implement** `letters(root: Path) -> list[Page]` and `render(pages: list[Page]) -> str`. A4, 11 pt serif, black on white, no logo and no colour of any authority. Reuse `evals/tools/letters.py` for reading.
- [ ] **Step 4:** Same command passes. Open both files in the browser pane and look at one page of each.
- [ ] **Step 5: Commit** `feat: letters and forms to print for the phone test`.

### Task 2: One phone sheet

**Files:** Create `docs/verification/phase-11-phone.md`. Modify `phase-8-device.md` and `phone-checklist-phase-11.md` (one line at the top that points to it).

- [ ] **Step 1:** Write three sittings. **Sitting 1:** P8 items 1 to 6, item 1 first; stop if it fails. **Sitting 2:** flows A to I, P11 checks 2 to 9 and 11, and P8 "Added in Phase 10" A to F. **Sitting 3 (after Gate 9):** P11 checks 1 and 10.
- [ ] **Step 2:** For each step: who does it, what to press, what must happen, where the answer is written. Merge doubles (the app switcher stands in three lists, folders in three, quick taps in two). Use the names on the buttons of the finished app, in Somali and English.
- [ ] **Step 3:** At the end a table: every item of the three old lists and its place in the new one, so that none is lost. The number of rows equals the number of items.
- [ ] **Step 4:** Bring "Before you start" up to date (the signing team now stands in `Config/Signing.xcconfig`). Add what nothing proves today: quick taps at the picker page and the "could not read" card, and the 1.1 s wait on "I understand" at first launch.
- [ ] **Step 5:** privacy-reviewer and accessibility-reviewer read it. **Commit** `docs: one phone sheet for Phase 11`.

### Task 3a: The capture listens

**Files:** Create `App/Debug/DebugCapture.swift`, `AppTests/DebugCaptureTests.swift`. Modify `App/Debug/DebugLaunch.swift`.

**Interfaces:**
- Produces `struct CapturedRequest: Sendable { let method: String; let path: String; let headers: [(name: String, value: String)]; let body: Data; let date: Date }`
- Produces `final class DebugCapture: Sendable { init(port: UInt16, answer: @escaping @Sendable (Data) -> Data); func start() async throws -> URL; func stop(); var requests: [CapturedRequest]; var mode: Mode }` with `enum Mode { case answer, late(seconds: Double), error(status: Int) }`
- `DebugLaunch` reads `BH_CAPTURE=1`. On a real phone the capture always runs in Debug, on 8787; in the simulator only with the key, on a free port, because 8787 there is the Mac's mock proxy.

- [ ] **Step 1: Tests.** `captureListensOnlyOnThisDevice` (the listener's local endpoint is 127.0.0.1); `keepsEveryHeaderAndTheWholeBody`; `twoSendsAreTwoRequests`; `theAppSendsOnlyWhatIsAllowed` (through `LiveExplainer`: body keys exactly `schema_version`, `text`, `page_count`; `Accept-Language: *`; `User-Agent: Brevhjelp/1`; `Accept: application/json`; `Content-Type: application/json; charset=utf-8`; beyond these only `Host`, `Content-Length`, `Accept-Encoding`, `Connection`); `errorModeIsAServiceFailure`; `lateModeCanBeStopped`; `nothingIsWrittenToDisk`.
- [ ] **Step 2:** Run through `xcode-turn.py` with `-only-testing:AppTests/DebugCaptureTests`. Expected: FAIL, unknown type.
- [ ] **Step 3: Implement** with `NWListener`, as `DocumentCore/Tests/PipelineTests/LocalStub.swift` does. Inside `#if DEBUG`.
- [ ] **Step 4:** Tests pass. **Commit** `feat: the Debug app can show what it sends`.

### Task 3b: The capture answers with the right letter

**Files:** Create `App/Debug/DebugReplies.swift`, `AppTests/DebugRepliesTests.swift`. Modify `tools/sync_fixtures.py` (writes the letters to `App/Debug/Letters/` too), `project.yml`.

**Interfaces:** Produces `struct DebugReplies: Sendable { init(bundle: Bundle); func reply(to body: Data) -> Data }`. Likeness is the share of the letter's different words that the sent text holds; below one half the reply is `{}`.

- [ ] **Step 1: Tests.** `eachLetterFindsItself` (L01 to L20); `aLetterReadWithMistakesFindsItself` (every tenth word changed, lines joined); `anotherTextGetsNoAnswer`; `aBrokenBodyGetsNoAnswer`.
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement.** **Step 4:** Tests and `python3 tools/sync_fixtures.py --check` pass. (The letters stand in `DocumentCore/Tests/TestMaterial/Letters`; the Debug folder needs a copy of its own, because test material may not reach the app.)
- [ ] **Step 5: Commit** `feat: the capture answers a scanned letter`.

### Task 3c: The capture's screen, and proof that it does not ship

**Files:** Create `App/Debug/DebugCaptureView.swift`, `AppTests/DebugCaptureViewTests.swift`. Modify `App/BrevhjelpApp.swift` (inside `#if DEBUG`), `tools/app-tests.sh`, `tools/tests/test_app_tests_sh.py`.

- [ ] **Step 1: Tests.** `showsEveryHeaderAndField`; `choosesTheKindOfAnswer` (answer, 20 s late, error 500); `saveWritesOneFileToTmp` (only after a press; the next start removes it). In `test_app_tests_sh.py`: `test_release_with_a_letter_file_fails`, `test_release_with_the_capture_fails`.
- [ ] **Step 2:** Expected: FAIL.
- [ ] **Step 3: Implement.** Shaking the phone opens the screen. `check_release` also fails when the built app holds a folder `Letters` or a file `L[0-9][0-9]*`.
- [ ] **Step 4:** Tests pass; `tools/app-tests.sh release` passes. As a control, once with the exclusion in `project.yml` removed: it must fail. Put the line back.
- [ ] **Step 5: Commit** `feat: a Debug screen for the capture, never in the app that ships`.

---

## Part B — The leak audit on the Mac

### Task 4: The scanner for leaks

**Files:** Create `tools/leak_audit.py`, `tools/tests/test_leak_audit.py`.

**Interfaces:** Produces `scan(container: Path, words: list[str], before: set[str]) -> list[Finding]`, `Finding(path: str, kind: str, count: int)`, kinds `word`, `picture`, `id_number`, `new_file`, `switcher_picture`. Command: `python3 tools/leak_audit.py CONTAINER --words FILE --before FILE [--history-on]`; exit 1 on any finding that is not allowed.

- [ ] **Step 1: Tests.** `test_finds_every_planted_leak`: the canary `CANARY-7Q4Z-NOT-LETTER` as UTF-8, UTF-16 (both orders), inside a binary property list, inside a SQLite file; JPEG, PNG and HEIC without a file ending; a valid number made in the test, with and without a space. `test_never_prints_what_it_found` (output holds neither the canary nor any digit of the number). `test_allowed_files`: `Library/Preferences/<bundle id>.plist` and Apple's `com.apple.metal` index files (R37) are not `new_file`, but are still searched. `test_history_on`: words are allowed only under `Library/Application Support/History`; pictures and ID numbers nowhere. `test_missing_folder_is_an_error` (an empty or wrong path never passes).
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement.** Pictures of the app switcher (`Library/SplashBoard`) are listed as `switcher_picture`, to be looked at by eye, not failed.
- [ ] **Step 4:** Tests pass. **Commit** `feat: a scanner for what the app leaves on disk`.

### Task 5: Every flow, then the scan

**Files:** Create `AppUITests/LeakFlowsUITests.swift`, `tools/leak-audit.sh`. Modify `docs/architecture.md` 5 (evidence column).

**Interfaces:** Consumes Task 4, `XCUIApplication.brevhjelp(…)` and `AppUITests/Support/Flows.swift`.

- [ ] **Step 1:** One UI test for each flow, with L02: **A** send, result, Done; **B** preview, leave; **C** L05, remove a page, start over; **D** send and Stop while it waits; **E** error, leave; **F** history on, send, Done; **G** open the saved letter, delete it; **H** save, "Delete all data"; **I** stop the app on the result, without Done.
- [ ] **Step 2:** `tools/leak-audit.sh`: start the mock proxies as `app-tests.sh` does; list the files once before; for each flow run its test, find the folder with `xcrun simctl get_app_container <iPhone 17> <bundle id> data`, and scan it **before the app starts again**.
- [ ] **Step 3: Control.** Run it once with a build that writes the canary to `tmp` in flow A. It must fail. Take the line out.
- [ ] **Step 4:** Run it whole. Expected: A to E and I leave only settings, counters and Metal files; F holds words only under `History`, and no picture and no ID number; G and H leave no letter.
- [ ] **Step 5: The cache that was not empty.** On 25 December 2026 `deleteEverythingRunsAllSevenSteps` failed twice in 46 runs: a response that the test had put into `URLCache.shared` was still there ten seconds after "Delete all data". Cause not found. Ruled out as the only cause: a late write to disk (24 of 24 fresh starts passed), the test's own search through all files (8 of 8), a new install (16 of 16). The app stores nothing in that cache: `ExplainClient` has none, and `ContainerPurge` is the only code that names it. Look in flow H whether `Library/Caches` holds anything of a letter, and find the cause or say in writing why it cannot matter. Do not only make the test wait longer.
- [ ] **Step 6:** A finding stops the task and becomes a task of its own. **Commit** `test: leak audit of all flows in the simulator`.

### Task 6: Logs, in the build that ships

**Files:** Modify `DocumentCore/Tests/DiagnosticLogTests/LogTests.swift`, `tools/check_architecture.py`, `tools/tests/test_check_architecture.py`, `tools/app-tests.sh`.

- [ ] **Step 1: Tests.** `eventReachesOSLogStore` compares the whole message with `"decode failed 3"` instead of asking for a "3" (T3a). `test_log_file_may_make_a_logger_but_not_print` (T1b: the exception for `Log.swift` covers `Logger(` only). `test_assertion_with_a_value_is_refused` (`precondition`, `assert`, `assertionFailure`, `fatalError`, `preconditionFailure` with `\(` in the message).
- [ ] **Step 2:** The two Python tests fail first. **Step 3: Implement.**
- [ ] **Step 4:** `tools/app-tests.sh release-logs` runs `PipelineTests` with `-configuration Release ENABLE_TESTABILITY=YES`. Expected: `noContentInLogs` and the disk tests pass in Release.
- [ ] **Step 5: Commit** `test: no letter text in the log, also in Release`.

### Task 7: Close the gaps in the rules

**Files:** Modify `tools/check_app_rules.py`, `tools/check_architecture.py`, their tests, `proxy/tests/test_canary.py`, `DocumentCore/Tests/RedactionTests/ChecksumTests.swift`. Create `proxy/tests/test_only_way_out.py`.

- [ ] **Step 1: Tests, one for each gap of `traceability.md`.**
  - R-28: `test_translation_is_refused` (`import Translation`, `TranslationSession`, `translationTask` in `App/` and `DocumentCore/Sources`).
  - R-16: `test_a_second_package_is_refused` (in `project.yml` and in `DocumentCore/Package.swift`).
  - R-12: `test_plist_doors_are_refused` (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`, `UIBackgroundModes`, `NSUserActivityTypes`).
  - R-28, proxy: `test_bedrock_is_the_only_client` (reads the imports: `boto3` and `botocore` only in `providers/bedrock.py`; `socket`, `http.client`, `urllib.request`, `ssl`, `smtplib`, `ftplib` nowhere; `http.server` only in `local.py`).
  - R-2: `test_nothing_is_written_to_a_file` (an audit hook on `open` in write mode around every path of the canary test, with a control that writes one).
  - M11 of the Phase 8 review: `anUnlabelledNumberIsRemovedAfterOCR` (`PipelineTests`: until now every number that went through real text recognition had "Fødselsnummer:" before it).
  - R-23: `impossibleDatesAreStillRemoved` (numbers with day 00 or month 99 and right check digits, made in the test).
- [ ] **Step 2:** The rule tests fail first; the last four may pass at once, and then a control proves that they can fail.
- [ ] **Step 3: Implement.** **Step 4:** All nine quick checks and both suites pass. **Commit** `test: rules for the gaps of the traceability table`.

---

## Part C — What the proxy must know before the first real answer

Order: 8, then 9 and 11 side by side, 10 after 9, 12 to 15 one by one after 11. 16, 17 and 18 are independent.

### Task 8: One word file

**Files:** Create `evals/written-words.json`, `tools/gen_words.py`, `tools/tests/test_gen_words.py`, `DocumentCore/Sources/LetterSchema/WrittenWords.swift` (generated). Modify `WrittenDates.swift` (lines 1484 to 1874), `LengthGuard.swift`, `NorwegianDates.swift`, `tools/sync_contract.py`, `proxy/brevhjelp_proxy/contract/__init__.py`, `.github/workflows/ci.yml`.

**Interfaces:** Produces `contract.WORDS: dict` in Python and `enum WrittenWords` in Swift, each with one member for each group of the file. `python3 tools/gen_words.py [--check]`.

- [ ] **Step 1: Tests.** `test_swift_is_in_step_with_the_file`, `test_a_changed_word_fails_the_check`, `test_every_norwegian_and_english_limit_word_has_two_sentences` (one that is a limit, one that is not), `test_somali_limit_words_wait_for_the_founder` (each has `"confirmed": false` and no sentence: nobody but the founder writes Somali).
- [ ] **Step 2:** Expected: FAIL.
- [ ] **Step 3: Move the words.** Not one is added, removed or changed. Before and after, print all sets sorted and compare; the difference must be empty.
- [ ] **Step 4:** All package tests pass. CI runs `gen_words.py --check`. **Commit** `refactor: the words for dates and limits stand in one file`.
- [ ] **Step 5: Split what is left of `WrittenDates.swift`** into four files by its own parts: characters, pieces, dates, time limits. Code is moved and not changed; `private` becomes `fileprivate` or internal only where the split needs it. All package tests pass. **Commit** `refactor: the reader of dates in four files`.

### Task 9: The proxy reads lengths

**Files:** Create `proxy/brevhjelp_proxy/written_lengths.py`, `proxy/tests/test_written_lengths.py`.

**Interfaces:** Produces `find(text: str, *, somali: bool = False) -> list[Found]`; `Found(length: Length, meaning: str, in_weeks: bool)`; `Length(count: float, unit: str, working: bool)`; `Found.is_proven_by(lengths: set[Length]) -> bool`. Same behaviour as `WrittenLengths` in `LengthGuard.swift`.

- [ ] **Step 1: Tests.** `test_words_and_digits` ("6 uker" and "seks uker" are 42 days; "24 timer" one day; "et år" 12 months); `test_how_often_is_no_length` ("hver 14. dag" is `interval`); `test_working_days`; `test_long_text_is_fast` (24,000 characters under 1 s); `test_odd_unicode_never_raises`.
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement.** **Step 4:** Tests pass. **Commit** `feat: the proxy reads lengths of time`.

### Task 10: A length without proof

**Files:** Create `proxy/brevhjelp_proxy/own_texts.py`. Modify `postprocess.py` (`finish`, right after `verify`), `proxy/tests/test_explanation_length.py`, `test_postprocess.py`.

**Interfaces:** Produces `lengths_proven(expl: dict, text: str) -> bool` and `mark_unproven(expl: dict) -> dict` (P227).

- [ ] **Step 1: Tests.** The 308 vectors of `evals/explanation-length-vectors.json` run instead of being skipped. `test_unproven_length_is_low_confidence` (confidence `low`, reason `quote_not_found`, `needs_human_help` true, one call to the AI). `test_all_letters_keep_their_answer` (L01 to L20 unchanged).
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement** the rule of `LengthGuard.apply`. **Step 4:** Proxy and eval suites pass. **Commit** `feat: the proxy refuses a length the letter does not hold`.

### Task 11: The proxy reads dates, first half: the pieces

**Files:** Create `proxy/brevhjelp_proxy/written_dates.py`, `proxy/tests/test_written_dates.py`, `evals/written-dates-vectors.json`, `DocumentCore/Tests/LetterSchemaTests/WrittenDatesVectorTests.swift`.

**Interfaces:** Produces the token and atom readers (`_tokens(text)`, `_atoms(tokens)`; `WrittenDates.swift` lines 50 to 470). The vector file holds `{id, text, somali, dates: [{day, month, year, short_year, inherited, standing, is_time_limit, is_untied}]}`.

- [ ] **Step 1:** The Swift test `vectors` writes the file when `RECORD_VECTORS=1` and otherwise compares. Its texts: every sentence of `WrittenDatesTests`, L01 to L20, and every text of the limit, anchor and length vectors. No text is invented and none holds a valid ID number.
- [ ] **Step 2: Tests in Python.** `test_numeric_forms` ("23.01.2027", "23.1.27", "23/1-2027", "2027-01-23", "15. 01. 2027"); `test_time_amount_and_section_are_no_dates` ("kl. 09.10", "kr 1.250", "§ 3.4").
- [ ] **Step 3:** Expected: FAIL. **Step 4: Implement the pieces.** **Step 5:** Tests pass. **Commit** `feat: the proxy takes dates apart`.

### Task 12: Second half: the dates

**Files:** Modify `written_dates.py`, `test_written_dates.py`.

**Interfaces:** Produces `find(text: str, *, somali: bool = False) -> list[Found]` with `Found(day, month, year, standing, is_time_limit, is_untied)`.

- [ ] **Step 1: Tests.** Every vector, compared on day, month, year and standing only; `test_long_text_is_fast`; `test_odd_unicode_never_raises`; `test_somali_mar_and_dis_need_a_year` (P202).
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement** the finder without the marks for limits. **Step 4:** Tests pass. **Commit** `feat: the proxy finds written dates`.

### Task 13: Which dates are time limits

**Files:** Modify `written_dates.py`, `test_written_dates.py`.

- [ ] **Step 1: Tests.** Every vector, now with `is_time_limit` and `is_untied`; each pair of sentences in `evals/written-words.json`.
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement** (`WrittenDates.swift` lines 870 to 1480). **Step 4:** Tests pass. **Commit** `feat: the proxy knows a time limit from another date`.

### Task 14: A deadline must be a time limit of the letter

**Files:** Modify `proxy/brevhjelp_proxy/verify.py` (step 4), `anchor.py`, `proxy/tests/test_deadline_limit.py`.

**Interfaces:** Produces `anchor.names_counted_limit(text: str) -> bool` (as `DeadlineAnchor.namesCountedLimit`) and `verify._may_be_time_limit(day: date, text: str) -> bool` (as `QuoteGuard.mayBeTimeLimit`).

- [ ] **Step 1:** The 257 vectors run instead of being skipped. **Step 2:** Expected: FAIL.
- [ ] **Step 3: Implement** (P199, P203, P208 to P211; not for appointment letters). **Step 4:** Proxy and eval suites pass; L01 to L20 keep their deadlines. **Commit** `feat: the proxy refuses a date that is no time limit`.

### Task 15: Dates in the AI's own texts

**Files:** Modify `own_texts.py`, `postprocess.py`. Create `evals/explanation-date-vectors.json`, `proxy/tests/test_explanation_date.py`. Modify `DocumentCore/Tests/LetterSchemaTests/DateGuardTests.swift` (reads the same file).

**Interfaces:** Produces `dates_proven(expl: dict, text: str) -> bool`, same rule as `DateGuard.apply` (P123, P132).

- [ ] **Step 1:** Move the cases of `DateGuardTests.swift` into the vector file; both sides run it. **Step 2:** Python fails. **Step 3: Implement.** **Step 4:** All suites pass, with no test left skipped for a missing reader. **Commit** `feat: the proxy refuses a date the letter does not hold`.

### Task 16: More ways to write a date in a quote

**Files:** Modify `evals/deadline-limit-vectors.json` first, then `NorwegianDates.swift` and `proxy/brevhjelp_proxy/dates.py`.

- [ ] **Step 1:** New vectors that must pass: "15. jan. 2027", "15. 01. 2027", "15/1-2027", "15/01/2027", "2027-01-15"; and that must fail: "1/2027", "15/13/2027", "31. feb. 2027", "kap. 15. 01. 2027", a phone number and a case number with the same shape. Both counts in the tests go up by the same number.
- [ ] **Step 2:** Both sides fail. **Step 3: Implement in both.** **Step 4:** Both pass. **Commit** `feat: five more ways to write a date in a quote`.

### Task 17: A label on the line above a number

**Files:** Modify `evals/sender-phone-vectors.json` first, then `QuoteGuard.swift` (`beforeOnLine`) and `verify.py` (`_phones`).

- [ ] **Step 1:** New vectors: "Faks:" alone on the line above → no number; "Telefon:" alone above → the number; "Org.nr:" alone above → none; a line above that holds more than a label → as today; a page mark between → as today.
- [ ] **Step 2:** Both sides fail. **Step 3: Implement:** the line above counts only when it holds nothing but a label. **Step 4:** Both pass. **Commit** `fix: a fax number under its label is not a number to call`.

### Task 18: The prompt and the score for the link

**Files:** Modify `docs/ai-pipeline.md` section 5 (then `sync_contract.py`), `evals/tools/score.py` (`_link_ok`), `evals/tools/test_score.py`.

- [ ] **Step 1: Test.** `test_link_needs_a_proven_sender`: an answer with the right key but without `sender_source_quote` counts as a miss.
- [ ] **Step 2:** Expected: FAIL. **Step 3:** Implement. Add two English lines to the prompt: repeat a length with the number and unit that the letter uses; never write a date that was worked out. No Somali is written; the `[SO:` places stay.
- [ ] **Step 4:** Suites and `sync_contract.py --check` pass. **Step 5:** Mark points 1 to 7 and 14 of `docs/ai-pipeline.md` 9.1 as done, with their commits. **Commit** `feat: two rules for the prompt, and a stricter score for links`.

---

## Part D — Papers

### Task 19: DPIA and architecture say what is true

**Files:** Modify `docs/dpia-draft.md`, `docs/architecture.md` (4.1, 5), `docs/implementation-plan.md` (section 6, V-G lines).

- [ ] **Step 1:** privacy-reviewer writes every row of `docs/privacy-review-phase10.md` section 9 into the DPIA. What is not known stays marked as not known. No legal question is answered.
- [ ] **Step 2:** The stale rows R-9, R-18, R-22, R-26 and R-27 get the text proposed in `traceability.md`. R-27 (Apple gives no statement that text recognition stays on the phone) goes to the founder as a question.
- [ ] **Step 3: Commit** `docs: the DPIA describes the app as it is`.

### Task 20: The traceability table

**Files:** Move `docs/preparation/traceability.md` to `docs/verification/phase-11-traceability.md` and update it.

- [ ] **Step 1:** R-1 to R-30 and G1 to G8. Each row: the test or the phone item, the commit of the run, the result. A test that exists but was not run on the final commit counts as open.
- [ ] **Step 2:** privacy-reviewer reads every row against the code. **Commit** `docs: every privacy requirement and its proof`.

---

## Part E — The phone (founder and Claude together)

### Task 21: Sitting 1, the basics

Needs Tasks 1 and 2, the bundle ids and the founder's word on the phone.

- [ ] **Step 1:** Put the bundle ids into `project.yml`, run `xcodegen generate`, build SpikeLab and the app for the phone. (Only with the founder's yes does Claude install and start them.)
- [ ] **Step 2, founder:** V-C (P8 item 1): airplane mode, then with a capture of the network. **If it fails, everything stops here.**
- [ ] **Step 3:** `PipelineTests` and `SecureStoreTests` on the phone (P8 items 4 and 5). `savedFilesHaveCompleteProtection` must pass, not be skipped.
- [ ] **Step 4, founder:** orientation, reading order, the cover (P8 items 2, 3 and 6b).
- [ ] **Step 5:** Claude writes the results and verdicts. A fault becomes a small task. **Commit** `docs: first phone sitting`.
- [ ] **Step 6:** When every SpikeLab item has its verdict, `SpikeLab/` goes, with its target and `RedactionChipText`, which only it uses. **Commit** `chore: SpikeLab has done its work`.

### Task 22: Sitting 2, the app

Needs Tasks 3a to 5 and a passed V-C.

- [ ] **Step 1, founder:** the flows A to I, the capture, the app switcher, backups, search, quick taps, VoiceOver, the largest text and the made-up forms, by the phone sheet.
- [ ] **Step 2:** Claude lists and copies the app's folder with `devicectl` after each flow, if the founder has said yes, and runs `tools/leak_audit.py` on the copy. A folder missing from the copy is written down as "not seen", never as "empty".
- [ ] **Step 3:** Compare each captured request with the list in Task 3a and with the preview on the phone.
- [ ] **Step 4:** Results, verdicts, new tasks. **Commit** `docs: second phone sitting`.

**STOP after Task 22:** a summary to the founder. Parts A to E are complete; Part F waits for Gate 9.

---

## Part F — With the real server and the real AI (after Gate 9)

### Task 23: A build for staging

**Files:** Create `Config/App-Staging.plist`. Modify `project.yml`, `tools/check_app_rules.py`, its tests, `AppTests/EndpointTests.swift`, `.gitignore`.

- [ ] **Step 1: Tests.** `test_staging_address_is_not_committed` (the file holds exactly `https://$(BH_STAGING_HOST)/v1/explain`; the host stands in a git-ignored file); `test_staging_leaves_the_debug_folder_out`; without a host the app sends nothing.
- [ ] **Step 2:** Expected: FAIL. **Step 3: Implement** a configuration `Staging`, a copy of Release. **Step 4:** Tests pass; `release` stays green. **Commit** `build: a test build that sends to staging`.

### Task 24: Sitting 3, paper to answer

- [ ] **Step 1, founder:** L01 to L20 from paper, with P11 check 1; the addresses the phone contacts, with check 10.
- [ ] **Step 2:** Claude compares with `evals/letters/`. A less careful result than expected is a fail; a more careful one is written down and counted.
- [ ] **Step 3: Commit** `docs: third phone sitting`.

### Task 25: Reviews, evidence and Gate 11

- [ ] **Step 1:** privacy-reviewer (can block), ios-architect and a code reviewer read the whole branch. One round of fixes.
- [ ] **Step 2:** The last run on the final commit: all suites, `release`, `release-logs`, `leak-audit.sh`, the nine checks.
- [ ] **Step 3:** `docs/verification/phase-11.md` with claims, review and verification; no open row in the traceability table, or a residual that the founder accepted in writing. Update `CLAUDE.md` and `docs/decisions.md`.
- [ ] **Step 4: STOP: Gate 11.**

## Not in this phase

- Somali approval, calibration of the limits for blur, and repairs of drawing cost: Phase 12. The cost itself (review minor m11) is measured in sitting 2, with the list "Speed".
- The behaviour the founder still has to choose (`phase-10-founder.md`, part 4), until it is chosen.
- Face ID on saved letters (architecture Q7), privacy policy text, app icon, privacy manifest.
