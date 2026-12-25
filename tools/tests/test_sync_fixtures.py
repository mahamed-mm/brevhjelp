import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "sync_fixtures.py"
sys.path.insert(0, str(SCRIPT.parent))
import sync_fixtures  # noqa: E402

TESTS = "DocumentCore/Tests"
LETTER = "L01-nav-vedtak.md"
ALLOWLIST = "proxy/brevhjelp_proxy/contract/allowlist.json"
# source -> copy, as the message names it
COPIES = {
    f"evals/letters/{LETTER}": f"TestMaterial/Letters/{LETTER}",
    ALLOWLIST: "LetterSchemaTests/Contract/allowlist.json",
    **{f"evals/{name}": f"LetterSchemaTests/Vectors/{name}" for name in sync_fixtures.VECTORS},
}


class SyncFixturesTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for source in COPIES:
            self.write(source, f"of {source}\n")

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def run_script(self, *flags):
        run = subprocess.run([sys.executable, str(SCRIPT), "--root", str(self.root), *flags],
                             capture_output=True, text=True)
        self.assertEqual(run.stderr, "")
        return run.returncode, run.stdout

    @staticmethod
    def label(copy):
        return "/".join(copy.split("/")[-2:])

    def test_copies_every_file_byte_for_byte(self):
        self.assertEqual(self.run_script(), (0, "fixtures in sync (8 files)\n"))
        for source, copy in COPIES.items():
            self.assertEqual((self.root / TESTS / copy).read_bytes(),
                             (self.root / source).read_bytes(), copy)
        self.assertEqual(self.run_script("--check"), (0, "fixtures in sync (8 files)\n"))

    def test_check_finds_every_missing_copy_and_writes_nothing(self):
        code, out = self.run_script("--check")
        self.assertEqual(code, 1)
        for copy in COPIES.values():
            self.assertIn(f"missing: {self.label(copy)}\n", out)
        self.assertFalse((self.root / TESTS).exists())

    def test_check_finds_every_changed_copy(self):
        for source, copy in COPIES.items():
            with self.subTest(copy):
                self.run_script()
                self.write(source, "changed\n")
                code, out = self.run_script("--check")
                self.assertEqual((code, out.count("differs: ")), (1, 1))
                self.assertIn(f"differs: {self.label(copy)}\n", out)

    def test_a_copy_without_a_source_fails_and_is_not_removed(self):
        self.run_script()
        for copy in {copy.rsplit("/", 1)[0] for copy in COPIES.values()}:
            stale = f"{TESTS}/{copy}/old.txt"
            self.write(stale, "x")
            for flags in ([], ["--check"]):
                code, out = self.run_script(*flags)
                self.assertEqual(code, 1)
                self.assertIn(f"stale: {self.label(stale)}\n", out)
            self.assertTrue((self.root / stale).is_file())
            (self.root / stale).unlink()

    def test_a_missing_source_fails(self):
        self.run_script()
        for source in [ALLOWLIST, "evals/" + sync_fixtures.VECTORS[0]]:
            (self.root / source).unlink()
            for flags in ([], ["--check"]):
                code, out = self.run_script(*flags)
                self.assertEqual(code, 1)
                self.assertIn(f"source missing: {Path(source).name}\n", out)
            self.write(source, f"of {source}\n")

    def test_the_repository_has_all_twenty_letters(self):
        folder = SCRIPT.parent.parent / TESTS / "TestMaterial/Letters"
        self.assertEqual(sorted(path.name[:3] for path in folder.glob("L*.md")),
                         [f"L{n:02d}" for n in range(1, 21)])


if __name__ == "__main__":
    unittest.main()
