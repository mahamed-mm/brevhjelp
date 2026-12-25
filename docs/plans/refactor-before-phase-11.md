# Clean-up and refactor before Phase 11

Written on 25 December 2026 at the founder's request: KISS, DRY, and no full disk. Runs before `docs/plans/phase-11.md`.

**Done on 25 December 2026.** Last run: package 556, app 786, pictures 145, tap-through 26 tests, the App Store build, proxy, evals and tools, all passed. One app test (`deleteEverythingRunsAllSevenSteps`) failed in an earlier run and passed in this one; the cause is not known, see Phase 11 Task 5. An independent review found no weaker privacy test; its points are fixed.

## What was measured

| What | Size | Verdict |
|---|---|---|
| Documents, all 184 of them (80 are copies of the 20 test letters) | 2.7 MB | No space to win. Too many to find your way in |
| Swift and Python code | 2.8 MB | No space to win |
| Repeated code (8 lines or more) in the app, the package and the proxy | 0.0 %, 0.1 %, 2.0 % | Already DRY. The 2 % is one file that a tool copies on purpose |
| Repeated code in the tests | 2 to 3 % | A few helpers stand twice or three times |
| Pictures of the screens, 411 | 124 MB of the 132 MB in the project | The one thing in the project that is big |
| Old versions of those pictures in git | about 290 MB, 885 versions | Grows with every retake |
| Test results, build files, the last helper folder | about 2.9 GB | Can go |
| Build files and test results in Claude's temporary folder | about 6.6 GB | Can go |

So the disk is filled by leftovers of test runs, not by files of the project.

## Rules from now on (they join the Global Constraints of Phase 11)

1. **Stop at 15 GB.** Before a helper starts and before a long test run, look at the free space. Under 15 GB: no new helper folder, tell the founder.
2. **At most three helper folders,** and a joined one is handed to the clean-up before the next three start.
3. **A helper folder without pictures.** Only a task that changes a screen gets `SnapshotTests/References`; the others leave it out (git sparse checkout). Saves 124 MB each time.
4. **Pictures are taken once,** at the end of a phase, not after each fix. While work goes on, a changed picture is looked at and not committed.
5. **Fewer documents.** A phase leaves one evidence file, `docs/verification/phase-N.md`, not three, and one list for the founder. Notes between helpers stay in `.superpowers` and never enter git.

## Tasks

Each is one commit, with all suites that it touches green before and after. No behaviour changes in any of them.

### R1: Test runs clean up after themselves

`tools/app-tests.sh`, `tools/tests/test_app_tests_sh.py`

- Build files go to `build/xcode` inside the folder that runs the test, so that they leave with it. Today Xcode keeps a set for each folder in its own place.
- After a run the three newest results stay in `build/test-results`, and older ones are removed. A failed run is never removed by the run that follows it.
- Tests: `test_keeps_the_three_newest_results`, `test_never_touches_another_folder`, `test_low_disk_space_stops_the_run`.

### R2: Fewer pictures

`SnapshotTests/Support/SnapshotCase.swift`, `design/snapshot-coverage.md`, `tools/check_snapshots.py`

- The 48 pictures that are both dark and at the largest text go (28 MB). Dark colours are still checked at the normal size, and the largest text in light.
- 124 MB → 97 MB.
- **Tried and dropped:** saving the pictures without transparency and without PNG's filters. In a sample packed with Python they got 17 % smaller, but Apple's own way of writing them made them 15 % larger.
- **Cost:** a fault that shows only in dark *and* at the largest text is no longer caught by a picture. The phone sheet of Phase 11 gets one look at it.

### R3: One place for test material

`DocumentCore/Package.swift`, `project.yml`, `tools/sync_fixtures.py`, `tools/check_architecture.py`, the test folders

- Until now the 20 letters stood in five places, the maker of ID numbers in three, the drawer of test pages in three.
- A new target `TestMaterial`, for tests only, holds the letters, one reader for them and those two helpers. (The vector files already had one copy only.) The package's tests and the app's tests both use it. `evals/letters` stays the source.
- `check_architecture.py` refuses any product or production target that uses it.
- 65 files fewer.

### R4: Remove what nothing uses

- `legacy/xcode-template` (the old Xcode template; it stays in git's history).
- The eight `SmokeTests.swift` and the nine `...Module` names that exist only for them. They proved that the empty package could be built, in Phase 7.
- Names in the app that stand in one place only were looked at one by one. All stay: they are colours and symbols of the design tables, words of the schema, names the system calls, or wait for the founder's answer (`mainPhone`, `pickerProvenance`).
- `SpikeLab` stays until sitting 1 of Phase 11 is done, and goes then (1,100 lines).

### R5: Documents in order

- `docs/README.md`: one page, what stands where and which file wins.
- Finished papers move to `docs/archive/`: the plans of Phases 7, 8 and 10, the claims and reviews, the Figma checks, and the reviews of Phases 3 to 6. Moved, not deleted. Links are corrected, and a check fails on a dead link.
- **Not done, against the first draft of this plan:** `docs/decisions.md` stays whole, because only about 11 of its 402 rows were replaced, about 2 % of the file. `research/` stays where it is: it already is a folder of its own, and `CLAUDE.md` and two agents point to it. Files that Phase 11 still writes to stay too: the plan of Phase 9 and `phase-8-verification.md`.

### In Phase 11, not here

- `WrittenDates.swift` has 1,874 lines and is the one file that is too long. Phase 11 Task 8 moves its words into one shared file anyway. The same task then splits the rest into four files: characters, pieces, dates, time limits.

## What I advise against

- **Joining the two readers of dates.** One is strict because it approves a deadline, the other is generous because it looks for anything suspicious. Together one of the two checks gets weaker.
- **Rewriting git's history** to lose the old pictures. The repository is public and pushed; it needs a forced push and breaks every copy.
- **Fewer tests.** They are most of the code, and they take under 2 MB.

## Order

Clean-up (founder) → R1 → R2 → R3 → R4 → R5 → Phase 11. R4 and R5 can run beside R2 and R3.
