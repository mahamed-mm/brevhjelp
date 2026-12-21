import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "sync_contract.py"
OUT = Path("proxy/brevhjelp_proxy/contract")

DOC = """# Pipeline

### 4.1 JSON Schema (draft 2020-12)

```json
{
  "type": "object",
  "additionalProperties": false
}
```

## 5. System prompt

````text
You explain letters.
Second line.
````

The user template:

````text
page_count: {page_count}
<<<LETTER_TEXT>>>
{text}
<<<END_LETTER_TEXT>>>
````

## 6. Allowlist

| Key (`domain`) | Canonical URL | Organisation | Permitted for `sender_key` | Main public phone | Notes |
|---|---|---|---|---|---|
| `nav.no` | `https://www.nav.no/` | NAV | `nav` | 55 55 33 33 (verify) | In picker |
| `helsenorge.no` | `https://www.helsenorge.no/` | Helsenorge | `helfo` | none | link only |
| `regjeringen.no` | `https://www.regjeringen.no/` | Regjeringen | none in MVP | none | Reserved |
| `kommune` | none | Any kommune | `kommune` | none | no link |

Rules:
"""
NORMALISE = "# normaliser\nVALUE = 1\n"


def run(root, *flags):
    return subprocess.run(
        [sys.executable, str(SCRIPT), "--root", str(root), *flags],
        capture_output=True, text=True)


class SyncContractTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        (self.root / "docs").mkdir()
        (self.root / "docs" / "ai-pipeline.md").write_text(DOC, encoding="utf-8")
        (self.root / "evals" / "tools").mkdir(parents=True)
        (self.root / "evals" / "tools" / "normalise.py").write_text(NORMALISE, encoding="utf-8")
        self.out = self.root / OUT

    def test_check_fails_before_generation(self):
        r = run(self.root, "--check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("missing", r.stdout)

    def test_generate_then_check_passes(self):
        self.assertEqual(run(self.root).returncode, 0)
        r = run(self.root, "--check")
        self.assertEqual(r.returncode, 0, r.stdout)

    def test_generated_contents(self):
        run(self.root)
        self.assertEqual(json.loads((self.out / "schema-1.0.json").read_text()),
                         {"type": "object", "additionalProperties": False})
        self.assertEqual((self.out / "system-prompt.txt").read_text(),
                         "You explain letters.\nSecond line.\n")
        self.assertEqual((self.out / "user-template.txt").read_text(),
                         "page_count: {page_count}\n<<<LETTER_TEXT>>>\n{text}\n<<<END_LETTER_TEXT>>>\n")
        self.assertEqual((self.out / "normalise.py").read_bytes(), NORMALISE.encode())
        self.assertEqual(json.loads((self.out / "allowlist.json").read_text()), {
            "nav.no": {"url": "https://www.nav.no/", "senders": ["nav"]},
            "helsenorge.no": {"url": "https://www.helsenorge.no/", "senders": ["helfo"]},
            "regjeringen.no": {"url": "https://www.regjeringen.no/", "senders": []},
            "kommune": {"url": None, "senders": ["kommune"]},
        })

    def test_check_fails_when_a_file_differs(self):
        run(self.root)
        with (self.out / "system-prompt.txt").open("a") as f:
            f.write("edited\n")
        r = run(self.root, "--check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("differs: system-prompt.txt", r.stdout)

    def test_check_fails_when_source_changes(self):
        run(self.root)
        doc = self.root / "docs" / "ai-pipeline.md"
        doc.write_text(DOC.replace("Second line.", "Changed line."), encoding="utf-8")
        r = run(self.root, "--check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("differs: system-prompt.txt", r.stdout)

    def test_check_changes_nothing(self):
        run(self.root, "--check")
        self.assertFalse(self.out.exists())

    def test_init_is_never_written_or_checked(self):
        self.out.mkdir(parents=True)
        init = self.out / "__init__.py"
        init.write_text("hand written\n")
        run(self.root)
        self.assertEqual(init.read_text(), "hand written\n")
        self.assertEqual(run(self.root, "--check").returncode, 0)
        init.unlink()
        self.assertEqual(run(self.root, "--check").returncode, 0)

    def test_missing_source_block_fails(self):
        (self.root / "docs" / "ai-pipeline.md").write_text("# nothing\n", encoding="utf-8")
        self.assertEqual(run(self.root).returncode, 1)
        self.assertEqual(run(self.root, "--check").returncode, 1)


if __name__ == "__main__":
    unittest.main()
