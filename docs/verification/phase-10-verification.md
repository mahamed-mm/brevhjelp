# Phase 10 verification (the last run)

The cells "commit", "result" and "time" are filled after the run (plan, Task 20, Step 5). Nothing here is claimed until they are. iOS Simulator and this Mac only; CI is Linux only and the branch is not pushed. One run at a time: the package tests use every core.

## Suites

| Suite | Command | Commit | Result | Time |
|---|---|---|---|---|
| AppTests | `tools/app-tests.sh unit` | | | |
| SnapshotTests | `tools/app-tests.sh snapshots` | | | |
| AppUITests | `tools/app-tests.sh ui` | | | |
| Release (no debug code in the app) | `tools/app-tests.sh release` | | | |
| DocumentCore package | `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"` | | | |
| Proxy | `proxy/.venv/bin/python -m unittest discover -s proxy/tests -t proxy` | | | |
| Evals | `PYTHONPATH=proxy proxy/.venv/bin/python -m unittest discover -s evals/tools` | | | |
| Tools | `python3 -m unittest discover -s tools/tests` | | | |

## The nine checks

| Check | Commit | Result | Time |
|---|---|---|---|
| `python3 tools/check_architecture.py` | | | |
| `python3 tools/sync_fixtures.py --check` | | | |
| `python3 tools/sync_contract.py --check` | | | |
| `python3 tools/gen_strings.py --check` | | | |
| `python3 tools/gen_tokens.py --check` | | | |
| `python3 tools/check_app_rules.py --check` | | | |
| `python3 tools/check_snapshots.py` (without `--allow-missing`) | | | |
| `swift format lint --strict --recursive App AppTests SnapshotTests AppUITests TestSupport DocumentCore/Sources DocumentCore/Tests SpikeLab` | | | |
| `python3 -m unittest discover -s tools/tests` | | | |

## Also in Step 5

| What | Commit | Result | Time |
|---|---|---|---|
| `xcodegen generate` leaves no diff | | | |
| No new concurrency warning | | | |

## Look at during the run

- `HistoryViewTests.theListTellsVoiceOverThatALetterIsGone` failed now and then (open point 10, F21).
- `RootViewTests.everyPageHasAScreen` failed twice earlier; the cause was found and fixed (two tests acted before their window had appeared).
- `Flow5PagesUITests` presses a button within the first second on purpose; a very busy Mac could miss that second.
