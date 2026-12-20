# Phase 7 claims (creator's claims, not yet checked)

Written by the creator before the independent reviewer and verifier run. Branch `phase-7`, base `6407044`, not pushed. Rows below say what the creator claims and what evidence exists. "Simulator" means iOS Simulator only, never device evidence. Anything not evidenced is "not yet verified".

## Cheap checks re-run for this document (2026-12-20, branch phase-7)

| Command | Output |
|---|---|
| `python3 -m unittest discover -s tools/tests` | `Ran 31 tests` / `OK` |
| `python3 tools/check_architecture.py` | `architecture OK` |
| `python3 tools/gen_strings.py --check` | exit 0 |
| `python3 tools/sync_fixtures.py --check` | `fixtures in sync (20 files)`, exit 0 |
| `python3 -m unittest evals/tools/test_normalise.py` | `Ran 2 tests` / `OK` |
| `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | `** TEST SUCCEEDED **`. Swift Testing: 9 test runs, 25 tests, all passed (4x1, 2x1, 1x3, 1x7, 1x9 tests per run). XCTest reports `Executed 0 tests` (the package uses Swift Testing). Simulator. |

## Claims per task

| Task | Claim | Evidence | Commits | Status |
|---|---|---|---|---|
| 1 | Frozen template moved to `legacy/`; app project regenerated for iOS 17, iPhone only, Swift 6, from a committed `project.yml` (R1, bundle id placeholder R2) | Report task-1: `xcodebuild -project Brevhjelp.xcodeproj -scheme Brevhjelp -destination 'generic/platform=iOS Simulator' build` gave `** BUILD SUCCEEDED **`. Controller: `xcodegen generate` reproduces the committed project byte for byte | 6407044..5c10a7a | Task review clean; not yet verified by the final verifier |
| 2 | `DocumentCore` local package with the architecture 2.1 dependency graph (9 targets, tools 6.0, iOS 17, Swift 6 mode); `tools/sim-destination.sh` | 9 smoke tests (Swift Testing). RED: package resolution failed with empty sources. GREEN: `** TEST SUCCEEDED **`. App build `** BUILD SUCCEEDED **`. Rerun today: see package row above | 5c10a7a..4dc028a | Task review clean; GREEN claim rested on the report until today's rerun |
| 3 | `tools/check_architecture.py` enforces edges, imports (incl. access-modified and `@_spi` imports, R8), logging and key names; CI workflow `.github/workflows/ci.yml` | 11 tests at task end (31 in the suite today); `architecture OK` today. `swift format lint --strict` in CI. **CI not yet run - needs the founder's push** (`ci.yml` was only read, never executed; no pyyaml) | 4dc028a..870512f | Checks verified locally; CI not yet run |
| 4 | Frozen contracts `PageMarker` (incl. two-digit pages, ASCII digits only) and `RedactedText` | RED: `cannot find 'PageMarker' in scope`. GREEN: marker tests passed (markerOne, markerTwoDigit, pagesFound, lookalikeDashIsNotMarker, tokenValue, internalInit) plus the fix-round assertions; package run `** TEST SUCCEEDED **`. `swift format lint --strict` exit 0 | 870512f..3aca936 | Task review clean after 1 fix round; not yet verified by the final verifier |
| 5 | `LetterExplanation` schema 1.0 types with strict decoding and explicit-null encoding (R10); 20 fixtures copied from `evals/letters` | Tests: decodesAllTwentyFixtures, l01Values, unknownEnumFails, missingRequiredFails, missingNullableKeyFails, decodesEmptyWhatToDo, roundTripsAllTwentyFixtures, encodesNullsExplicitly. `sync_fixtures.py --check` today: `fixtures in sync (20 files)`. Cross-field schema rules (4.1 allOf, formats, lengths) are not enforced by the type: proxy / QuoteGuard job | 3aca936..1ebc0a2 | Task review clean after 1 fix round; not yet verified by the final verifier |
| 6 | Quote-normalisation vectors (22) and reference Python normaliser per pipeline 7.1 | `evals/tools/test_normalise.py`: `Ran 2 tests` / `OK` today. Swift `QuoteGuard` is not part of Phase 7 (deferred, see minors) | 1ebc0a2..ffa1174 | Task review clean; Gate 7 observation recorded in the spec-side open item below |
| 7 | `App/Resources/Localizable.xcstrings` generated from `design/mockups/strings.md` by `tools/gen_strings.py`; Somali marked needs_review (R11) | 10 generator tests at first round, 28 in `tools/tests` after the fix round; accounting 224 rows to 211 catalog keys independently verified by the controller; `gen_strings.py --check` exit 0 today; app build succeeded. No Somali text approved: needs_review until the founder reviews | ffa1174..2eadb9d | Task review clean after 1 fix round |
| 8 | SpikeLab target and spike S1 (V-A, V-B): `VNDocumentCameraViewController` callbacks and container snapshots | `xcodebuild` SpikeLab and Brevhjelp simulator builds `BUILD SUCCEEDED`; `swift format lint --strict --recursive SpikeLab` exit 0. Simulator shows "NOT SUPPORTED" (no camera), so no behavioural evidence. No unit tests (no SpikeLabTests target) | 2eadb9d..073bb8e | Built; V-A, V-B pending founder device run |
| 9 | Spike S2 (V-C, V-D): on-device OCR and recognition languages | Simulator observation (not device evidence): 33 supported languages including nb-NO, nn-NO; synthetic L01 page: 1,220 chars, 28 lines, 1.63 s, heading found. Apple citation for V-C still "to be added - not verified". Simulator iOS version not recorded in the doc | 073bb8e..658ddb5 | Built; V-C pending founder device run; V-D simulator-only so far |
| 10 | Spikes S3-S5 (V-E, V-F, V-G, V-M) and `tools/spike_server.py` | Simulator (iOS 27.2): V-G refusing host sent 0 / -1004; close-after-headers sent 1024 / -1005. V-F not run on simulator. V-M opened top-level Settings (points to "false"; device decides). `tools/tests/test_spike_server.py` parsing tests (31 tests in the suite today). Builds succeeded | 658ddb5..6c2d233 | Built; V-E, V-F, V-G, V-M pending founder device run |
| 11 | Spikes S6-S8 (V-H, V-I, V-J, V-K, V-L) | Simulator (iOS 27.2, device language en): `locale:` alone does not choose the catalog language; the `.lproj` bundle drives language and plural; interpolated form tested via `SpikePlurals.xcstrings` (R15). SpikeLab Debug and Release builds succeeded; `swift format lint --strict` exit 0; `gen_strings.py --check` exit 0 | 6c2d233..44ee3fa | Built; V-H, V-I, V-J, V-K, V-L pending founder device run |

## Device verdicts

None is decided. CI: **CI not yet run - needs the founder's push** (the branch has not been pushed, so no run exists; all four jobs are unverified).

| Spike | Verdict | Note |
|---|---|---|
| V-A | pending founder device run | Task 8 |
| V-B | pending founder device run | Task 8 |
| V-C | pending founder device run | Task 9; blocks G1 if false |
| V-D | pending founder device run | simulator list only so far |
| V-E | pending founder device run | documentation-only spike (no device verdict expected) |
| V-F | pending founder device run | not run on simulator |
| V-G | pending founder device run | airplane-mode case (a) is decisive |
| V-H | pending founder device run | simulator reading only |
| V-I | pending founder device run | the founder judges the Somali formats |
| V-J | pending founder device run | |
| V-K | pending founder device run | documentation-only spike |
| V-L | pending founder device run | Release build and Console.app |
| V-M | pending founder device run | simulator hint only |

## Rulings made by the controller

- Ruling R1: the Xcode project is generated with XcodeGen from a committed `project.yml`; the generated `Brevhjelp.xcodeproj` is committed too, so CI and the founder need no XcodeGen to build. XcodeGen is a developer tool, not a dependency of the app, DocumentCore or SpikeLab (Global Constraints unaffected). — why: agents edit YAML reliably, pbxproj not — cost if wrong: switch to a hand-maintained project later, one task.
- Ruling R2: until the founder supplies the bundle identifier, use `com.example.brevhjelp` (and `.spikelab`). Simulator builds need no registration; the real ID is required before the device steps of Task 8 and is a one-line change in project.yml. — cost if wrong: one regenerate.
- Ruling R3: each task adds its own CI invocation when it creates the thing to run (T5 sync check, T6 normaliser tests, T7 generator tests and --check); T3's CI lists only what exists at T3. — cost if wrong: none.
- Ruling R4: agents implement spike code, build it on the simulator, and write the device checklist and the result template in docs/verification/phase-7-spikes.md with verdict "pending founder device run". Tasks 8–11 complete on that basis; device evidence is gathered with the founder before Gate 7 (Task 12 lists it as not yet verified). — cost if wrong: Gate 7 waits on the founder, as the plan already says.
- Ruling R5: code is formatted with `swift format --in-place` before each commit so the CI lint passes with the default configuration. — cost if wrong: a formatting commit.
- Ruling R6: no agent deletes files with `rm`. Moves use `git mv`; temporary test trees use Python `tempfile` cleanup inside the test code. — cost if wrong: none.
- Ruling R7: fold Task-1 Minor (project-level SWIFT_VERSION 5.0 default) into Task 2: set settings.base SWIFT_VERSION "6.0" and SWIFT_STRICT_CONCURRENCY complete in project.yml — why: later targets (SpikeLab) would inherit 5.0 — cost if wrong: none. Portrait-only orientation accepted (iPhone app; revisit if founder wants landscape).
- Ruling R8 (Task 3, plan-mandated regex): the plan's import regex misses Swift 6 access-modified imports (`public import Vision`, SE-0409) and `@_spi(X) import`. Spec (architecture 2.2 "must never import") binds over the plan's literal regex → widen the regex and add tests — cost if wrong: a stricter check, none.
- Ruling R9 (Task 4): reviewer Minor 1 (pages(in:) never tested on a 2-digit marker) is the plan's Review Focus #5 pin → treated as a real gap; fold Minors 2-3 (ASCII-only digits pinned, exact equality) into the same round — cost if wrong: two extra assertions.
- Ruling R10 (Task 5): keep `Codable` (plan + architecture: opt-in history stores result JSON via SecureStore) and add explicit encode(to:) writing nulls for nil values, with a round-trip test over all 20 fixtures — cost if wrong: an unused encoder.
- Ruling R11 (Task 7): shorthand key rows (`a.b` / `.c` / `.d`, values "x / y / z") are expanded by the generator into one key per part (base = first key up to its last dot; each value cell split on " / " into the same count; mismatch = error). strings.md is not edited (founder-owned copy; text unchanged). Heading row = key cell has no backticks AND cells 1–4 empty; any other unparseable row raises an error so --check fails loudly. Retired = status starts with "retired". — cost if wrong: two rows hand-split later.
- Ruling R12 (Task 8): snapshot-timing Minor folded into the fix round — it bears on V-B evidence validity. Other minors deferred.
- Ruling R13 (Task 10): fold into the fix round the doc minors (V-G log wording, V-M consequence) and two code minors that affect the founder's device run (ThreadingHTTPServer; split "already running" from "bad URL"). Other minors deferred.
- Ruling R14 (Task 11): LoggerSpike.swift may use `Logger` — it is the subject of V-L; every other SpikeLab file stays free of print/Logger. — cost if wrong: none.
- Ruling R15 (Task 11): the app catalog is generated from strings.md and must not be hand-edited, so the idiomatic interpolated form `String(localized: "redact.count.some \(n)", table:, bundle:, locale:)` is tested against a SpikeLab-only table `SpikePlurals.xcstrings` with key `redact.count.some %lld` (plural one/other, text copied from the app catalog, so needs_review). Doc "Reading" line replaced with the reviewer's wording. — cost if wrong: one throwaway spike file.
- Ruling R16 (Task 12): the SDD final whole-branch review (most capable model) serves as Task 12's independent reviewer and writes docs/verification/phase-7-review.md; then a fresh read-only verifier writes phase-7-verification.md; one fix wave + one scoped re-review. Workspace deletion (`rm -rf`) is denied by the founder's settings → the git-ignored workspace stays; founder told. — cost if wrong: none.

## Deferred minors

- Task 3: minor (deferred): exemption `tools/tests/` is a prefix, narrow to exact paths
- Task 3: minor (deferred): strip_comment naive on `//` inside strings; `print (` with space missed
- Task 3: minor (deferred): ci.yml permissions read-only, pin Xcode, push+PR double runs
- Task 3: minor (deferred): no tests for Schema ONLY_FOUNDATION, missing-edge, unknown-target branches
- Task 3: minor (deferred): first CI run with --strict lint may surface style findings in pre-existing code
- Task 4: minor (deferred): leading zeros / Int overflow in page numbers undocumented; literal(page:) accepts 0 or negatives
- Task 5: minor (deferred): no public memberwise init (previews/tests in other modules); StrictDecoder name vs plain JSONDecoder
- Task 5: minor (deferred): round-trip test does not compare encoded key set with fixture key set
- Task 6: minor (deferred → Phase 8): Swift QuoteGuard needs full Unicode case folding (lowercased() does not fold ß); consider extra vectors for ẞ (U+1E9E) and final sigma.
- Task 7: minor (deferred → Phase 10): `system.ios_allow_word` SO value is an editorial note; the app must never render it (or the founder supplies a value).
- Task 8: minor (deferred): ContainerSnapshot records regular files only (empty dirs invisible) — doc must say so; root resolved twice
- Task 8: minor (deferred): phase-7-spikes.md V-B wording "every regular file (only) under the" reads awkwardly
- Task 9: minor (deferred): onDismiss re-runs OCR on stale images after cancel; supportedRecognitionLanguages try? masks failure as "NO" (affects V-D reading — fix before device run); record simulator iOS version
- Task 10: minor (deferred): spike_server tests cover parsing only; <mac-ip> placeholder gives DNS error; SwiftUI cover inside pushed view leaves nav title visible (real Privacy Cover must be root-level — carry to Phase 8/10)
- Task 10: minor (deferred): V-G case-(a) paragraph indentation may break list rendering

## Open for the ai-pipeline spec (not a Phase 7 code defect)

Pipeline 7.1 collapses whitespace before removing zero-width characters, so OCR text with a zero-width character beside a space keeps a double space; a genuine quote could then fail 7.2. The fix is a change to `docs/ai-pipeline.md` 7.1 (re-collapse whitespace after step 3), decided by the ai-pipeline-designer and the founder.
