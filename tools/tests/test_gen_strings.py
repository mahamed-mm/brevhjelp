import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import gen_strings as gs  # noqa: E402

HEADER = "| key | EN | NB | SO (draft) | status |\n|---|---|---|---|---|\n"


def catalog(rows):
    parsed, _skipped = gs.parse_markdown(HEADER + rows)
    return gs.build_catalog(parsed)


def unit(entry, lang):
    return entry["localizations"][lang]["stringUnit"]


class GenStringsTests(unittest.TestCase):
    def test_basic_row(self):
        cat = catalog("| `lang.continue` | Continue | Fortsett | Sii wad | proposed |\n")
        self.assertEqual(cat["sourceLanguage"], "en")
        self.assertEqual(cat["version"], "1.0")
        e = cat["strings"]["lang.continue"]
        self.assertEqual(unit(e, "en"), {"state": "translated", "value": "Continue"})
        self.assertEqual(unit(e, "nb"), {"state": "translated", "value": "Fortsett"})
        self.assertEqual(unit(e, "so")["value"], "Sii wad")

    def test_placeholder_to_format_with_comment(self):
        cat = catalog(
            "| `low.from` | From {sender}. | Fra {sender}. "
            "| Waxaa soo diray {sender}. | proposed |\n")
        e = cat["strings"]["low.from"]
        self.assertEqual(unit(e, "so")["value"], "Waxaa soo diray %@.")
        self.assertEqual(unit(e, "en")["value"], "From %@.")
        self.assertIn("sender", e["comment"])

    def test_somali_needs_review(self):
        cat = catalog("| `lang.continue` | Continue | Fortsett | Sii wad | proposed |\n")
        e = cat["strings"]["lang.continue"]
        self.assertEqual(unit(e, "so")["state"], "needs_review")
        self.assertEqual(unit(e, "en")["state"], "translated")
        self.assertEqual(unit(e, "nb")["state"], "translated")

    def test_retired_row_skipped(self):
        cat = catalog(
            "| `processing.error.server` | (retired) | (utgått) | (la joojiyay) "
            "| retired · split into x. Do not use |\n"
            "| `lang.continue` | Continue | Fortsett | Sii wad | proposed |\n")
        self.assertNotIn("processing.error.server", cat["strings"])
        self.assertIn("lang.continue", cat["strings"])

    def test_plural_rows_become_variations(self):
        cat = catalog(
            "| `redact.count.some` (one) | We removed {n} ID number. "
            "| Vi fjernet {n} ID-nummer. | Waxaan saarnay {n} lambar aqoonsi. | proposed |\n"
            "| `redact.count.some` (other) | We removed {n} ID numbers. "
            "| Vi fjernet {n} ID-nummer. | Waxaan saarnay {n} lambar aqoonsi. | proposed |\n")
        self.assertEqual(list(cat["strings"]), ["redact.count.some"])
        e = cat["strings"]["redact.count.some"]
        for lang in ("en", "nb", "so"):
            plural = e["localizations"][lang]["variations"]["plural"]
            self.assertEqual(set(plural), {"one", "other"})
        en = e["localizations"]["en"]["variations"]["plural"]
        self.assertEqual(en["one"]["stringUnit"]["value"], "We removed %lld ID number.")
        self.assertEqual(en["other"]["stringUnit"]["value"], "We removed %lld ID numbers.")
        so = e["localizations"]["so"]["variations"]["plural"]
        self.assertEqual(so["one"]["stringUnit"]["state"], "needs_review")
        self.assertEqual(so["other"]["stringUnit"]["state"], "needs_review")

    def test_escaped_pipe_stays_in_cell(self):
        cat = catalog("| `x.pipe` | a \\| b | c \\| d | e \\| f | proposed |\n")
        e = cat["strings"]["x.pipe"]
        self.assertEqual(unit(e, "en")["value"], "a | b")
        self.assertEqual(unit(e, "so")["value"], "e | f")

    def test_other_tables_and_section_rows_skipped(self):
        text = (HEADER + "| **2.1 Section** | | | | |\n"
                "| `a.b` | A | B | C | proposed |\n\n"
                "| example | EN | NB | SO (draft) | status |\n|---|---|---|---|---|\n"
                "| `example.x` | X | Y | Z | proposed |\n")
        rows, skipped = gs.parse_markdown(text)
        self.assertEqual([r.key for r in rows], ["a.b"])
        self.assertEqual(len(skipped), 1)  # the section row

    def test_multiple_placeholders_use_positional_specifiers(self):
        cat = catalog(
            "| `m.two` | {a} of {b} | {b} av {a} | {a} ee {b} | proposed |\n")
        e = cat["strings"]["m.two"]
        self.assertEqual(unit(e, "en")["value"], "%1$@ of %2$@")
        self.assertEqual(unit(e, "nb")["value"], "%2$@ av %1$@")

    def test_check_detects_drift(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            src = root / "design/mockups/strings.md"
            src.parent.mkdir(parents=True)
            src.write_text(HEADER + "| `a.b` | A | B | C | proposed |\n", encoding="utf-8")
            self.assertEqual(gs.main([], root=root), 0)
            self.assertEqual(gs.main(["--check"], root=root), 0)
            out = root / "App/Resources/Localizable.xcstrings"
            self.assertEqual(json.loads(out.read_text(encoding="utf-8"))["version"], "1.0")
            out.write_text(out.read_text(encoding="utf-8") + " ", encoding="utf-8")
            self.assertEqual(gs.main(["--check"], root=root), 1)
            src.write_text(HEADER + "| `a.b` | A2 | B | C | proposed |\n", encoding="utf-8")
            gs.main([], root=root)
            self.assertEqual(gs.main(["--check"], root=root), 0)
            src.write_text(HEADER + "| `a.b` | A3 | B | C | proposed |\n", encoding="utf-8")
            self.assertEqual(gs.main(["--check"], root=root), 1)

    def test_output_is_deterministic_and_sorted(self):
        rows = ("| `z.last` | Z | Z | Z | proposed |\n"
                "| `a.first` | A | A | A | proposed |\n")
        a = gs.render(catalog(rows))
        b = gs.render(catalog(rows))
        self.assertEqual(a, b)
        self.assertLess(a.index("a.first"), a.index("z.last"))


if __name__ == "__main__":
    unittest.main()
