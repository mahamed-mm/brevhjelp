# Phase 7 verification (independent verifier)

- Date: 2026-12-20. Branch `phase-7`, HEAD `dfe861f`. Working tree clean before and after (xcodegen produced no change).
- Not available to me: a physical iPhone (so no device spike verdicts V-A..V-M), GitHub Actions (branch not pushed, so no CI run), the founder's Somali judgement (V-I, Somali copy). Simulator only for builds and package tests.
- Read-only except this file. No commit, no push.

## Commands rerun

| Command | Decisive output | Result |
|---|---|---|
| `python3 -m unittest discover -s tools/tests` | `Ran 36 tests` / `OK` (claims said 31; fix wave added 5) | passed |
| `python3 tools/check_architecture.py` | `architecture OK` | passed |
| `python3 tools/gen_strings.py --check` | no output, exit 0 | passed |
| `python3 tools/sync_fixtures.py --check` | `fixtures in sync (20 files)` | passed |
| `python3 -m unittest evals/tools/test_normalise.py` | `Ran 4 tests` / `OK` (claims said 2) | passed |
| `swift format lint --strict --recursive App DocumentCore SpikeLab` | no output, exit 0 | passed |
| `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | `** TEST SUCCEEDED **`; Swift Testing runs: 6x1 + 4 + 7 + 9 = 26 tests, all passed (claims said 25; RedactedText description test added) | passed |
| `xcodebuild -project Brevhjelp.xcodeproj -scheme Brevhjelp -destination "$(tools/sim-destination.sh)" build` | `** BUILD SUCCEEDED **` | passed |
| `xcodebuild -project Brevhjelp.xcodeproj -scheme SpikeLab -destination "$(tools/sim-destination.sh)" build` | `** BUILD SUCCEEDED **` | passed |
| `/opt/homebrew/bin/xcodegen generate` then `git status --porcelain` | empty output: committed project equals generated project; no restore needed | passed |

## Claims

| Claim row | Verdict | Evidence |
|---|---|---|
| Cheap-check table (31 tests, 2 normaliser tests, 25 Swift tests) | passed (claim stale: now 36 / 4 / 26) | rerun above |
| Task 1: template moved, app regenerated, reproducible from project.yml | passed | app build succeeded; xcodegen no diff |
| Task 2: DocumentCore graph, sim-destination.sh | passed (claim stale: 26 tests) | package tests succeeded; script prints a simulator destination |
| Task 3: architecture/log/key checks | passed (claim stale: more tests, wider log regex) | `architecture OK`; `tools/check_architecture.py:43` widened regex; CI itself not run |
| Task 3: CI workflow works | not verifiable | needs the founder's push; ci.yml read only (permissions read-only and Xcode pinned to 27.2 are present) |
| Task 4: PageMarker, RedactedText | passed | package tests pass; `RedactedText.swift` now has count-only descriptions |
| Task 5: LetterExplanation strict decoding, fixtures | passed | package tests; `sync_fixtures --check` |
| Task 6: normalisation vectors and normaliser | passed (claim stale: 4 tests, plus `evals/quote-match-vectors.json`, 15 pairs) | normaliser tests OK |
| Task 7: String Catalog generated | passed (claim stale: 36 tests in tools/tests) | `gen_strings.py --check` exit 0; app build OK. Somali copy needs_review: founder only |
| Task 8: SpikeLab and S1 build | passed (build only) | SpikeLab build succeeded; behaviour not verifiable without a device |
| Task 9: S2 OCR spike | passed (build only; claim stale: list errors no longer masked, stale-image rerun fixed `CaptureSpike.swift:30-31`) | build OK |
| Task 10: S3-S5 spikes and spike_server.py | passed (build only; claim stale: slow-read mode, 2 MB case added) | build OK; spike_server tests inside the 36 |
| Task 11: S6-S8 spikes | passed (build only) | build OK |
| Device verdicts V-A..V-M all "pending founder device run" | not verifiable | all still pending in `phase-7-spikes.md`; no device evidence recorded |

## Review findings (fix before Gate 7)

| ID | Verdict | Evidence |
|---|---|---|
| I1 V-B images-read variant | passed | `CaptureSpike.swift:17-22, 52-53, 90-97, 168`; spikes.md V-B names the images-read variant decisive |
| I2 V-G partial-upload case | passed | `tools/spike_server.py:8,19,65` slow-read mode; `BytesSentSpike.swift:43,134` 2 MB case (d); Phase 9 recheck at `docs/implementation-plan.md:152` |
| I3 V-I plural discrimination | passed | `SpikeLab/SpikePlurals.xcstrings:50` tagged `[so:one] %lld` markers; `LocaleSpike.swift` extended |
| I4 V-F per-case checklist | passed | spikes.md V-F steps 2-6 (home swipe, slow swipe, overlays with device screenshot, cold relaunch) |
| I5 V-M precondition | passed | spikes.md V-M step 0 and step 3 (iOS version, iOS 17 simulator) |
| I6 device setup section | passed | spikes.md "Before you start"; `Config/Signing.xcconfig` with optional `#include?`; `.gitignore` entry for `Signing.local.xcconfig` |
| I7 Apple citations (V-C, V-E, V-K) | passed (rechecked after 39e04e8) | Fetched the Apple JSON for every cited page: every quoted phrase is present and supports its sentence (VNDocumentCameraViewControllerDelegate lists the three delegate methods; VNDocumentCameraScan has "through the delegate method"; VNRecognizeTextRequest "finds and recognizes text in an image"; Vision overview "pretrained machine learning models"; isExcludedFromBackup "True if resource should be excluded from backups" and the reset warning). V-C(c) honestly records that Apple's reference does not state on-device processing: I confirmed none of the six fetched Vision/VisionKit pages contain on-device, network, cloud or server wording. That is a truthful attempt, which is what I7 demanded, but it is not a citation: the R-27 documentation leg stays open as a founder/privacy-reviewer question (listed below) |
| I8 quote check vectors | passed | `evals/quote-match-vectors.json` (15 pairs), `check_quote` in `evals/tools/normalise.py`, decision row `docs/decisions.md:101` |
| I9 RedactedText descriptions | passed | `RedactedText.swift` CustomStringConvertible/CustomDebugStringConvertible/CustomReflectable; test `descriptionsAreCountOnly` |
| M1 log check forms | passed | `tools/check_architecture.py:43` |
| T3 exemption narrowed | passed | `tools/check_architecture.py:45-46` exact paths |
| T3 ci permissions + pinned Xcode | passed (CI unrun) | `.github/workflows/ci.yml:6-7, 27-30, 46-49, 58-61` |
| M6 SWIFT_EMIT_LOC_STRINGS | passed | `project.yml:26, 46` |
| M9 V-L checklist | passed | spikes.md:215 (Include Info Messages) |
| M10 V-C whole-device capture | passed | spikes.md V-C step 3 (`rvictl`, `tcpdump`, byte-identical check) |
| M11 V-J voice check | passed | spikes.md:188 |
| M12 V-A method wording | passed | spikes.md:38 (citation now present) |
| M14 decision rows | passed | `docs/decisions.md:102-104` (R10, R8, OfficialLink.domain); M8 row at :105 |
| T8 V-B wording | passed | spikes.md V-B method and reading paragraph |
| T9 stale OCR rerun, masked language error, iOS version shown | passed | `CaptureSpike.swift:30-31`; `OCRSpike.swift:9,190-198` (error shown as UNAVAILABLE); device/iOS line printed |
| T10 empty Mac address | passed | `BytesSentSpike.swift:48-60,119` refuses to run until an address is typed |
| M13 zero-width order decision | not verifiable | decided by founder and ai-pipeline-designer at Gate 7; vectors still pin the current behaviour |

## Gate 7 criteria

| Criterion | Verdict | Reason |
|---|---|---|
| CI green on the founder's push (all four jobs) | not verifiable | branch not pushed; no run exists |
| `check_architecture.py` reports `architecture OK` | passed | rerun above |
| All 13 spikes written up with device evidence or documented documentation-only reason | not verifiable | write-ups and checklists exist for V-A..V-M, but every device verdict is pending; V-K documented, V-C has no Apple on-device statement (open R-27 question) |
| Every false spike has its fallback in `docs/decisions.md` | not verifiable | no spike is decided false or true yet |
| Founder has judged V-I (Somali formats) | not verifiable | founder only |
| Founder replies "APPROVED" | not verifiable | founder only |

## Failures and clear fixes

- None. (I7 was fixed by 39e04e8; see its row.)


## Founder-only items

- Run the device checklists and record device, iOS version, screenshots and verdicts for V-A..V-J, V-L, V-M (V-E and V-K are documentation-only).
- Judge V-I (Somali date, number and plural formats). All Somali strings remain needs_review.
- Supply real bundle ids and a team id (git-ignored `Config/Signing.local.xcconfig`).
- Push the branch and confirm CI green on all four jobs.
- Decide the ai-pipeline 7.1 zero-width/whitespace ordering (review M13).
- Decide whether device evidence without an Apple on-device statement satisfies DPIA R-27 (V-C documentation leg), or find another Apple source before Phase 8.
- Reply "APPROVED".

## Verdict

The code, tooling and simulator evidence are sound: every command in the plan passes, the generated project is reproducible, and all fix-wave findings are present in the files, including I7 after 39e04e8 (citations checked against Apple's JSON; V-C honestly has no Apple statement, which is an open question, not a defect). No item fails. Gate 7 itself cannot pass yet: CI has not run, no device spike has a verdict, and V-I and the final "APPROVED" are founder-only.
