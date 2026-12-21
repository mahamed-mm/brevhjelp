# Phase 8 claims (creator's claims, not yet checked)

Written by the creator before the independent reviewer and verifier run. Branch `phase-8`, base `ed4ed05` (plan commit), head `dd94ebb` before this document, **not pushed**. Rows say what the creator claims and what evidence exists. "Simulator" means the iOS Simulator only, never device evidence. Anything not evidenced is "not yet verified". Per-task commit ranges come from the SDD ledger (`.superpowers/sdd/phase-8/progress.md`); test counts from the task reports and a full package run on 2026-12-21.

## Cheap checks re-run for this document (2026-12-21, branch phase-8)

| Command | Output |
|---|---|
| `python3 -m unittest discover -s tools/tests` | `Ran 58 tests` / `OK` |
| `python3 -m unittest discover -s evals/tools` | `OK` |
| `python3 tools/check_architecture.py` | `architecture OK` |
| `python3 tools/gen_strings.py --check` | exit 0 |
| `python3 tools/sync_fixtures.py --check` | `fixtures in sync (20 letters, 2 vector files, 2 pipeline fixtures)` |
| `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | `** TEST SUCCEEDED **`. Swift Testing: 12 test runs, 238 tests, all passed (one skipped inside SecureStoreTests: `savedFilesHaveCompleteProtection`, device only). XCTest reports `Executed 0 tests` (the package uses Swift Testing). Simulator. |

CI: **CI run link after the founder's push** (the branch is not pushed, so no run exists; all CI jobs are unverified).

Per-target counts (Swift Testing, simulator): DocumentTextTests 21, DiagnosticLogTests 3, RedactionTests 67, SchemaTests 8, LetterSchemaTests 61, CaptureTests 6, RecognitionTests 5, LetterReviewTests 28, SecureStoreTests 12, PrivacyUITests 8, ExplainClientTests 16, PipelineTests 3 (sum 238).

## Claims per task

| Task | Claim | Evidence | Commits | CI | Status |
|---|---|---|---|---|---|
| 1 | Graph change: new Vision-free `DocumentText` and `DiagnosticLog` targets; `check_architecture.py` enforces the closure, forbidden imports and a single log-facade file (E1 edges, LOG_EXEMPT only `Log.swift`) | Report task-1: 43 Python tests then; 58 in `tools/tests` today; `architecture OK`; package tests `** TEST SUCCEEDED **`; lint clean | `ed4ed05..eb80de3` | CI run link after the founder's push | Reviewed clean; deferred minors below |
| 2 | `DocumentText` model: `RecognizedDocument`/`RecognizedPage`/`TextLine`, `PageMarker` joiner, readability (`isTooLittleText`), page limits; counts-only descriptions (R11); `init(pages:)` throws `.invalidPageNumbers` (R2); non-trapping vowel check (R12); L01 readability test (R13) | `DocumentTextTests`: 21 tests, e.g. `pagesMustBeNumberedFromOne`; RED was a compile failure only | `eb80de3..05680ae` | CI run link after the founder's push | Reviewed clean after 1 fix round |
| 3 | `DiagnosticLog` facade (V-L fallback): the only place `Logger` is used; `Log.event` at `.notice`, `failure` at `.error` (R3) | `DiagnosticLogTests`: 3 tests; RED `cannot find 'Log' in scope`; `architecture OK` with `Logger` only in `Log.swift` | `05680ae..4cc4d93` | CI run link after the founder's push | Reviewed clean |
| 4 | Mod-11 `NorwegianIDChecksum` and `GeneratedIDNumbers` test helper (fixed seed in T4, replaced by system RNG in the recall harness, R14) | `ChecksumTests`: 7 tests (inside RedactionTests 67); RED `cannot find 'NorwegianIDChecksum'` | `4cc4d93..1de091a` | CI run link after the founder's push | Reviewed clean |
| 5 | OCR-tolerant `CandidateScanner`: separators, confusables only inside digit-bearing tokens (R15), page markers bound a stretch | `CandidateScannerTests`: 24 tests (inside RedactionTests 67), e.g. `candidateNeverCrossesMarker`, `confusablesNeedEightTrueDigits`; RED not captured | `1de091a..faa1105` | CI run link after the founder's push | Reviewed clean |
| 6 | `NorwegianIDRule` + `RedactionEngine`: checksum window search (R16, R18, R21), label rule (R17, R19, R20 residual), recall set 30/30 mode V, mode I 25 labelled caught and 5 unlabelled left, N01–N11 untouched (founder target); `RedactedText` mintable only by the engine | RedactionTests 67 tests in 7 suites, RED 8 issues → GREEN; `recallModeV` (30 cases), `recallModeI` (30 cases), `negativeControls` (12 cases), `dateGroupBeforeIDCaught`, `yearGroupBeforeIDCaught`, `pipeGluedIDCaught`, `idAfterSpacedDigitsCaught`, `idInsideLongConfusableRunCaught`; mutation checks done; independent window oracle | `faa1105..4a77018` | CI run link after the founder's push | Reviewed clean after pre-review R18 fix and 1 post-review fix round |
| 7 | `Schema` validated decoding: `ValidatedPayload`, `SchemaFailure` (no content), version check, size limit; schema 1.0 fixtures decode | `SchemaTests` 8 tests; LetterSchemaTests `LetterExplanationTests` 8 + `ValidationTests` 7 (+ smoke) | `4a77018..39c5929` | CI run link after the founder's push | Reviewed clean |
| 8 | Shared quote vectors (24 normalisation, 17 match), Python normaliser with zero-width removal before whitespace collapse, redaction-token rule; `sync_fixtures.py` copies and checks both vector files | `tools/tests` 49 then (58 now), `evals/tools` 4, `test_sync_fixtures.py` 6 tests; `fixtures in sync (20 letters, 2 vector files, ...)`; RED 3 failures | `39c5929..993d3b9` | CI run link after the founder's push | Reviewed clean |
| 9 | `QuoteNormaliser` and `QuoteCheck` pass both shared vector files; length counts scalars; folding divergence from Python `casefold()` recorded (R24) | `QuoteVectorTests` 4 tests (`normalisationVectors`, `matchVectors`, ...); RED not captured | `993d3b9..adcafca` | CI run link after the founder's push | Reviewed clean after 1 fix round |
| 10 | `QuoteGuard` per-field checks (pipeline 7.2 table, R25) and Norwegian date parsing; `allFixturesStable` for all 20 fixtures (R6) | `QuoteGuardTests` 18 + `NorwegianDatesTests` 6 (LetterSchemaTests 61 in total); RED not captured | `adcafca..893389e` | CI run link after the founder's push | Reviewed clean |
| 11 | `AllowlistGuard` (exact canonical URL match, half-present link dropped) and `ExplainOutcome`/`ResultRouting` (date-bearing = vedtak/varsel/krav/innkalling) | `AllowlistTests` 10 + `ResultRoutingTests` 7; RED `cannot find 'Allowlist' in scope` | `893389e..908871b` | CI run link after the founder's push | Reviewed clean |
| 12 | `Capture` quality check (provisional thresholds incl. `minTonalRange` 16, R26), `DocumentCameraView` wrapper, `TextRecognizer` (Vision order kept, R27) | `CaptureTests` 6 (`sharpTextPageIsSharp`, `blurredPageIsBlurry`, `blankPageIsTooLittleContent`, ...) and `RecognitionTests` 5 (`recognisesSyntheticL01`, `twoPagesJoinWithMarker`, `languagesIncludeNynorskWhenSupported`, `recognitionRunsOffMainActor`); simulator only; no RED on empty targets | `908871b..f0baf79` | CI run link after the founder's push | Reviewed clean; device checks in the device checklist items 2 and 3 |
| 13 | `LetterReview` read-back (`ReadBack`, `Found`, `LetterReader`): three fields only, the sender (from the letterhead lines), the letter date, and the first date-bearing sentence (a sentence holding a date or a period, marked sure when it says "frist" or "innen"); it never computes or labels a deadline and reads no letter type, phone or email (corrected in the fix wave, review M2); month-name and short-year dates (R30); case-insensitive month names | `LetterReaderTests` 28 tests; RED `cannot find type 'ReadBack'` | `f0baf79..fc1843f` | CI run link after the founder's push | Reviewed clean after pre-review R30 fix and 1 fix round |
| 14 | `SecureStore` opt-in record store (complete file protection, excluded from backup, incremental index, corrupt records do not block) and V-B container purges (`ContainerPurge`, `purgeEverything`) | `SecureStoreTests` 12 tests (`RecordStoreTests` + `ContainerPurgeTests`), `savedFilesHaveCompleteProtection` skipped on simulator (device checklist item 5) | `fc1843f..a1e6fec` | CI run link after the founder's push | Reviewed clean after 1 fix round |
| 15 | `PrivacyUI`: `PrivacyCoverController` (V-F fallback, SwiftUI + UIKit window), `RedactedSegments` chips, `SensitiveText` | `PrivacyUITests` 8 (4 `RedactedSegmentsTests`, 4 controller tests: `controllerShowsCoverOnWillDeactivate`, `ignoresOtherSources`, `repeatedDeactivateKeepsOneWindow`, `coverHasNoTextSubviews`); real scene delivery not tested (R32, device checklist item 6) | `a1e6fec..efe35e6` | CI run link after the founder's push | Reviewed clean |
| 16 | `ExplainClient`: exact app-set header set (R33, R35), V-G fallback (no offline class), redirects refused (R34, leak row L32), cancel → `.cancelled` | `ExplainClientTests` 16 (e.g. `redirectIsService`, `redirect308IsService`, `headersExact`, locale source scan); smoke | `efe35e6..4dd8ff0` | CI run link after the founder's push | Reviewed clean after 1 fix round; flagged for privacy-reviewer |
| 17 | `PipelineTests` end to end on the simulator: no disk write on the default path and no letter content in logs (R37 Metal-cache exemption, R38 settle wait, R40 logd exemption, R41 attempts, R42 nsurlsessiond content check) | `PipelineTests` 3 tests; Debug and Release (`ENABLE_TESTABILITY=YES`, R39) pass; mutation checks (canary only) fail each test on its leak | `4dd8ff0..dd94ebb` | CI run link after the founder's push | Reviewed clean after 2 fix rounds. Phone run pending (device checklist item 4). Incident: see below |

## Gate 8 criteria status (creator's view)

| Criterion | Status |
|---|---|
| Recall 30/30 mode V, mode I and negatives | Claimed, simulator: `RedactionTests` |
| Quote guard passes every vector in both shared files | Claimed, simulator: `LetterSchemaTests` (`normalisationVectors`, `matchVectors`) and Python |
| No disk write on the default path | Simulator claimed (Task 17); **phone pending** (device item 4) |
| Storage attributes on a phone (9.5) | **Pending** (device item 5) |
| V-C passes on a phone | **Pending, blocking** (device item 1) |
| V-A checked on a phone | **Pending** (device item 2) |
| Gate 7 fallbacks built: V-B, V-F, V-G, V-L | Claimed: `ContainerPurge`, `PrivacyCoverController`, `ExplainClient` (no offline class), `DiagnosticLog` |
| Package code coverage reported | Reported, simulator: see "Fix wave: package code coverage" below (founder decides sufficiency; no target is set) |
| CI green, `architecture OK` | `architecture OK` re-run today; CI run link after the founder's push |
| Founder replies "APPROVED" | Pending |

## Fix wave (2026-12-21, after the whole-branch review)

The fix wave for `docs/verification/phase-8-review.md` (I1, M1–M6, T1a, T1c, T5c, T6-1, T8a, T8d, T10a, T14b, T15a) changed the counts above. The rows above are the creator's claims before the fix wave and are left as written; these are the counts after it (simulator, iPhone 18 Pro, iOS 27.2, 2026-12-21):

- `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)" -enableCodeCoverage YES` → `** TEST SUCCEEDED **`. Swift Testing: 12 test runs, **248 tests**, all passed (`savedFilesHaveCompleteProtection` skipped on the simulator, as before).
- Per target: DocumentTextTests 24 (+3, M1), DiagnosticLogTests 3, RedactionTests 69 (+1 M1 end to end, +1 T5c), SchemaTests 8, LetterSchemaTests 65 (+2 T10a, +2 M4), CaptureTests 6, RecognitionTests 5, LetterReviewTests 28, SecureStoreTests 12 (T14b changes an existing device-only test), PrivacyUITests 8, ExplainClientTests 16, PipelineTests 4 (+1 M6 path test).
- PipelineTests in Release (`-configuration Release ENABLE_TESTABILITY=YES -only-testing:PipelineTests`): 4 tests passed.

### Fix wave: package code coverage (review M5)

Command: the package test run above with `-enableCodeCoverage YES -resultBundlePath <path>`, then `xcrun xccov view --report --only-targets <path>`. Simulator only. Line coverage of the production targets:

| Target | Files | Line coverage | Where the uncovered lines are |
|---|---|---|---|
| Capture | 3 | 77.53% (138/178) | `DocumentCameraView.swift` 0% (VisionKit camera; the simulator cannot present it, device items 2 and 4) |
| DiagnosticLog | 1 | 100.00% (19/19) | |
| DocumentText | 4 | 99.38% (159/160) | |
| ExplainClient | 2 | 95.79% (91/95) | |
| LetterReview | 1 | 99.45% (180/181) | |
| LetterSchema | 8 | 97.63% (576/590) | |
| PrivacyUI | 4 | 39.62% (63/159) | SwiftUI views: `PrivacyCover.swift` 0%, `SensitiveText.swift` 0%, `RedactionChipText.swift` 17.91% (view bodies are not rendered by unit tests; deferred T15d, Phase 10 snapshot tests; S4b device item 6b exercises them); `PrivacyCoverController.swift` 83.61% |
| Recognition | 1 | 95.65% (66/69) | |
| Redaction | 5 | 99.21% (375/378) | |
| Schema | 2 | 100.00% (15/15) | |
| SecureStore | 2 | 75.33% (171/227) | `ContainerPurge.swift` 39.29% (error paths, deferred T14c), `RecordStore.swift` 87.13% |

How to read it: `PipelineTests` links every target, and xccov counts the code it runs in its own row (91.19%, 2392/2623 lines over 40 files, test helpers included), not in the rows above. So the rows above are what each target's own unit tests (and the other bundles that load the shared package frameworks) reach; the end-to-end chain adds to that, not shown per target. No coverage target is set; the founder decides whether this is enough for Gate 8.

## Incident and cleanup for the founder (Task 17)

A temporary mutation by the implementer wrote and logged a randomly generated checksum-valid number on the local simulator (not committed, not sent anywhere): `data/tmp/mutant.txt` (truncated to 0 bytes), the simulator's unified log store (subsystem `mutant`), and possibly one xcresult. Also `data/Library/com.apple.nsurlsessiond/pipelinetests-mutation.txt` (0 bytes, canary only). Cleanup needs `rm`, which is the founder's to run; `log erase --all` also covers the implementer's `log show` predicates.

## Deferred minors (copied from the ledger, by task)

These were reviewed, judged not to block, and left. None is verified fixed.

- **Task 1:** (a) architecture.md 2.3 still says "seven generic targets", E1 edges omit DocumentText/DiagnosticLog; (b) LOG_EXEMPT exempts all of Log.swift (print( also allowed there); (c) 2.2 "must never import" columns for Redaction/LetterSchema lag FORBIDDEN_IMPORTS.
- **Task 2:** no test drops pages on maxCharacters alone; no 80-char / 12-token boundary tests; PageLimits.joinedCount O(n²); isNumber broader than digit (Readability.swift:114).
- **Task 2:** İ no longer counted as a vowel; inline L01 body can drift from the fixture; stray blank line RecognizedDocument.swift.
- **Task 3:** LogTests.swift:72 `contains("3")` weak (assert "decode failed 3"); store-reading helper duplicated in LogTests.swift:57-81.
- **Task 4:** noRangeCheck uses D-days 41–68 only and no out-of-calendar day/month; w1 copy in ChecksumTests.swift:111 needs a "deliberate" comment; alteredCheckDigitIsInvalid alters d11 only.
- **Task 5:** `DD` between digits leaves both D as non-digits (CandidateScanner.swift:130); a gap may hold several line breaks, spec allows one (:58-66); no per-character mapping coverage (Q,B,G,z,o,|,!,í,ì); 10…12 path lacks 10/11-digit and count−3 threshold cases; digitValue called twice and force-unwrapped (:44-49); RED not captured.
- **Task 6:** labels match as word prefixes with no trailing boundary (NorwegianIDRule.swift:55; safe direction); repo scan excludes committed legacy/ (RedactionTestSupport.swift:102); plus the remaining review minors in task-6-review.md.
- **Task 7:** empty-string deadlineSourceQuote counts as present (LetterExplanation+Validated.swift:27); "www." substring can flag "awww." (safe false positive, :36).
- **Task 8:** quote-match-vectors.json:56 reason still says "after step 2" (now step 3; fix in evals/ then re-sync); check_quote docstring over-long line; sync_fixtures lacks a test for a missing vector source in non-check mode; architecture.md still says the vector file is "to be created at build".
- **Task 10:** QuoteGuard.swift:381 DateComponents == across constructions (compare y/m/d explicitly); :396-401 nil-basis branch outside table (unreachable after validation); :451 phone check strips all non-digits from the quote (looser than "separators removed"); contiguous "55553333" contact form untested; no RED captured.
- **Task 11:** Allowlist.swift:72–83 rebuilds all 22 fields (a replacing helper); linkLetter helper lives in AllowlistTests.swift:137 but serves routing tests; matchingLinkKept covers only nav and altinn (table-driven over all keys).
- **Task 12:** tonal range raw max−min (one dust speck → blurry; QualityCheck.swift:232); edge-fraction branch untested, no minTonalRange constants test; Task.detached ignores caller cancellation (TextRecognizer.swift:267); page numbers from enumeration index ignore page.number (:282); no RED.
- **Task 13:** date sentence does not validate dates (31.02.2026, case numbers like 12.34.56); period regex has no boundary after the unit ("10 dagpengedager"; same in LetterSchema — fix both or neither); noDeadlineWording reads the hand-written mirror only; regexes recompiled per call; sender matching does not NFC-normalise page lines.
- **Task 14:** purgeScratch hides a failed directory listing (ContainerPurge.swift:30-31); device protection test does not check the directory; untested .locked/.readFailed mapping, unknown-id load/delete, purgeScratch failure; no RED.
- **Task 14:** delete(id:) while locked removes the file but leaves a ghost index row (list-row fields: sender, type, dates) — only reachable from a background delete, since user deletes happen in the foreground (unlocked); Phase 10 must not delete in the background; overwrite of an existing record not rolled back on index failure (RecordStore.swift:43-47); index() does not self-heal a corrupt index.json until the next save/delete (Phase 10 may rebuild on read).
- **Task 15:** L14 synchronous show relies on `queue: .main` running inline (prefer queue: nil + MainActor.assumeIsolated; PrivacyCoverController.swift:99-108); `scene` held strongly by the singleton (:70, make weak); empty `.contextMenu {}` in SensitiveText.swift:229 may add a long-press — check long-press + VoiceOver on the phone at Gate 8; SensitiveText/privacyCover() untested.

Observations carried in the ledger: Xcode rewrote `App/Resources/Localizable.xcstrings` (`extractionState: stale`) while open in the IDE; regenerate with `python3 tools/gen_strings.py` before committing (Phase 7 review M6 in practice).

## Rulings R1–R43 (controller), one line each

| Ruling | Summary |
|---|---|
| R1 | The controller commits after each task; the founder pushes |
| R2 | `RecognizedDocument.init(pages:)` throws `.invalidPageNumbers` (exit tests unavailable on iOS); `PageMarker.literal` keeps a precondition |
| R3 | `Log.event` logs at `.notice`, `failure` at `.error` (not `.info`) |
| R4 | Tests outside Redaction get a `RedactedText` via `RedactionEngine(rules: []).redact(document).text` |
| R5 | Test targets depend only on their own target; fixture-based validation tests live in LetterSchemaTests |
| R6 | `allFixturesStable`: QuoteGuard leaves each of the 20 fixtures unchanged |
| R7 | CaptureTests get their own small page renderer |
| R8 | Purge tests use a dedicated `UserDefaults` suite and a temporary directory |
| R9 | `fullChainL01` asserts token not digits in the body, sender NAV, route not `.lowConfidenceA` |
| R10 | `import CoreGraphics` is allowed in DocumentText |
| R11 | Counts-only descriptions cover every type holding letter text |
| R12 | Non-trapping vowel check in Readability |
| R13 | L01 readability test added against the fixture body |
| R14 | Recall harness draws valid numbers from the system RNG; no fixed seed in committed tests |
| R15 | Confusable letters count as digits only inside a token with a true digit |
| R16 | Checksum path tests whole-group windows and trims `\|`/`!` at edges |
| R17 | Label window: the label's last character within the 40 characters before the run; controls tested alone and beside a valid number |
| R18 | Window search generalised: every window of whole groups totalling 11 digit-like characters |
| R19 | A separator gap is one uninterrupted run of separator characters |
| R20 | Parked residual: the label rule still uses maximal 10–12 digit runs |
| R21 | Edge confusables trimmed, window-based oracle, decision rows R14–R19 |
| R22 | The near-tautological `failureCarriesNoText` tests stay as a future guard |
| R23 | Vector `rule` labels renumbered to the swapped 7.1 steps |
| R24 | Foundation case folding kept; the 181-scalar divergence from Python `casefold()` recorded |
| R25 | QuoteGuard table readings accepted (letter_date, unanchored deadline, what_to_do, contact failures) |
| R26 | `minTonalRange` = 16 and the order tonal range → blur variance → edge fraction (provisional) |
| R27 | TextRecognizer keeps Vision's observation order; device check for two-column letterheads |
| R28 | `UIImage.cgImage` drops orientation; V-A device step checks landscape and portrait |
| R29 | LetterReview readings accepted (period regex, mirror presence booleans, named agency beats "kommune") |
| R30 | Month-name dates and dd.mm.yy count as dates; the splitter does not split at an ordinal dot |
| R31 | Chip layout (wrapping flow, VoiceOver order) is a Phase 10 item |
| R32 | Controller test seam does not prove real scene delivery; V-F device check added |
| R33 | App-set headers are exactly four; transport-added headers are permitted |
| R34 | Redirects refused; leak row L32; flagged for privacy-reviewer |
| R35 | `headersExact` asserts the header-name set; `Accept-Language` constant plus a locale source scan |
| R36 | PipelineTests uses public API only |
| R37 | Two Metal shader-cache index files exempt from the no-disk-write diff |
| R38 | Settle wait (two snapshots 3 s apart, cap 600 s); watch CI, move PipelineTests to a host app if flaky |
| R39 | Release CI step runs with `ENABLE_TESTABILITY=YES` |
| R40 | logd folders exempt from the disk snapshot; log content covered by `NoContentInLogsTests` |
| R41 | Up to 3 attempts per scenario; file diff clean in at least one, every other check in every attempt |
| R42 | `com.apple.nsurlsessiond` exemption kept only with a content check for the canary, token and number |
| R43 | Task 18 Steps 1–2 go to an implementer; the whole-branch review is Step 3; then a fresh verifier; one fix wave and one scoped re-review |
