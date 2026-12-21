# Phase 8 verification (independent verifier)

- **Date:** 2026-12-21
- **HEAD:** `ef2afb3` on branch `phase-8` (working tree clean at start and at end)
- **Not available to me:** a physical iPhone (so V-C, V-A, the phone runs of 9.4 and 9.5, and V-F 6b are not verified), and CI (the branch is not pushed, so no run exists). All results below are iOS Simulator (iPhone, iOS 27.x) and local tooling.
- **Method:** read the plan, claims and review; reran every command the plan states; read the changed files for each fix-wave finding. I wrote only this file.

## Commands rerun

| Command | Decisive output | Result |
|---|---|---|
| `python3 -m unittest discover -s tools/tests` | `Ran 58 tests` / `OK` | passed |
| `python3 -m unittest discover -s evals/tools` | `Ran 4 tests` / `OK` | passed |
| `python3 tools/check_architecture.py` | `architecture OK` | passed |
| `python3 tools/gen_strings.py --check` | exit 0 | passed |
| `python3 tools/sync_fixtures.py --check` | `fixtures in sync (20 letters, 2 vector files, 2 pipeline fixtures)` | passed |
| `swift format lint --strict --recursive App DocumentCore SpikeLab` | exit 0, no diagnostics | passed |
| `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | `** TEST SUCCEEDED **`; Swift Testing runs sum to 248 tests (12+8+69+5+8+4+65+28+16+24+3+6); `savedFilesHaveCompleteProtection` skipped ("simulator does not report Data Protection") | passed |
| `xcodebuild test -scheme DocumentCore-Package -configuration Release ENABLE_TESTABILITY=YES -only-testing:PipelineTests` | `Test run with 4 tests in 4 suites passed after 54.164 seconds` / `** TEST SUCCEEDED **` | passed |
| `xcodebuild build -project Brevhjelp.xcodeproj -scheme SpikeLab -destination <sim>` | `** BUILD SUCCEEDED **` | passed |
| `xcodebuild build -project Brevhjelp.xcodeproj -scheme Brevhjelp -destination <sim>` | `** BUILD SUCCEEDED **` | passed |
| `/opt/homebrew/bin/xcodegen generate`, then `git status --porcelain` | empty output (no change; no restore needed) | passed |

## Claims

Test counts were reproduced by the full package run (248 post-fix; the per-target counts in the claims' fix-wave section match the run). The pre-fix counts in the task table are superseded by the fix-wave section and I did not rerun the pre-fix tree.

| Claim row | Verdict | Evidence |
|---|---|---|
| Cheap checks table | passed | Rerun above; all outputs match (58, OK, `architecture OK`, sync line) |
| Per-target counts after the fix wave (24/3/69/8/65/6/5/28/12/8/16/4 = 248) | passed | Suite lines in the full run |
| PipelineTests Release, 4 tests | passed | Release run above |
| Coverage table (M5) | not verifiable (not rerun) | I did not run `-enableCodeCoverage`/`xccov`; the table is the creator's. Sufficiency is the founder's decision |
| Tasks 1–17 deliverables | passed (simulator) | Targets exist, graph and closure checks pass (`architecture OK`), all suites above pass. The creator's per-task commit hashes are consistent with `git log` |
| Task 13 row corrected (M2) | passed | Row 36 now lists three fields only and "never computes or labels a deadline" |
| Task 12 `DocumentCameraView`, V-A | not verifiable | VisionKit camera needs a phone |
| Task 15 real scene delivery (R32) | not verifiable | Needs a phone (device item 6b) |
| CI links for every row | not verifiable | Not pushed |
| Incident cleanup (Task 17) | not verifiable | Founder's action (`rm`, `log erase`) |

## Review findings (fix before Gate 8)

| ID | Verdict | Evidence |
|---|---|---|
| I1 | passed (code and docs); device run not verifiable | `project.yml:42-47` adds `PrivacyUI` and `Redaction` to SpikeLab; `SpikeLab/Spikes/PrivacyUISpike.swift:9-80` calls `PrivacyCoverController.shared.install(in:)`, `.privacyCover()`, `RedactionChipText`; SpikeLab builds; xcodegen is reproducible. `docs/verification/phase-8-device.md` §6 rewritten: 6a "is not evidence for V-F", 6b is the result. `docs/decisions.md:146` records the scene-notification correction. The 6b phone run is the founder's |
| M1 | **partly fixed (residual parked: R45)** | `PageLimits.swift:36-49,56-85` `droppingCutNumber` steps back over trailing tokens that hold a digit or have no letter; tests `cutNeverKeepsPartOfANumber` (14 cases), `cutRemovesANumberSplitAcrossLines`, `cutKeepsTheLabelButNotItsNumber` pass. Description is accurate: the loop stops at the first trailing token that has a letter and no digit (`guard token.contains(where: \.isNumber) \|\| !token.contains(where: \.isLetter) else { break }`), so a trailing token made only of OCR confusable letters (e.g. letters mapped to digits by pipeline 2.2) is kept. Tests only cut at digits and `x` filler. Parked by R45 (`.superpowers/sdd/phase-8/progress.md:186`) to Phase 9's first task |
| M2 | passed | `phase-8-claims.md:36` lists sender, letter date, date-bearing sentence; no type/phone/email, no deadline wording; matches `ReadBack` |
| M3 | passed | `docs/architecture.md:165` (2.2 ExplainClient row) and `:389-402` (3.6) mark the offline class "superseded by the V-G fallback" |
| M4 | passed | `LetterExplanation.swift:359-367` counts-only `CustomStringConvertible`, `CustomDebugStringConvertible`, `CustomReflectable`; same extensions for `WhatToDo` (`:370`) and `Contact` (`:378`) |
| M5 | passed (reported); not rerun | Coverage table in claims with command and per-target lines; sufficiency is the founder's |
| M6 | passed | `NoDiskWriteTests.swift:98-110` `metalExemptionIsRunnerRelative` matches `Library/Caches/<any runner>/com.apple.metal/{functions,libraries}.list` only; rejects other names, nesting and `.tmp`. Release run passes |
| T1a | passed | `architecture.md:179` "nine generic targets"; E1 edges include `DocumentText` (`:136`) and `DiagnosticLog` (`:143`) |
| T1c | passed | `architecture.md:162,168` "must never import" columns include Vision/VisionKit for Redaction and LetterSchema (edit in `ee392c3`) |
| T5c | passed | `CandidateScannerTests.swift:34-43` table-driven `confusableMapping`, one case per 2.2 row; suite passes |
| T6-1 | passed | `docs/decisions.md:147` records that labels need a leading word boundary only (prefix match accepted, safe direction) |
| T8a | passed | `evals/quote-match-vectors.json:56` now says "after step 3"; `sync_fixtures.py --check` confirms the Tests copy matches |
| T8d | passed | The "to be created at build" sentence near `architecture.md:447` is gone. Observation: the mapping table at `architecture.md:981` still says "(to be created)" for the same vector file; not the cited line, cosmetic |
| T10a | passed | `QuoteGuard.swift:32,67,78` use `NorwegianDates.contains`/`sameDay`, which compares year, month and day explicitly (`NorwegianDates.swift:93-100`) |
| T14b | passed (code); device run not verifiable | `RecordStoreTests.swift:120-128` checks protection on the directory path too; still skipped on the simulator, to run on the phone |
| T15a | passed | `PrivacyCoverController.swift:36-52` observes with `queue: nil`; `PrivacyUITests` (8) pass |

## Gate 8 criteria

| Criterion | Verdict | Reason |
|---|---|---|
| Redaction recall 30/30 mode V, mode I, negatives | passed (simulator) | RedactionTests 69 pass (`recallModeV`, `recallModeI`, `negativeControls`) |
| Quote guard passes every vector in both shared files | passed | LetterSchemaTests 65 pass; Python evals tests OK; `sync_fixtures --check` in sync |
| No disk write on default path, simulator | passed | PipelineTests pass in Debug (full run) and Release |
| No disk write on a phone | not verifiable | Needs the founder's iPhone (device item 4) |
| Storage attributes on a phone (9.5) | not verifiable | `savedFilesHaveCompleteProtection` skipped on the simulator; phone needed |
| V-C passes on a phone | not verifiable | Founder's iPhone; blocking until done |
| V-A checked on a phone | not verifiable | Founder's iPhone |
| Gate 7 fallbacks built: V-B, V-F, V-G, V-L | passed (code) | `ContainerPurge`, `PrivacyCoverController`, `ExplainFailure` has no offline case, `Log` only `Logger` user; `architecture OK`. V-F timing on a real scene is not verifiable here |
| Package code coverage reported | passed (reported) | Table in claims; I did not rerun it; no target set, founder decides sufficiency |
| CI green, `architecture OK` | `architecture OK` passed; CI not verifiable | Not pushed, no CI run exists |
| Founder replies "APPROVED" | not verifiable | Pending |

## Failures and clear fixes

- None failed.
- M1 is only partly fixed by design: the trailing-confusable-only token residual is parked to Phase 9's first task (R45). It must land before any proxy traffic.
- Cosmetic: `docs/architecture.md:981` still says "(to be created)" for `evals/quote-normalisation-vectors.json`, which now exists.

## Founder-only items

- Push the branch and check CI (including the Release `PipelineTests` step and the R37 paths).
- Phone runs: V-C (airplane mode and packet capture), V-A (two-page scan), device item 4 (`PipelineTests` on the phone), device item 5 (`SecureStoreTests` including `savedFilesHaveCompleteProtection`), V-F 6b on S4b (switcher, Control Centre, incoming call, long-press, VoiceOver).
- Decide whether the reported coverage is enough.
- Task 17 incident cleanup (`rm` of the mutation leftovers, `log erase --all`).
- Reply "APPROVED" for Gate 8.

## Verdict

All verifiable items pass on the simulator and in local tooling: 58 + 4 Python tests, `architecture OK`, fixtures in sync, lint clean, 248 package tests and 4 Release PipelineTests green, both app builds succeed, and xcodegen is reproducible with no diff. Every fix-wave finding (I1, M2–M6, T1a, T1c, T5c, T6-1, T8a, T8d, T10a, T14b, T15a) checks out in the files; M1 is partly fixed with the R45 residual accurately described and parked. Gate 8 cannot close yet: CI, V-C (blocking), V-A, the phone runs of 9.4 and 9.5, V-F 6b and the founder's coverage decision and "APPROVED" are outside what I can verify.

## Gate 8 outcome (2026-12-21)

Passed by founder decision on simulator evidence ("Simulator is enough, APPROVED"). Simulator pre-runs of all six device items are recorded in `phase-8-device.md` and contradict no claim. The phone runs (V-C, V-A, items 4, 5 and 6b) are carried to the start of Phase 11; until V-C passes on a phone no real letter is scanned. Coverage is accepted as reported. See `docs/decisions.md`, 2026-12-21, "Gate 8 passed on simulator evidence".
