import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "sync_fixtures.py"
VECTORS = ("quote-normalisation-vectors.json", "quote-match-vectors.json")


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
        (self.root / "evals" / "letters" / "L01.md").write_text("letter one\n", encoding="utf-8")
        for name in VECTORS:
            (self.root / "evals" / name).write_text('[{"id": "x"}]\n', encoding="utf-8")
        self.vdest = self.root / "DocumentCore/Tests/LetterSchemaTests/Vectors"

    def test_copies_vector_files_byte_for_byte(self):
        result = run(self.root)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        for name in VECTORS:
            self.assertEqual(
                (self.vdest / name).read_bytes(), (self.root / "evals" / name).read_bytes())
        letters = self.root / "DocumentCore/Tests/LetterSchemaTests/Letters"
        self.assertTrue((letters / "L01.md").is_file())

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


if __name__ == "__main__":
    unittest.main()
