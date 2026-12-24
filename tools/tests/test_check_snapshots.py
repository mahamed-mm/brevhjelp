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

TESTS = """import Testing

@MainActor
struct ScreenSnapshots {
  @Test func promise() throws {
    try snapshot("promise", .matrix) { _ in PromiseView() }
  }

  @Test func resultFound() throws {
    try snapshot("result.found", .somali) { _ in ResultView() }
  }

  @Test func rtlLowB() throws {
    try snapshot("rtl.low.b", .single(rtl: true, contrast: false)) { _ in LowView() }
  }
}
"""
TESTS_PATH = "SnapshotTests/ScreenSnapshots.swift"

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
        self.write(TESTS_PATH, TESTS)

    def write(self, path, text):
        path = self.root / path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def picture(self, path):
        self.write(f"SnapshotTests/References/{path}", "png")

    def change(self, old, new):
        self.assertIn(old, COVERAGE)
        self.write("design/snapshot-coverage.md", COVERAGE.replace(old, new))

    def change_tests(self, old, new):
        self.assertIn(old, TESTS)
        self.write(TESTS_PATH, TESTS.replace(old, new))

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

    # The tests that make the pictures

    NO_TEST = "call: rtl.low.b: no test makes its pictures"
    RTL_CALL = 'try snapshot("rtl.low.b", .single(rtl: true, contrast: false))'

    def test_a_recorded_state_needs_a_test(self):
        self.change_tests(self.RTL_CALL, "_ =")
        self.assertViolations(self.NO_TEST)
        self.assertViolations(self.NO_TEST, allow_missing=True)

    def test_a_state_without_pictures_needs_no_test_yet(self):
        self.drop("rtl.low.b/so-light-default.png")
        self.change_tests(self.RTL_CALL, "_ =")
        self.assertViolations(allow_missing=True)

    def test_a_call_without_pictures_is_an_error_unless_missing_is_allowed(self):
        self.drop("rtl.low.b/so-light-default.png")
        self.assertViolations(
            "missing: SnapshotTests/References/rtl.low.b/so-light-default.png")
        self.assertViolations(allow_missing=True)

    def test_a_call_in_a_comment_does_not_count(self):
        for before, after in (("// ", ""), ("/* /* old */ ", " */ _ ="), ("/// ", "")):
            with self.subTest(before):
                self.change_tests(self.RTL_CALL + " { _ in LowView() }",
                                  f"{before}{self.RTL_CALL} {{ _ in LowView() }}{after}")
                self.assertViolations(self.NO_TEST)

    def test_a_call_in_a_string_does_not_count(self):
        call = self.RTL_CALL.replace('"', '\\"')
        for text in (f'"{call}"', f'"""\n    {self.RTL_CALL}\n    """', f'#"{self.RTL_CALL}"#'):
            with self.subTest(text):
                self.change_tests(self.RTL_CALL + " { _ in LowView() }", f"let text = {text}")
                self.assertViolations(self.NO_TEST)

    def test_text_before_a_call_does_not_hide_it(self):
        for line in ('let url = "http://127.0.0.1" // a "quote',
                     'let text = "a \\(name("}")) // \\" {"', 'let raw = #"a " { \\ "#',
                     'let text = """\n      { " }}\n      """', "/* { \" /* } */ */"):
            with self.subTest(line):
                self.change_tests(self.RTL_CALL, f"{line}\n    {self.RTL_CALL}")
                self.assertViolations()

    def test_a_disabled_test_counts_as_missing(self):
        note = " (not counted: SnapshotTests/ScreenSnapshots.swift:{})"
        header = "@Test func rtlLowB() throws {"
        for old, new, line in (
                (header, header.replace("@Test", '@Test(.disabled("later"))'), 14),
                (header, header.replace("@Test", "@Test(.enabled(if: isReady))"), 14),
                (header, header.replace("@Test ", ""), 14),
                ("@MainActor\n", "@MainActor @Suite(.disabled())\n", 14),
                ("  " + header, f"  #if OLD\n  {header}", 15),
                (self.RTL_CALL, f"if isReady {{ {self.RTL_CALL} {{ _ in }} }}\n    _ =", 14),
                (self.RTL_CALL, f"withKnownIssue {{ {self.RTL_CALL} }}\n    _ =", 14)):
            with self.subTest(new):
                self.change_tests(old, new)
                expected = self.NO_TEST + note.format(line)
                self.assertIn(expected, snapshots.check(self.root, True))

    def test_code_after_endif_counts(self):
        self.change_tests("@MainActor\n", "#if DEBUG\nlet isReady = true\n#endif\n@MainActor\n")
        self.assertViolations()

    def test_two_tests_for_one_state(self):
        self.write("SnapshotTests/More/Copy.swift", TESTS.replace("promise", "result.found", 0))
        self.assertViolations(*[
            f"call: {name}: 2 tests make its pictures "
            f"(SnapshotTests/More/Copy.swift:{line}, SnapshotTests/ScreenSnapshots.swift:{line})"
            for name, line in (("promise", 6), ("result.found", 10), ("rtl.low.b", 14))])

    def test_the_tier_of_the_row(self):
        where = "call: SnapshotTests/ScreenSnapshots.swift"
        for old, new, violation in (
                ('"promise", .matrix', '"promise", .somali',
                 f"{where}:6: promise has .somali, its row needs .matrix"),
                ("rtl: true, contrast: false", "rtl: false, contrast: false",
                 f"{where}:14: rtl.low.b has .single(rtl: false, contrast: false), "
                 "its row needs .single(rtl: true, contrast: false)"),
                ("rtl: true, contrast: false", "rtl: false, contrast: true",
                 f"{where}:14: rtl.low.b has .single(rtl: false, contrast: true), "
                 "its row needs .single(rtl: true, contrast: false)"),
                ("rtl: true, contrast: false", "rtl: true, contrast: true",
                 f"{where}:14: rtl.low.b has .single(rtl: true, contrast: true), "
                 "its row needs .single(rtl: true, contrast: false)")):
            with self.subTest(new):
                self.change_tests(old, new)
                self.assertViolations(violation)
                self.assertViolations(violation, allow_missing=True)

    def test_a_contrast_state(self):
        self.change("| `rtl.low.b` |", "| `contrast.low.b` |")
        self.drop("rtl.low.b/so-light-default.png")
        (self.root / "SnapshotTests/References/rtl.low.b").rmdir()
        self.picture("contrast.low.b/so-light-default.png")
        self.change_tests('"rtl.low.b", .single(rtl: true, contrast: false)',
                          '"contrast.low.b", .single(rtl: false, contrast: true)')
        self.assertViolations()
        self.change_tests('"rtl.low.b"', '"contrast.low.b"')
        self.assertViolations(
            "call: SnapshotTests/ScreenSnapshots.swift:14: contrast.low.b has "
            ".single(rtl: true, contrast: false), its row needs "
            ".single(rtl: false, contrast: true)")

    def test_a_call_over_several_lines(self):
        self.change_tests('snapshot("rtl.low.b", .single(rtl: true, contrast: false))',
                          'snapshot(\n      "rtl.low.b",\n      Tier.single(\n        rtl: true, '
                          'contrast: false\n      ), in: references\n    )')
        self.assertViolations()

    def test_the_id_must_be_a_plain_string(self):
        for text in ("id", '"rtl.\\(name)"', '#"rtl.low.b"#', '"rtl." + name'):
            with self.subTest(text):
                self.change_tests('"rtl.low.b"', text)
                self.assertViolations(
                    self.NO_TEST,
                    "call: SnapshotTests/ScreenSnapshots.swift:14: the id is not a plain string")

    def test_the_tier_must_be_written_out(self):
        for text in ("tier", ".single(rtl: isMirrored, contrast: false)", ".single(rtl: true)"):
            with self.subTest(text):
                self.change_tests(".single(rtl: true, contrast: false)", text)
                self.assertViolations(
                    self.NO_TEST, "call: SnapshotTests/ScreenSnapshots.swift:14: "
                    "the tier of rtl.low.b is not written out")

    def test_a_call_with_an_unknown_id(self):
        self.change_tests('snapshot("promise", .matrix) { _ in PromiseView() }',
                          'snapshot("promise", .matrix) { _ in PromiseView() }\n'
                          '    try snapshot("promis", .matrix) { _ in PromiseView() }')
        self.assertViolations(
            "call: SnapshotTests/ScreenSnapshots.swift:7: 'promis' is not in the table",
            allow_missing=True)

    def test_the_helpers_own_tests_are_left_out(self):
        self.write("SnapshotTests/HelperTests.swift",
                   'try snapshot("test.state", tier) { _ in }\n'
                   "@MainActor func snapshot(_ id: String, _ tier: Tier) {}\n"
                   "view.snapshot(id)\n")
        self.assertViolations()

    def test_a_row_cannot_use_the_helpers_ids(self):
        self.change("| `rtl.low.b` | — | 1 |",
                    "| `rtl.low.b` | — | 1 |\n| `test.state` | — | S |")
        self.assertViolations("coverage: test.state: 'test.' is for the helper's own tests",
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

    def test_a_row_with_a_missing_cell(self):
        for old, new, violation in (
                ("| `rtl.low.b` | — | 1 |", "| `rtl.low.b` | — | 1 |\n| `low.a` | — |",
                 "coverage: '| `low.a` | — |' has no Tier"),
                ("| `rtl.low.b` | — | 1 |", "| `rtl.low.b` | — | 1 |\n| `low.a` | | S |",
                 "coverage: '| `low.a` |  | S |' has no Figma"),
                ("| 21:264 | 04 Scanner |", "| 21:264 | 04 Scanner |\n| 24:821 |",
                 "coverage: '| 24:821 |' has no Name"),
                ("| 21:264 | Apple's own screen. |",
                 "| 21:264 | Apple's own screen. |\n| 24:821 |",
                 "coverage: '| 24:821 |' has no Reason")):
            with self.subTest(new):
                self.change(old, new)
                self.assertViolations(violation)

    def test_a_frame_listed_twice(self):
        self.change("| 21:264 | 04 Scanner |",
                    "| 21:264 | 04 Scanner |\n| 19:183 | 02 Privacy Promise |")
        self.assertViolations("coverage: 19:183: listed twice under '## Figma frames'")
        self.change("| 21:264 | Apple's own screen. |",
                    "| 21:264 | Apple's own screen. |\n| 21:264 | Again. |")
        self.assertViolations(
            "coverage: 21:264: listed twice under '## Frames without a picture'")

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

    def test_code_map_row_with_a_missing_cell(self):
        self.write("design/code-map.md", CODE_MAP + "| Card | 13:70 |\n")
        self.write("App/PrimaryButton.swift", "")
        self.assertViolations("code map: Card: no Swift file")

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
    def test_ci_accepts_no_state_without_pictures(self):
        ci = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        self.assertIn("tools/check_snapshots.py", ci)
        self.assertNotIn("--allow-missing", ci)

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
