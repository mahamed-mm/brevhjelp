# Phase 10 verification (the last run)

> **Gate 10 passed on 25 December 2026** (founder: "APPROVED"), on simulator evidence. The Linux checks were green on pull request 11 and on `main` after the merge. The Swift suites do not run there; their evidence is the run below.

The last run, 25 December 2026, 00:47 to 02:00, on commit `b368142`. Commits after it change documents only. iOS Simulator and this Mac only; CI is Linux only and the branch is not pushed. One run at a time: the package tests use every core.

## Suites

| Suite | Command | Commit | Result | Time |
|---|---|---|---|---|
| AppTests | `tools/app-tests.sh unit` | `b368142` | 786 passed, 1 skipped (`everythingIsProtected`: file protection needs a phone) | 35 min |
| SnapshotTests | `tools/app-tests.sh snapshots` | `b368142` | 145 passed, no picture drawn twice | about 2 min |
| AppUITests | `tools/app-tests.sh ui` | `b368142` | 26 passed | 30 min |
| Release (no debug code in the app) | `tools/app-tests.sh release` | `b368142` | passed: none of 11 debug names in the app | about 1 min |
| DocumentCore package | `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | `b368142` | 565 passed | about 5 min |
| Proxy | `proxy/.venv/bin/python -m unittest discover -s proxy/tests -t proxy` | `b368142` | 319 passed, 2 skipped: the proxy has no reader of deadline words and lengths yet, planned before Phase 9 Part B | 3 s |
| Evals | `PYTHONPATH=proxy proxy/.venv/bin/python -m unittest discover -s evals/tools` | `b368142` | 89 passed | 2 s |
| Tools | `python3 -m unittest discover -s tools/tests` | `b368142` | 215 passed | 10 s |

## The nine checks

| Check | Commit | Result | Time |
|---|---|---|---|
| `python3 tools/check_architecture.py` | `b368142` | ok | 4 s |
| `python3 tools/sync_fixtures.py --check` | `b368142` | ok | under 1 s |
| `python3 tools/sync_contract.py --check` | `b368142` | ok | under 1 s |
| `python3 tools/gen_strings.py --check` | `b368142` | ok | under 1 s |
| `python3 tools/gen_tokens.py --check` | `b368142` | ok | under 1 s |
| `python3 tools/check_app_rules.py --check` | `b368142` | ok | under 1 s |
| `python3 tools/check_snapshots.py` (without `--allow-missing`) | `b368142` | ok, 93 of 93 states | under 1 s |
| `swift format lint --strict --recursive App AppTests SnapshotTests AppUITests TestSupport DocumentCore/Sources DocumentCore/Tests SpikeLab` | `b368142` | ok | 5 s |
| `python3 -m unittest discover -s tools/tests` | `b368142` | ok | 10 s |

## Also in Step 5

| What | Commit | Result | Time |
|---|---|---|---|
| `xcodegen generate` leaves no diff | `b368142` | ok | |
| No compiler warning in the test builds | `b368142` | 0 (built on top of earlier builds; the one warning seen the same night was removed in `693de3d`) | |

## Known to fail now and then, all green in this run

- `HistoryViewTests.theListTellsVoiceOverThatALetterIsGone` failed now and then (open point 10, F21).
- `RootViewTests.everyPageHasAScreen` failed twice earlier; the cause was found and fixed (two tests acted before their window had appeared).
- `Flow5PagesUITests` presses a button within the first second on purpose; a very busy Mac could miss that second.
