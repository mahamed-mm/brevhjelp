import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "sync_fixtures.py"
VECTORS = ("quote-normalisation-vectors.json", "quote-match-vectors.json")
L01 = "L01-nav-vedtak.md"
L01_TEXT = (
    "# L01\n\n## Letter text (as recognised)\n\nNAV\n\n"
    "## Expected output\n\n```json\n{\n  \"schema_version\": \"1.0\"\n}\n```\n\n"
    "## Notes for scorer\n\n```json\n{}\n```\n")
L01_JSON = '{\n  "schema_version": "1.0"\n}\n'
APP_LETTERS = ("AppTests/Letters", "AppUITests/Letters")


def run(root, *flags):
    return subprocess.run(
        [sys.executable, str(SCRIPT), "--root", str(root), *flags],
        capture_output=True, text=True)


class SyncFixturesTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        (self.root / "evals" / "letters").mkdir(parents=True)
        (self.root / "evals" / "letters" / L01).write_text(L01_TEXT, encoding="utf-8")
        for name in VECTORS:
            (self.root / "evals" / name).write_text('[{"id": "x"}]\n', encoding="utf-8")
        self.vdest = self.root / "DocumentCore/Tests/LetterSchemaTests/Vectors"
        self.pdest = self.root / "DocumentCore/Tests/PipelineTests/Fixtures"

    def test_copies_vector_files_byte_for_byte(self):
        result = run(self.root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        for name in VECTORS:
            self.assertEqual(
                (self.vdest / name).read_bytes(), (self.root / "evals" / name).read_bytes())
        letters = self.root / "DocumentCore/Tests/LetterSchemaTests/Letters"
        self.assertTrue((letters / L01).is_file())

    def test_check_passes_after_sync(self):
        run(self.root)
        self.assertEqual(run(self.root, "--check").returncode, 0)

    def test_check_fails_when_vectors_not_copied(self):
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn("missing: Vectors/quote-match-vectors.json", result.stdout)

    def test_check_fails_when_vector_source_changes(self):
        run(self.root)
        (self.root / "evals" / VECTORS[0]).write_text("[]\n", encoding="utf-8")
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"differs: Vectors/{VECTORS[0]}", result.stdout)

    def test_check_fails_on_stale_vector_copy(self):
        run(self.root)
        (self.vdest / "old.json").write_text("[]", encoding="utf-8")
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn("stale: Vectors/old.json", result.stdout)

    def test_check_does_not_write(self):
        run(self.root, "--check")
        self.assertFalse(self.vdest.exists())
        self.assertFalse(self.pdest.exists())

    def test_copies_l01_and_its_response_into_pipeline_tests(self):
        result = run(self.root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            (self.pdest / L01).read_bytes(),
            (self.root / "evals" / "letters" / L01).read_bytes())
        self.assertEqual((self.pdest / "L01-response.json").read_text(encoding="utf-8"), L01_JSON)

    def test_check_fails_when_pipeline_fixture_missing(self):
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"missing: PipelineTests/{L01}", result.stdout)
        self.assertIn("missing: PipelineTests/L01-response.json", result.stdout)

    def test_check_fails_when_l01_response_changes(self):
        run(self.root)
        changed = L01_TEXT.replace('"1.0"', '"2.0"')
        (self.root / "evals" / "letters" / L01).write_text(changed, encoding="utf-8")
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"differs: PipelineTests/{L01}", result.stdout)
        self.assertIn("differs: PipelineTests/L01-response.json", result.stdout)

    def test_check_fails_on_stale_pipeline_fixture(self):
        run(self.root)
        (self.pdest / "L02.md").write_text("x", encoding="utf-8")
        result = run(self.root, "--check")
        self.assertEqual(result.returncode, 1)
        self.assertIn("stale: PipelineTests/L02.md", result.stdout)

    def test_sync_fails_when_l01_has_no_json_block(self):
        (self.root / "evals" / "letters" / L01).write_text("# L01 without output\n", encoding="utf-8")
        result = run(self.root)
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"no expected-output JSON block: {L01}", result.stdout)

    def test_copies_letters_into_both_app_test_folders(self):
        run(self.root)
        for folder in APP_LETTERS:
            self.assertEqual(
                (self.root / folder / L01).read_bytes(),
                (self.root / "evals" / "letters" / L01).read_bytes(), folder)
        self.assertEqual(run(self.root, "--check").returncode, 0)

    def test_check_fails_when_an_app_letter_copy_is_missing_changed_or_stale(self):
        for folder in APP_LETTERS:
            with self.subTest(folder=folder):
                copy = self.root / folder / L01
                run(self.root)
                shutil.rmtree(self.root / folder)
                self.assertIn(f"missing: {folder}/{L01}", run(self.root, "--check").stdout)
                run(self.root)
                copy.write_text("changed", encoding="utf-8")
                stale = self.root / folder / "L99-old.md"
                stale.write_text("x", encoding="utf-8")
                result = run(self.root, "--check")
                self.assertEqual(result.returncode, 1)
                self.assertIn(f"differs: {folder}/{L01}", result.stdout)
                self.assertIn(f"stale: {folder}/L99-old.md", result.stdout)
                stale.unlink()


if __name__ == "__main__":
    unittest.main()
