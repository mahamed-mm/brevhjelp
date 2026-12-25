"""tools/app-tests.sh with stand-ins for xcodebuild, xcrun, lsof and the proxy's Python."""
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "app-tests.sh"
SUMMARY = '{"passedTests": 3, "failedTests": 0, "expectedFailures": 0}'
# What xcodebuild does for the Release check: an app with `%s` in it, among bytes that are no text.
RELEASE_BUILD = r'''case " $* " in *" -configuration Release "*) ;; *) exit 0 ;; esac
app=build/xcode/Build/Products/Release-iphoneos/Brevhjelp.app
mkdir -p "$app"
printf '\000\001%s\000\002' > "$app/Brevhjelp"'''
SEAM = {
    "DebugLaunch.swift": """#if DEBUG
  struct DebugLaunch {
    let text = environment["BH_LETTER"]
    enum Camera { case on }
  }
  private final class DebugCamera {}
#endif
""",
    "DebugLetters.swift": "#if DEBUG\n  struct DebugLetter {}\n#endif\n",
}


class AppTestsScriptTests(unittest.TestCase):
    def run_script(self, argument, *, xcrun=f"echo '{SUMMARY}'", xcodebuild="exit 0",
                   seam=SEAM, free_mb=20_000, older=(), **variables):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = self.root = Path(tmp.name)
        (root / "tools").mkdir()
        (root / "DocumentCore").mkdir()
        for path in older:
            (root / path).mkdir(parents=True)
            (root / path / "log").touch()
        shutil.copy(SCRIPT, root / "tools/app-tests.sh")
        (root / "App/Debug").mkdir(parents=True)
        for name, text in seam.items():
            (root / "App/Debug" / name).write_text(text)
        stubs = {
            "bin/xcodebuild": xcodebuild,
            "bin/xcrun": xcrun,
            "bin/lsof": "exit 0",
            "bin/df": f"echo header; echo /dev/disk 0 0 {free_mb} 0% /",
            # The proxy's Python: it exits at once, so the mock proxy never starts.
            "proxy/.venv/bin/python": "echo boom >&2; exit 1",
        }
        for name, body in stubs.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(f"#!/bin/sh\n{body}\n")
            path.chmod(0o755)
        env = dict(os.environ, PATH=f"{root / 'bin'}{os.pathsep}{os.environ['PATH']}", **variables)
        return subprocess.run(["sh", str(root / "tools/app-tests.sh"), argument],
                              env=env, capture_output=True, text=True, timeout=60)

    def test_the_package_tests_run_on_the_same_simulator(self):
        destination = re.search(r'^destination="(.*)"$', SCRIPT.read_text(), re.M)[1]
        self.assertIn("name=iPhone 17", destination)
        run = subprocess.run(["sh", str(SCRIPT.with_name("sim-destination.sh"))],
                             capture_output=True, text=True, timeout=60)
        self.assertEqual((run.returncode, run.stdout), (0, destination + "\n"), run.stderr)

    def test_counts_a_readable_result(self):
        run = self.run_script("unit")
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertIn("AppTests: 3 tests, passed", run.stdout)

    def test_the_package_has_its_own_run_and_is_part_of_all(self):
        run = self.run_script("package", xcodebuild='echo "in $(basename "$PWD"): $*"')
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertIn("in DocumentCore: test", run.stdout)
        self.assertIn("-scheme DocumentCore-Package", run.stdout)
        self.assertIn("DocumentCore: 3 tests, passed", run.stdout)
        self.assertIn("DocumentCore: 3 tests, passed", self.run_script("all").stdout)

    def test_build_files_stay_in_the_folder_of_the_run(self):
        for argument in ["unit", "snapshots", "package", "release"]:
            run = self.run_script(argument, xcodebuild='echo "$*"')
            self.assertIn(f"-derivedDataPath {self.root}/build/xcode", run.stdout)

    def results(self):
        return sorted(path.name for path in (self.root / "build/test-results").iterdir())

    def test_keeps_the_three_newest_results(self):
        older = [f"build/test-results/20260101-00000{n}-7" for n in range(5)]
        for xcodebuild in ["exit 0", "exit 65"]:
            self.run_script("unit", older=older, xcodebuild=xcodebuild)
            kept = self.results()
            self.assertEqual(kept[:2], ["20260101-000003-7", "20260101-000004-7"])
            self.assertEqual(len(kept), 3, "the run itself is the third")

    def test_never_removes_its_own_result(self):
        self.run_script("unit", older=[f"build/test-results/29990101-00000{n}-7" for n in range(5)])
        kept = self.results()
        self.assertEqual(len(kept), 3)
        self.assertFalse(kept[0].startswith("2999"), kept)

    def test_never_touches_another_folder(self):
        others = ["build/test-results/my notes", "build/other/20250101-000000-1",
                  "elsewhere/20250101-000000-1"]
        self.run_script("unit", older=others + [
            f"build/test-results/20260101-00000{n}-7" for n in range(5)])
        for path in others:
            self.assertTrue((self.root / path / "log").exists(), path)

    def test_low_disk_space_stops_the_run(self):
        run = self.run_script("unit", free_mb=15_359, xcodebuild="echo ran")
        self.assertEqual(run.returncode, 1)
        self.assertIn("only 14 GB free", run.stderr)
        self.assertNotIn("ran", run.stdout)
        self.assertEqual(self.run_script("unit", free_mb=15_360).returncode, 0)
        for unknown in ["", "-"]:
            run = self.run_script("unit", free_mb=unknown, xcodebuild="echo ran")
            self.assertEqual(run.returncode, 1)
            self.assertNotIn("ran", run.stdout)

    def test_unreadable_result_is_not_called_zero_tests(self):
        run = self.run_script("unit", xcrun="exit 1")
        self.assertEqual(run.returncode, 1)
        self.assertIn("AppTests: FAILED (result unreadable)", run.stdout)
        self.assertNotIn("zero tests", run.stdout)

    def test_unreadable_result_keeps_the_xcodebuild_exit(self):
        run = self.run_script("unit", xcrun="exit 1", xcodebuild="exit 65")
        self.assertIn("AppTests: FAILED (xcodebuild exit 65; result unreadable)", run.stdout)

    def test_zero_tests_fail(self):
        zero = '{"passedTests": 0, "failedTests": 0, "expectedFailures": 0}'
        run = self.run_script("unit", xcrun=f"echo '{zero}'")
        self.assertEqual(run.returncode, 1)
        self.assertIn("AppTests: 0 tests, FAILED (zero tests ran)", run.stdout)

    def test_prints_how_often_a_snapshot_was_drawn_again(self):
        redraw = '{"message": "Issue recorded: a/b.png is drawn again: 90 pixels"}'
        for warnings, printed in [
            (f'[{redraw}, {redraw}, {{"message": "Issue recorded: something else"}}]', "2 redraws"),
            ("[]", "0 redraws"),
        ]:
            summary = SUMMARY[:-1] + f', "runtimeWarnings": {warnings}}}'
            run = self.run_script("snapshots", xcrun=f"echo '{summary}'")
            self.assertIn(f"SnapshotTests: 3 tests, passed; {printed}\n", run.stdout)
            self.assertEqual(run.returncode, 0)
            run = self.run_script("snapshots", xcrun=f"echo '{summary}'", xcodebuild="exit 65")
            self.assertIn(f"SnapshotTests: 3 tests, FAILED (xcodebuild exit 65); {printed}\n",
                          run.stdout)
            self.assertEqual(run.returncode, 1)

    def test_only_the_snapshot_suite_has_redraws(self):
        self.assertNotIn("redraw", self.run_script("unit").stdout)
        self.assertNotIn("redraw", self.run_script("snapshots", xcrun="exit 1").stdout)

    def test_the_snapshot_helper_writes_the_words_that_are_counted(self):
        helper = SCRIPT.parent.parent / "SnapshotTests/Support/Snapshot.swift"
        words = "is drawn again: "
        self.assertIn(words, helper.read_text())
        self.assertIn(words, SCRIPT.read_text())

    def test_xcodebuild_gets_the_recording_variable(self):
        # xcodebuild hands TEST_RUNNER_<name> to the tests as <name>.
        run = self.run_script("snapshots", xcodebuild='echo "got $TEST_RUNNER_RECORD_SNAPSHOTS"',
                              TEST_RUNNER_RECORD_SNAPSHOTS="1")
        self.assertIn("got 1", run.stdout)

    def release(self, contents, **options):
        return self.run_script("release", xcodebuild=RELEASE_BUILD % contents, **options)

    def test_a_release_without_the_debug_code_passes(self):
        run = self.release("BHExplainEndpoint AppModel Camera")
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertIn("Release: none of 4 debug names in the app, passed\n", run.stdout)

    def test_a_release_with_any_of_the_debug_code_fails(self):
        # A short text of the code is often not in the app as text, so its types count as well.
        for name in ["BH_LETTER", "DebugLaunch", "DebugCamera", "DebugLetter"]:
            run = self.release(f"BHExplainEndpoint 9{name}V AppModel")
            self.assertEqual(run.returncode, 1, name)
            self.assertIn(f"Release: FAILED (debug code in the app: {name})\n", run.stdout)
        run = self.release("BHExplainEndpoint DebugLaunch BH_LETTER DebugLaunch")
        self.assertIn("(debug code in the app: BH_LETTER, DebugLaunch)\n", run.stdout)

    def test_a_release_that_was_not_looked_into_fails(self):
        for run, reason in [
            (self.release("AppModel"), "cannot read the app"),
            (self.release("BHExplainEndpoint", seam={"Empty.swift": ""}), "no names in App/Debug"),
            (self.run_script("release"), "cannot read the app"),
            (self.run_script("release", xcodebuild="exit 65"), "xcodebuild exit 65"),
            (self.run_script("release", xcodebuild=RELEASE_BUILD % "BHExplainEndpoint" + "\nexit 65"),
             "xcodebuild exit 65"),
        ]:
            self.assertEqual(run.returncode, 1, reason)
            self.assertIn(f"Release: FAILED ({reason})\n", run.stdout)

    def test_the_names_looked_for_are_in_the_code(self):
        app = SCRIPT.parent.parent / "App"
        seam = "".join(path.read_text() for path in (app / "Debug").glob("*.swift"))
        self.assertIn('"BH_LETTER"', seam)
        self.assertIn("struct DebugLaunch", seam)
        self.assertIn('"BHExplainEndpoint"', "".join(
            path.read_text() for path in app.rglob("*.swift") if path.parent.name != "Debug"))

    def test_all_looks_into_the_release_as_well(self):
        build = RELEASE_BUILD % "BHExplainEndpoint DebugLaunch"
        run = self.run_script("all", xcodebuild=build)
        self.assertIn("Release: FAILED (debug code in the app: DebugLaunch)\n", run.stdout)
        for one in ["unit", "snapshots"]:
            self.assertNotIn("Release", self.run_script(one, xcodebuild=build).stdout)

    def test_proxy_start_failure_still_prints_the_summary(self):
        run = self.run_script("all", xcodebuild=RELEASE_BUILD % "BHExplainEndpoint")
        self.assertEqual(run.returncode, 1)
        self.assertIn("mock proxy did not start on port 8787", run.stderr)
        self.assertIn("Suites run:", run.stdout)
        self.assertIn("AppTests: 3 tests, passed", run.stdout)
        self.assertIn("SnapshotTests: 3 tests, passed", run.stdout)
        self.assertIn("AppUITests: FAILED (not run: the mock proxy did not start)", run.stdout)
        self.assertIn("Release: none of 4 debug names in the app, passed", run.stdout)


if __name__ == "__main__":
    unittest.main()
