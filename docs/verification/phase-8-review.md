# Phase 8 independent review (whole branch)

- **Reviewer:** final whole-branch reviewer (read-only, Task 18 Step 3, ruling R43).
- **Range:** `ed4ed05..68ac9c9` on `phase-8`, 28 commits, 98 files.
- **Checked against:** `docs/plans/phase-8.md` (Global Constraints, Review Focus, Tasks 1–18, Gate 8 criteria) and its Spec list: `docs/architecture.md`, `docs/ai-pipeline.md` (2, 6, 7, 8), `evals/README.md` 6, `docs/decisions.md`. I also used the ledger `.superpowers/sdd/phase-8/progress.md` (R1–R43 and the deferred minors).
- **How I read it:** in passes, not as one diff.
  1. Every production source file under `DocumentCore/Sources` (final state), read in full.
  2. The PipelineTests target and the Redaction test support.
  3. The diffs of the docs and CI.
  4. The device checklist and the claims.
  5. SpikeLab S4 and `project.yml`, for the V-F question.
- **Checks run (read-only):**
  - `python3 tools/check_architecture.py` → `architecture OK`
  - `python3 tools/sync_fixtures.py --check` → `fixtures in sync (20 letters, 2 vector files, 2 pipeline fixtures)`
  - No test suite was run, as instructed. Test results below come from the claims and the task reports.

## Strengths

- **The privacy boundary is enforced by the type graph, not by convention.**
  - `RedactedText.init(engineOutput:)` is internal (`RedactedText.swift:9`).
  - `ExplainRequest.make` accepts only `RedactedText` (`ExplainRequest.swift:24`).
  - `ExplainClient`'s closure cannot reach `Capture` or `Recognition`. `check_architecture.py:119-132` proves this transitively, and both `ExplainClient` and `SecureStore` are forbidden to import `DocumentText`.
  - The M2 fix (Task 1) is done properly: the text model lives in a Vision-free target.
- **The checksum path is stronger than the spec's maximal-run wording.**
  - It searches windows (`CandidateScanner.swift:165-265`, R16/R18/R21): every contiguous window of whole groups totalling 11 digit-like characters is tested, with the 2.2 limits applied per window.
  - Leading and trailing confusables can be trimmed, and a page marker always ends a stretch.
  - So a valid ID next to a date, a year, spaced digits or a glued table border is still found.
  - I traced the `break` bound at `:180` and the trim loops at `:181-190` and found no window they skip.
- **The redaction engine is careful.**
  - It works on UTF-8 offsets, merges overlapping ranges, replaces from right to left, and computes token spans arithmetically (`RedactionEngine.swift:30-78`).
  - Descriptions and mirrors give counts only, here and on every DocumentText type (R11).
- **Founder decisions are implemented exactly.**
  - The 30/30 recall set fails on any miss, and the R-number is the only thing printed (`RecallSetTests.swift:143-174`).
  - The label rule, as confirmed: 10–12 runs, a 40-character end-anchored window, the same or previous line, and a leading word boundary (`NorwegianIDRule.swift:76-110`).
  - Zero-width removal before the whitespace collapse, in a single scalar pass (`QuoteNormaliser.swift:36-54`), with the Python reference and both vector files changed first (Task 8).
- **QuoteGuard can only remove or lower.**
  - Every branch nulls a field, removes an item or caps `high` to `medium` (`QuoteGuard.swift:25-116`). Nothing is added except reasons and uncertain fields.
  - The token rule and the page-marker rule sit in the base check (`QuoteCheck.swift:16-17`), so they cover every field.
  - Review Focus 2 holds.
- **The Gate 7 fallbacks are all present in code.**
  - V-B: `ContainerPurge.purgeScratch`.
  - V-F: SwiftUI `privacyCover()`, plus a UIKit window at `.alert + 1`, plus `ignoreSnapshotOnNextApplicationLaunch`.
  - V-G: `ExplainFailure` has no offline case, so a later screen cannot show the offline sentence without changing this type.
  - V-L: `Log` takes only `StaticString` and `Int` (`Log.swift:13-21`), and it is the only `Logger` in Sources.
- **Network hardening goes beyond the plan.**
  - Ephemeral session, no cache, no cookies, no credential storage, `waitsForConnectivity` off (`ExplainClient.swift:43-50`).
  - The app sets exactly four headers, and `Accept-Language` is the constant `*`.
  - Redirects are refused (R34, L32). The re-review showed the delegate really runs.
  - The body of a non-2xx response is never decoded or logged.
- **The end-to-end privacy tests are honest about what they prove.**
  - The canary and the generated number are rendered into the page image, so they pass through OCR (R40 fix round).
  - The after-snapshot waits until the disk settles, so a late write is caught.
  - Each exemption is listed with its ruling, and changed exempt files are content-checked (R42).
  - Failures print counts or booleans only.
  - The mutation checks showed that each test fails on its own leak.
- **The ledger is a good record.** 43 rulings, each with its cost if wrong, and decision rows written for every interpretation that affects privacy.

## Findings

### Critical

None. I found no path in the production code by which unredacted letter text, a valid ID number or letter content reaches the network, the disk (history off) or the unified log.

### Important

**I1. V-F has no device evidence for the shipped code, and the checklist presents the Phase 7 spike as "the same mechanism" when it is not.** Fix before Gate 8.

- **Where:**
  - `docs/verification/phase-8-device.md:138` (claim of the same mechanism) and `:139` (6b deferred).
  - `SpikeLab/Spikes/SnapshotCoverSpike.swift:35-40` (what the spike actually observes).
  - `DocumentCore/Sources/PrivacyUI/PrivacyCoverController.swift:40-49` (what the shipped code observes).
  - `project.yml:31-56` (SpikeLab does not link DocumentCore).
  - `docs/decisions.md:109`.
- **What differs:**
  - The Phase 7 S4 cover subscribes to `UIApplication.willResignActiveNotification` through a Combine publisher.
  - The shipped `PrivacyCoverController` observes `UIScene.willDeactivateNotification` with a block it expects to run synchronously.
  - The notification, the delivery path and the timing are all different. Timing is exactly the open risk of L14, "the least certain control".
  - Decision row 109 still names `willResignActive`, while the plan and the code use the scene notification. No row records that change.
- **Failure scenario:**
  - The founder runs 6a, sees the cover in the switcher, and Gate 8 records V-F as checked.
  - Phase 10 then ships `PrivacyCoverController`, whose scene notification may be delivered later than the snapshot (for example on the slow half-swipe or an incoming call).
  - The letter text then appears in the app-switcher card, and the only device evidence was for different code.
  - The founder is already doing a device session for Gate 8, so doing V-F later needs a second session.
- **Fix:**
  1. Add the DocumentCore products `PrivacyUI` and `Redaction` to the SpikeLab target in `project.yml`.
  2. Add a small S4b screen that calls `PrivacyCoverController.shared.install(in:)` on its window scene, wraps its content in `.privacyCover()`, and shows fake text through `SensitiveText` and a `RedactionChipText`. The `RedactedText` comes from `RedactionEngine(rules: [NorwegianIDRule()])` on a fake line that holds an invalid committed number.
  3. Regenerate the project with xcodegen.
  4. Rewrite 6a so it no longer says "same mechanism", and make 6b runnable at Gate 8.
  5. Add a decision row: the overlay is keyed on `UIScene.willDeactivateNotification`, not `willResignActive`, and the SwiftUI cover shows on `scenePhase != .active`.
  6. Pair this with deferred minor 15a below, so the device run tests the final delivery path.

### Minor

**M1. A single over-long page is cut by character count, which can split an ID number. The unlabelled remainder then escapes both paths.** Fix before Gate 8 (cheap).

- **Where:** `DocumentText/PageLimits.swift:30-33` and `:50-54`.
- **How it fails:**
  - `cut` keeps `String(string.prefix(remaining))` of the last line. `PageLimits` runs before redaction (it returns a `RecognizedDocument`).
  - If an 11-digit ID sits across the 40 000-character boundary, 1–10 of its digits survive.
  - The checksum path needs 11 digits, and the label path needs 10–12 digits and a label. So an unlabelled 10-digit prefix is sent, and 10 digits of a fødselsnummer determine the 11th.
- **Likelihood:** low. A physical A4 page OCRs to roughly 3–8 k characters.
- **Fix:** cut back to the last whitespace before the limit, or step back over any trailing digit-like or separator characters before cutting. Pin it with a test that puts a generated number across the boundary.

**M2. The claims overstate LetterReview.** Fix before Gate 8.

- **Where:** `docs/verification/phase-8-claims.md:36`.
- **What is wrong:** row 13 claims "sender, type, letter date, deadline sentence, phone/email". `ReadBack` (`LetterReader.swift:19-31`) has only `sender`, `letterDate` and `dateSentence`. There is no type and no phone or email.
- **Wording:** "deadline sentence" contradicts the type's own rule ("never computes or labels a deadline").
- **Why it matters:** the verifier marks claims as passed or failed, and this row would fail.
- **Fix:** correct the row.

**M3. Binding architecture text still specifies the offline class that V-G removed.** Fix before Gate 8 (doc).

- **Where:** `docs/architecture.md:163` (2.2 `ExplainClient` row: "classifies errors as offline-before-send or service") and `:383-402` (3.6 table with `processing.error.offline`).
- **What is wrong:** decision row 110 adopted the V-G fallback, but the architecture still describes the old class as current. CLAUDE.md asks that docs follow decisions.
- **Risk:** `ExplainFailure` has no offline case, so the risk is a Phase 10 author reading 3.6, not the code.
- **Fix:** add a note "superseded by the V-G fallback (decisions 2026-12-20)" in 3.6 and in the 2.2 row.

**M4. `LetterExplanation`, `WhatToDo` and `Contact` keep default descriptions, against R11's own scope.** Fix before Gate 8 (cheap).

- **Where:** `LetterSchema/LetterExplanation.swift:96`, `:140`, `:200`.
- **What is wrong:** they hold verbatim letter quotes, the contact phone and email, and summaries. `"\(response)"` on `ExplainResponse.valid` (`ExplainClient.swift:15-18`) or `dump` prints all of it.
- **Risk:** no logging path accepts a String today. The risk is a test-failure message, or a Phase 10 debug aid, printing it.
- **Fix:** add counts-only `CustomStringConvertible`, `CustomDebugStringConvertible` and `CustomReflectable`, as the DocumentText types have. The types stay `Codable`, because decoding and history need it.

**M5. Gate 8 criterion "package code coverage is reported" has no output yet.** Fix before Gate 8.

- **Where:** `docs/verification/phase-8-claims.md:53`.
- **Fix:** run the package tests with `-enableCodeCoverage YES`, attach the `xcrun xccov view --report` summary to the claims or the verification report, and let the founder judge it.

**M6. The R37 exemption names the simulator runner's folder, so the phone run (device item 4) may report the same Metal index files as a disk write.** Fix before Gate 8 (checklist or exemption).

- **Where:** `Tests/PipelineTests/NoDiskWriteTests.swift:144-151` (`Library/Caches/com.apple.dt.xctest.tool/com.apple.metal/*.list`).
- **Why:** on a phone, `NSHomeDirectory()` is the runner app's container. The runner's Caches folder name may differ. Whether it does is not verified.
- **Failure scenario:** the founder gets a failing device run with no way to tell it from a real leak.
- **Fix:** either match `Library/Caches/*/com.apple.metal/{functions,libraries}.list`, still content-checked, or tell the founder in item 4 that a diff listing only those two file names under another Caches folder is the R37 case and should be reported, not judged.

**M7. There is no production orchestrator, so the safety order lives only in a test.** Defer to Phase 10.

- **Where:** `Tests/PipelineTests/Chain.swift:70-95`.
- **The order that matters:**
  - `PageLimits.apply` before redaction.
  - `DocumentMeta(pageCount:)` taken from the limited document.
  - `QuoteGuard`, then `AllowlistGuard`, then `ResultRouting`.
- **Failure scenarios in the Phase 10 app:**
  - Skipping `PageLimits.apply` on a 12-page VisionKit scan trips the precondition at `ExplainRequest.swift:8`, a crash.
  - Skipping `AllowlistGuard` lets a non-canonical link through (guardrail 6).
  - `page_count` is not tied to the `RedactedText`, so the two can disagree.
- **Fix:** put a small public `LetterPipeline` entry point in LetterSchema/ExplainClient terms, or `ScanSession` tests that pin the order. Guardrail 8 (reusable core) argues for putting it in DocumentCore.

**M8. The no-redaction path is one argument away in app code.** Defer to Phase 11 (leak audit).

- **Where:** `Redaction/RedactionEngine.swift:26`.
- **What is wrong:** `RedactionEngine(rules: [])` is public (architecture 2.3, and R4 uses it in tests). The type guarantee "only redacted text leaves" therefore depends on the app passing `[NorwegianIDRule()]`.
- **Fix:** add a `check_architecture.py` rule that forbids `RedactionEngine(rules: [])` under `App/`, or a named factory (`RedactionEngine.norwegianLetters`) that the app must use.

**M9. Header pinning and transport depend on the caller.** Defer to Phase 10.

- **Where:** `ExplainClient/ExplainClient.swift:38-42`.
- **What is wrong:** `userAgent` is caller-supplied (the plan's interface), though CLAUDE.md says the User-Agent is pinned. `endpoint` accepts any scheme.
- **Fix:** make `Brevhjelp/1` a constant in the client (or validate it), and require `https` except for loopback.

**M10. The response size is checked only after the whole body is in memory.** Defer to Phase 9.

- **Where:** `ExplainClient.swift:82`, `Schema/ValidatedPayload.swift:26`.
- **What is wrong:** a misbehaving proxy can make the client buffer a large body. It is bounded only by the 60 s resource timeout.
- **Fix:** read with `bytes(for:)` and stop at 65 537 bytes, and cap responses at the proxy.

**M11. The end-to-end chain only exercises a labelled number.** Defer to Phase 12.

- **Where:** `Tests/PipelineTests/Chain.swift:35` (`"Fødselsnummer: \(idNumber)"`).
- **What is missing:** an OCR misread of the rendered number is masked by the label rule, so no test proves the unlabelled checksum path through real Vision output.
- **Fix:** add a variant with the number unlabelled and mid-sentence.

## Deferred-minor triage

Every "minor (deferred)" line in the ledger and the open task-6 review minors (61 items), plus R20 and the S4 question.

- **Fix before Gate 8:** 9 minors, plus S4 (I1).
- **Defer:** 52 minors, plus R20.

| # | Item (ledger source) | Bucket | Reason |
|---|---|---|---|
| T1a | architecture 2.3 "seven generic targets"; E1 edges omit DocumentText/DiagnosticLog (`architecture.md:135-141,177`) | **Fix before Gate 8** | Binding spec is wrong now (nine generic targets); a one-line doc edit, same wave as M3 |
| T1b | `LOG_EXEMPT` exempts all of `Log.swift`, so `print(` would pass there | Defer to Phase 11 | No `print` in the file today; narrow the exemption to `Logger(` during the leak audit |
| T1c | 2.2 "must never import" for Redaction and LetterSchema lag `FORBIDDEN_IMPORTS` (Vision, VisionKit) | **Fix before Gate 8** | Doc drift in a binding table; same edit as T1a |
| T2a | No test drops pages on `maxCharacters` alone | Defer to Phase 12 | Logic is shared with the tested hard-cap path; quality-phase test |
| T2b | No 80-character / 12-token boundary tests | Defer to Phase 12 | Heuristic thresholds; calibration phase |
| T2c | `PageLimits.joinedCount` is O(n²) | Defer to Phase 12 | Bounded by the page count (≤ ~24 pages); negligible |
| T2d | `isNumber` is broader than digit (`Readability.swift:6,14`) | Defer to Phase 12 | Affects only the too-little-text heuristic |
| T2e | `İ` no longer counted as a vowel | Defer to Phase 12 | Not a letter of nb/nn/so/en |
| T2f | Inline L01 body can drift from the fixture | Defer to Phase 12 | Test-maintenance; a `sync_fixtures` check could cover it |
| T2g | Stray blank line, `RecognizedDocument.swift:67` | Defer to Phase 10 | Cosmetic; next touch of the file |
| T3a | `LogTests.swift:72` `contains("3")` is weak | Defer to Phase 11 | The leak audit revisits log tests; behaviour is right |
| T3b | Store-reading helper duplicated (`LogTests.swift:57-81`) | Defer to Phase 11 | Test refactor |
| T4a | `noRangeCheck` uses D-days 41–68 only, no out-of-calendar values | Defer to Phase 12 | The checksum does no range check (verified at `NorwegianIDChecksum.swift:8-13`) |
| T4b | `w1` copy in `ChecksumTests.swift:111` needs a "deliberate" comment | Defer to Phase 12 | Comment only |
| T4c | `alteredCheckDigitIsInvalid` alters d11 only | Defer to Phase 12 | Add a d10 case with the quality tests |
| T5a | `DD` between digits leaves both D as non-digits (`CandidateScanner.swift:112-113`) | Defer to Phase 12 | A spec interpretation for ai-pipeline-designer; the label path catches labelled cases |
| T5b | A gap may hold several line breaks; the spec allows one | Defer to Phase 12 | Safe direction (more candidates); record as an interpretation with the eval additions |
| T5c | No per-character mapping coverage for Q, B, G, z, o, `|`, `!`, í, ì | **Fix before Gate 8** | Guardrail-1 recall table with no regression guard on 9 of 15 entries; one table-driven test |
| T5d | 10…12 path lacks 10/11-digit and count−3 threshold cases | Defer to Phase 12 | R24 (10 digits) and every label are covered by the recall set; threshold edge for the eval additions |
| T5e | `digitValue` called twice and force-unwrapped (`CandidateScanner.swift:26,31`) | Defer to Phase 12 | Guarded by the line before; code quality |
| T5f | RED not captured | Defer to Phase 12 | Process note; no code action |
| T6-1 | Labels match as word prefixes, with no trailing boundary (`NorwegianIDRule.swift:57-63,112-127`) | **Fix before Gate 8** | Deviates from the founder-confirmed 2.4 text ("whole words"), though in the safe direction; record a decision row (no code change) |
| T6-2 | Repository scan excludes committed `legacy/` (`RedactionTestSupport.swift:105`) | Defer to Phase 12 | No effect today (no hits); align with evals 6.3 "any committed file" |
| T6-3 | Scan separators narrower than the scanner's | Defer to Phase 12 | Sanity check; reuse `windows` then |
| T6-4 | `CandidateScanner.isSeparator` is test-only | Defer to Phase 12 | Harmless internal API |
| T6-5 | Xcode noise in test output | Defer to Phase 10 | CI hygiene once CI has run |
| T7a | Empty-string `deadlineSourceQuote` counts as present (`LetterExplanation+Validated.swift:8`) | Defer to Phase 9 | QuoteGuard nulls it (length < 8); the proxy schema enforces `minLength` |
| T7b | `"www."` flags `"awww."` | Defer to Phase 12 | Safe false positive |
| T8a | `quote-match-vectors.json:56` reason says "after step 2" (now step 3) | **Fix before Gate 8** | Shared vector file read by the Phase 9 proxy; fix in `evals/`, then re-sync |
| T8b | `check_quote` docstring over-long line | Defer to Phase 9 | The proxy reuses `normalise.py` |
| T8c | `sync_fixtures` lacks a missing-source test in non-check mode | Defer to Phase 9 | Tooling test |
| T8d | architecture says the vector file is "to be created at build" (`architecture.md:447`) | **Fix before Gate 8** | False now; same doc wave as T1a |
| T10a | `NorwegianDates.adding(...) == target` compares `DateComponents` built two ways (`QuoteGuard.swift:80`) | **Fix before Gate 8** | Proven only on the iOS 27 simulator; the app targets iOS 17+, and CI runs Xcode 26. If a runtime's `dateComponents(from:)` fills extra fields, every anchored deadline is silently nulled (L02, L14). Compare y/m/d (one line) |
| T10b | nil-basis branch is outside the table | Defer to Phase 12 | Unreachable after validation (controller verified) |
| T10c | Phone check strips all non-digits from the quote | Defer to Phase 9 | A spec interpretation the proxy must share; settle with shared contact vectors |
| T10d | Contiguous `55553333` contact form untested | Defer to Phase 9 | Same shared vectors |
| T10e | No RED captured | Defer to Phase 12 | Process note |
| T11a | `AllowlistGuard` rebuilds all 22 fields | Defer to Phase 10 | Refactor with a `replacing` helper shared with QuoteGuard |
| T11b | `linkLetter` helper in `AllowlistTests` serves routing tests | Defer to Phase 12 | Test layout |
| T11c | `matchingLinkKept` covers only nav and altinn | Defer to Phase 12 | Every wrong entry still yields an allowlisted domain (guardrail 6 holds); table-driven test later |
| T12a | Tonal range is raw max−min (one dust speck) | Defer to Phase 12 | Threshold calibration on device photos |
| T12b | Edge-fraction branch untested; no constants test | Defer to Phase 12 | Same calibration work |
| T12c | `Task.detached` ignores caller cancellation (`TextRecognizer.swift:25`) | Defer to Phase 10 | Matters when the Processing Stop button is wired |
| T12d | Page numbers come from the enumeration index and ignore `page.number` | Defer to Phase 10 | `DocumentCameraView` numbers in order; revisit with re-scan/reorder UI |
| T12e | No RED | Defer to Phase 12 | Process note |
| T13a | Date sentence does not validate dates | Defer to Phase 10 | Display-only, "not sure" state; Text Review screen |
| T13b | Period regex has no boundary after the unit (LetterReview and LetterSchema) | Defer to Phase 9 | Failure only nulls a deadline (safe); fix both with the proxy copy and vectors |
| T13c | `noDeadlineWording` reads the hand-written mirror only | Defer to Phase 12 | Test strength |
| T13d | Regexes recompiled per call | Defer to Phase 10 | Performance once wired |
| T13e | Sender matching does not NFC-normalise page lines (`LetterReader.swift:81`; also `dateSentence` at `:178`) | Defer to Phase 10 | Vision output is normally NFC; add NFC and a test with the Text Review wiring |
| T14a | `purgeScratch` hides a failed directory listing (`ContainerPurge.swift:37`) | Defer to Phase 10 | The launch-time purge wiring decides the failure handling |
| T14b | Device protection test does not check the directory | **Fix before Gate 8** | Runs only in the founder's Gate 8 device session (item 5); adding it later costs another device run |
| T14c | Untested `.locked`/`.readFailed` mapping, unknown-id load/delete, purge failure | Defer to Phase 12 | Error-path coverage |
| T14d | No RED | Defer to Phase 12 | Process note |
| T14e | Locked `delete(id:)` leaves a ghost index row | Defer to Phase 10 | Phase 10 rule: no background deletes; rebuild on read |
| T14f | Overwrite of an existing record not rolled back on index failure (`RecordStore.swift:43-47`) | Defer to Phase 10 | History edit flows arrive then |
| T14g | `index()` does not self-heal a corrupt `index.json` | Defer to Phase 10 | Rebuild-on-read with the History screen |
| T15a | Synchronous show relies on `queue: .main` running inline (`PrivacyCoverController.swift:41-49`) | **Fix before Gate 8** | L14 timing is the least certain control; use `queue: nil` plus `MainActor.assumeIsolated`, so the S4b device run (I1) tests the final path |
| T15b | `scene` held strongly by the singleton (`:11`) | Defer to Phase 10 | Scene lifecycle wiring |
| T15c | Empty `.contextMenu {}` may add a long-press (`SensitiveText.swift:15`) | Defer to Phase 10 | Decide from the 6b long-press result (I1) |
| T15d | `SensitiveText` and `privacyCover()` untested | Defer to Phase 10 | Screen snapshot tests |
| R20 | Label rule on maximal runs misses a labelled, OCR-corrupted ID next to other digit groups (`NorwegianIDRule.swift:28`) | Defer to Phase 12 | The founder's 30/30 target is met. No real letter is processed before V-C passes and TestFlight is synthetic-only (Phase 13), so the residual costs nothing until then. The windowed fix needs the account-number false-positive cases (L07/L08) in evals 6 first. **Must land before Phase 13** |
| S4 | SpikeLab S4 still uses the Phase 7 cover, so 6b cannot run | **Fix before Gate 8** | See I1: a different notification and timing, so the founder's Gate 8 session would otherwise produce no evidence for the shipped V-F code |

## Declined to judge

- **CI on `macos-26` / Xcode 26.6:** the branch is not pushed, so no run exists. I did not judge whether the Release step, the R37 paths, the settle wait (up to 600 s per snapshot) or Swift Testing behave the same there.
- **Device behaviour:** V-C, V-A and orientation, reading order, 9.4 and 9.5 on a phone, and real-scene V-F delivery. These are founder device items. I judged only whether the checklist can produce valid evidence (I1, M6).
- **Full test-suite results:** not rerun, as instructed. Counts come from the claims (238 tests).
- **Privacy-legal adequacy of L32 and the DPIA:** the privacy-reviewer's call (flagged in R34).
- **The Foundation versus Python case-folding divergence beyond R24's ranges:** accepted ruling with a sound one-way safety argument. I checked the argument, not the scalar list.
- **The OCR forms outside pipeline 2.2's candidate space** (a comma as a separator, `D` at a word start, a group made only of confusables): spec decisions for ai-pipeline-designer, not implementation defects.
- **Quality-check threshold values** (100, 0.005, 30, 16): provisional by ruling; calibration is Phase 12.
- **Whether `ignoreSnapshotOnNextApplicationLaunch` affects app-switcher cards at all:** Apple behaviour, observable only on a device.
- **Somali copy:** the package holds none (verified: chip labels are supplied by the app).
- **Performance on a maximum-length VisionKit scan** (around 24 pages): no measurements; Phase 12.
- **Cleanup of the Task 17 simulator incident:** the founder's action, as the ledger records.
- **Proxy-side (Phase 9) implementation of the same 7.1/7.2 algorithm:** not in this range.

## Verdict

**Ready for Gate 8 verification: yes with fixes.**

- **No Critical findings.**
- **Before the verifier runs, one fix wave should do:**
  - I1: wire S4b to PrivacyUI, correct 6a, add the decision row.
  - M1 to M6.
  - The nine deferred minors triaged "fix before Gate 8" (T1a, T1c, T5c, T6-1, T8a, T8d, T10a, T14b, T15a).
- **R20 waits for Phase 12.** It must land before TestFlight.
