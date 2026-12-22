import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import check_snapshots as snapshots  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

COVERAGE = """# Snapshot coverage

## States

| State id | Figma | Tier |
|---|---|---|
| `promise` | 19:183 | M |
| `result.found` | 22:407, 44:1463 | S |
| `rtl.low.b` | — | 1 |

## Frames without a picture

| Figma | Reason |
|---|---|
| 21:264 | Apple's own screen. |

## Figma frames

| Figma | Name |
|---|---|
| 19:183 | 02 Privacy Promise |
| 22:407 | 06 Result |
| 44:1463 | 06n Result — Norsk |
| 21:264 | 04 Scanner |
"""

CODE_MAP = """# Code map

| Component | Figma | Swift file |
|---|---|---|
| Button | 13:66 | `App/PrimaryButton.swift` |
"""

SOMALI = ["so-light-default.png", "so-dark-default.png", "so-light-ax5.png"]
MATRIX = [f"{language}-{look}-{size}.png"
          for language in ("so", "nb", "en")
          for look in ("light", "dark") for size in ("default", "ax5")]


class CheckSnapshotsTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.write("design/snapshot-coverage.md", COVERAGE)
        self.write("SnapshotTests/References/ENVIRONMENT", "iPhone 17 · iOS 27.2\n")
        for name in MATRIX:
            self.picture(f"promise/{name}")
        for name in SOMALI:
            self.picture(f"result.found/{name}")
        self.picture("rtl.low.b/so-light-default.png")

    def write(self, path, text):
        path = self.root / path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def picture(self, path):
        self.write(f"SnapshotTests/References/{path}", "png")

    def change(self, old, new):
        self.assertIn(old, COVERAGE)
        self.write("design/snapshot-coverage.md", COVERAGE.replace(old, new))

    def drop(self, path):
        (self.root / "SnapshotTests/References" / path).unlink()

    def assertViolations(self, *expected, allow_missing=False):
        self.assertEqual(snapshots.check(self.root, allow_missing), list(expected))

    def test_complete(self):
        self.assertViolations()

    def test_tier_sizes(self):
        self.assertEqual(sorted(snapshots.TIERS["M"]), sorted(MATRIX))
        self.assertEqual(sorted(snapshots.TIERS["S"]), sorted(SOMALI))
        self.assertEqual(snapshots.TIERS["1"], ["so-light-default.png"])

    # Pictures

    def test_missing_file(self):
        self.drop("result.found/so-light-ax5.png")
        self.assertViolations(
            "missing: SnapshotTests/References/result.found/so-light-ax5.png")

    def test_a_half_recorded_state_is_an_error_even_with_allow_missing(self):
        self.drop("result.found/so-light-ax5.png")
        self.assertViolations(
            "missing: SnapshotTests/References/result.found/so-light-ax5.png",
            allow_missing=True)

    def test_allow_missing_accepts_a_state_with_no_pictures(self):
        self.drop("rtl.low.b/so-light-default.png")
        self.assertViolations(
            "missing: SnapshotTests/References/rtl.low.b/so-light-default.png")
        self.assertViolations(allow_missing=True)

    def test_extra_file(self):
        self.picture("result.found/nb-light-default.png")
        self.picture("rtl.low.b/notes.txt")
        self.assertViolations(
            "extra: SnapshotTests/References/result.found/nb-light-default.png",
            "extra: SnapshotTests/References/rtl.low.b/notes.txt", allow_missing=True)

    def test_a_file_outside_a_state_folder_is_extra(self):
        self.picture("so-light-default.png")
        self.picture("promise/old/so-light-default.png")
        self.assertViolations(
            "extra: SnapshotTests/References/promise/old/so-light-default.png",
            "extra: SnapshotTests/References/so-light-default.png")

    def test_finder_files_are_ignored(self):
        self.picture(".DS_Store")
        self.picture("promise/.DS_Store")
        self.assertViolations()

    def test_unknown_state_id(self):
        self.picture("promis/so-light-default.png")
        self.assertViolations("unknown state: SnapshotTests/References/promis")

    def test_missing_environment(self):
        self.drop("ENVIRONMENT")
        self.assertViolations("missing: SnapshotTests/References/ENVIRONMENT",
                              allow_missing=True)

    # Figma frames

    def test_a_frame_nothing_names(self):
        self.change("| 21:264 | 04 Scanner |",
                    "| 21:264 | 04 Scanner |\n| 24:821 | 08 Error |")
        self.assertViolations("frame: 24:821 (08 Error) has no state and no reason",
                              allow_missing=True)

    def test_a_state_names_an_unknown_frame(self):
        self.change("| `rtl.low.b` | — |", "| `rtl.low.b` | 99:1 |")
        self.assertViolations("frame: rtl.low.b names 99:1, which is not a listed frame")

    def test_an_exclusion_names_an_unknown_frame(self):
        self.change("| 21:264 | Apple's own screen. |",
                    "| 21:264 | Apple's own screen. |\n| 99:1 | Gone. |")
        self.assertViolations("frame: an exclusion names 99:1, which is not a listed frame")

    def test_an_exclusion_needs_a_reason(self):
        self.change("| 21:264 | Apple's own screen. |", "| 21:264 | |")
        self.assertViolations("frame: 21:264 is left out without a reason")

    def test_a_frame_is_not_both_pictured_and_left_out(self):
        self.change("| 21:264 | Apple's own screen. |",
                    "| 21:264 | Apple's own screen. |\n| 19:183 | Twice. |")
        self.assertViolations("frame: 19:183 has a state and is also left out")

    # The coverage file itself

    def test_unknown_tier(self):
        self.drop("rtl.low.b/so-light-default.png")
        self.change("| `rtl.low.b` | — | 1 |", "| `rtl.low.b` | — | L |")
        self.assertViolations("coverage: rtl.low.b: unknown tier 'L'")

    def test_duplicate_state(self):
        self.change("| `rtl.low.b` | — | 1 |", "| `rtl.low.b` | — | 1 |\n| `promise` | — | S |")
        self.assertViolations("coverage: promise: listed twice")

    def test_unreadable_figma_cell(self):
        self.change("| `rtl.low.b` | — |", "| `rtl.low.b` | soon |")
        self.assertViolations("coverage: rtl.low.b: 'soon' is not a frame id or —")

    def test_an_empty_or_renamed_section_is_an_error(self):
        for heading in ("States", "Frames without a picture", "Figma frames"):
            with self.subTest(heading):
                self.change(f"## {heading}\n", f"## {heading} (old)\n")
                self.assertIn(f"coverage: no table under '## {heading}'",
                              snapshots.check(self.root, True))

    def test_more_columns_are_allowed(self):
        self.change("| State id | Figma | Tier |\n|---|---|---|",
                    "| State id | Figma | Tier | Review |\n|---|---|---|---|")
        self.assertViolations()

    # design/code-map.md

    def test_code_map_file_exists(self):
        self.write("design/code-map.md", CODE_MAP)
        self.write("App/PrimaryButton.swift", "")
        self.assertViolations()

    def test_code_map_names_a_missing_file(self):
        self.write("design/code-map.md", CODE_MAP)
        self.assertViolations("code map: App/PrimaryButton.swift does not exist")

    def test_code_map_row_without_a_swift_file(self):
        self.write("design/code-map.md", CODE_MAP.replace("`App/PrimaryButton.swift`", "soon"))
        self.assertViolations("code map: Button: no Swift file")

    def test_code_map_without_a_table(self):
        self.write("design/code-map.md", "# Code map\n")
        self.assertViolations("code map: no table with a 'Swift file' column")

    # Command line

    def run_main(self, *arguments):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = snapshots.main(["--root", str(self.root), *arguments])
        return code, out.getvalue()

    def test_main(self):
        self.assertEqual(self.run_main(), (0, "snapshots OK: 3 of 3 states recorded\n"))
        self.drop("rtl.low.b/so-light-default.png")
        self.assertEqual(self.run_main("--allow-missing"),
                         (0, "snapshots OK: 2 of 3 states recorded\n"))
        code, output = self.run_main()
        self.assertEqual(code, 1)
        self.assertEqual(
            output, "missing: SnapshotTests/References/rtl.low.b/so-light-default.png\n")


class RepositoryTests(unittest.TestCase):
    def test_repository_passes(self):
        self.assertEqual(snapshots.check(ROOT, allow_missing=True), [])

    def test_the_coverage_table_is_the_plans(self):
        coverage = snapshots.read_coverage(ROOT)
        tiers = [state.tier for state in coverage.states]
        screens = [s for s in coverage.states if not s.id.startswith("components.")]
        self.assertEqual(len([s for s in screens if s.tier == "M"]), 16)
        self.assertEqual(len([s for s in screens if s.tier == "S"]), 42)
        self.assertEqual(tiers.count("1"), 6)
        self.assertEqual(len(coverage.frames), 42)
        self.assertEqual(len(coverage.excluded), 5)


if __name__ == "__main__":
    unittest.main()
