import json
import plistlib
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


PRIMER = "| `primer.sentence` | Camera | Kamera | Kamarad | proposed |\n"


# a row for every never-shown key: a list entry without its row is an error
NEVER = "".join(f"| `{key}` | X | X | X | proposed |\n" for key in getattr(gs, "NOT_RENDERED", {}))


def keys(rows):
    parsed, _skipped = gs.parse_markdown(HEADER + rows + NEVER)
    return gs.render_keys(parsed)


def write_plists(root, debug, release=None):
    (root / "Config").mkdir(exist_ok=True)
    for name, value in (("Debug", debug), ("Release", debug if release is None else release)):
        info = {} if value is False else {"NSCameraUsageDescription": value}
        (root / f"Config/App-{name}.plist").write_bytes(plistlib.dumps(info))


def project(directory, rows):
    root = Path(directory)
    (root / "design/mockups").mkdir(parents=True)
    (root / "design/mockups/strings.md").write_text(HEADER + rows + NEVER, encoding="utf-8")
    write_plists(root, "Camera")
    return root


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
        self.assertEqual([k for _, k, _ in skipped], ["heading"])

    def test_multiple_placeholders_use_positional_specifiers(self):
        cat = catalog(
            "| `m.two` | {a} of {b} | {b} av {a} | {a} ee {b} | proposed |\n")
        e = cat["strings"]["m.two"]
        self.assertEqual(unit(e, "en")["value"], "%1$@ of %2$@")
        self.assertEqual(unit(e, "nb")["value"], "%2$@ av %1$@")

    def test_shorthand_keys_expand(self):
        cat = catalog(
            "| `result.lang.so` / `.nb` / `.en` | Soomaali / Norsk / English "
            "| Soomaali / Norsk / English | Soomaali / Norsk / English | proposed |\n"
            "| `picker.nav` / `.skatt` / `.udi` / `.helfo` | NAV / Skatteetaten / UDI / Helfo "
            "| NAV / Skatteetaten / UDI / Helfo | NAV / Skatteetaten / UDI / Helfo | proposed |\n")
        self.assertEqual(
            sorted(cat["strings"]),
            ["picker.helfo", "picker.nav", "picker.skatt", "picker.udi",
             "result.lang.en", "result.lang.nb", "result.lang.so"])
        for lang in ("en", "nb", "so"):
            self.assertEqual(unit(cat["strings"]["result.lang.nb"], lang)["value"], "Norsk")
            self.assertEqual(unit(cat["strings"]["result.lang.en"], lang)["value"], "English")
            self.assertEqual(unit(cat["strings"]["picker.skatt"], lang)["value"], "Skatteetaten")
            self.assertEqual(unit(cat["strings"]["picker.helfo"], lang)["value"], "Helfo")

    def test_shorthand_count_mismatch_is_error(self):
        with self.assertRaisesRegex(ValueError, "line 3"):
            gs.parse_markdown(HEADER + "| `a.b` / `.c` | X / Y | X | X / Y | proposed |\n")

    def test_unparseable_key_row_is_error(self):
        with self.assertRaisesRegex(ValueError, "line 3"):
            gs.parse_markdown(HEADER + "| not a key | A | B | C | proposed |\n")

    def test_heading_row_skipped(self):
        rows, skipped = gs.parse_markdown(HEADER + "| **2.1 Language** | | | | |\n")
        self.assertEqual(rows, [])
        self.assertEqual([k for _, k, _ in skipped], ["heading"])

    def test_code_span_with_raw_pipe(self):
        cat = catalog("| `x.code` | use `a|b` here | `a|b` | c | proposed |\n")
        e = cat["strings"]["x.code"]
        self.assertEqual(unit(e, "en")["value"], "use `a|b` here")
        self.assertEqual(unit(e, "nb")["value"], "`a|b`")

    def test_retired_only_at_status_start(self):
        cat = catalog(
            "| `a.keep` | A | B | C | proposed · replaces a retired key |\n"
            "| `a.gone` | A | B | C | Retired · do not use |\n")
        self.assertIn("a.keep", cat["strings"])
        self.assertNotIn("a.gone", cat["strings"])

    def test_placeholder_comment_order(self):
        cat = catalog("| `p.two` | {n} of {total} | {n} av {total} | {n} ee {total} | proposed |\n")
        self.assertEqual(cat["strings"]["p.two"]["comment"],
                         "Placeholders: %1$@=n, %2$@=total")

    def test_check_detects_drift(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            src = root / "design/mockups/strings.md"
            src.parent.mkdir(parents=True)
            src.write_text(HEADER + NEVER + PRIMER + "| `a.b` | A | B | C | proposed |\n", encoding="utf-8")
            write_plists(root, "Camera")
            self.assertEqual(gs.main([], root=root), 0)
            self.assertEqual(gs.main(["--check"], root=root), 0)
            out = root / "App/Resources/Localizable.xcstrings"
            self.assertEqual(json.loads(out.read_text(encoding="utf-8"))["version"], "1.0")
            out.write_text(out.read_text(encoding="utf-8") + " ", encoding="utf-8")
            self.assertEqual(gs.main(["--check"], root=root), 1)
            src.write_text(HEADER + NEVER + PRIMER + "| `a.b` | A2 | B | C | proposed |\n", encoding="utf-8")
            gs.main([], root=root)
            self.assertEqual(gs.main(["--check"], root=root), 0)
            src.write_text(HEADER + NEVER + PRIMER + "| `a.b` | A3 | B | C | proposed |\n", encoding="utf-8")
            self.assertEqual(gs.main(["--check"], root=root), 1)

    def test_output_is_deterministic_and_sorted(self):
        rows = ("| `z.last` | Z | Z | Z | proposed |\n"
                "| `a.first` | A | A | A | proposed |\n")
        a = gs.render(catalog(rows))
        b = gs.render(catalog(rows))
        self.assertEqual(a, b)
        self.assertLess(a.index("a.first"), a.index("z.last"))

    def test_duplicate_key_is_error(self):
        row = "| `a.b` | A | B | C | proposed |\n"
        with self.assertRaisesRegex(ValueError, "line 4.*duplicate.*a\\.b"):
            gs.parse_markdown(HEADER + row + row)
        # also across two tables, as a plural form, and as plural plus plain
        with self.assertRaisesRegex(ValueError, "duplicate"):
            gs.parse_markdown(HEADER + row + "\n" + HEADER + row)
        one = "| `c.d` (one) | A | B | C | proposed |\n"
        other = "| `c.d` (other) | A | B | C | proposed |\n"
        with self.assertRaisesRegex(ValueError, "duplicate"):
            gs.parse_markdown(HEADER + one + other + one)
        with self.assertRaisesRegex(ValueError, "duplicate"):
            gs.parse_markdown(HEADER + one + other + "| `c.d` | A | B | C | proposed |\n")

    def test_retired_row_does_not_count_as_duplicate(self):
        cat = catalog("| `a.b` | A | B | C | retired |\n| `a.b` | A | B | C | proposed |\n")
        self.assertIn("a.b", cat["strings"])

    def test_placeholder_differing_between_languages_is_error(self):
        for cells in ("{n} | {n} | {m}", "{n} | x | {n}", "x | {n} | x"):
            with self.subTest(cells=cells), self.assertRaisesRegex(
                    ValueError, "line 3.*placeholder.*a\\.b"):
                gs.parse_markdown(HEADER + f"| `a.b` | {cells} | proposed |\n")

    def test_plural_with_one_form_is_error(self):
        for form in ("one", "other"):
            with self.subTest(form=form), self.assertRaisesRegex(
                    ValueError, "line 3.*plural.*a\\.b"):
                gs.parse_markdown(HEADER + f"| `a.b` ({form}) | A | B | C | proposed |\n")

    def test_swift_keys(self):
        swift = keys(
            "| `redact.count.some` (one) | {n} | {n} | {n} | proposed |\n"
            + "| `redact.count.some` (other) | {n} | {n} | {n} | proposed |\n"
            + "| `low.subline.a_unknown` | A | B | C | proposed |\n"
            + "| `m.two` | {a} {b} | {b} {a} | {a} {b} | proposed |\n")
        self.assertTrue(swift.startswith("// Generated by tools/gen_strings.py"))
        self.assertIn('case redactCountSome = "redact.count.some"', swift)
        self.assertIn('case lowSublineAUnknown = "low.subline.a_unknown"', swift)
        # what each key takes: a number only for a plural's {n}
        self.assertIn("case .redactCountSome: [.number]", swift)
        self.assertIn("case .mTwo: [.text, .text]", swift)
        self.assertNotIn("case .lowSublineAUnknown:", swift)

    def test_swift_case_collision_is_error(self):
        with self.assertRaisesRegex(ValueError, "aBC"):
            keys("| `a.b_c` | A | B | C | proposed |\n| `a.b.c` | A | B | C | proposed |\n")

    def test_reserved_swift_case_name_is_error(self):
        for key in ("default", "case", "self", "init", "arguments", "raw_value", "all.cases"):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, gs.swift_case(key)):
                keys(f"| `{key}` | A | B | C | proposed |\n")

    def test_never_shown_keys_have_no_case_but_stay_in_the_catalog(self):
        self.assertEqual(sorted(gs.NOT_RENDERED), [
            "about.body", "deadline.period_label", "lang.a11y.selected", "primer.not_now",
            "processing.error.offline", "processing.error.offline_body",
            "processing.error.offline_title", "redact.sensitive_note", "scanner.blur_banner",
            "scanner.blur_banner_short", "system.ios_allow_word", "system.scanner_cancel"])
        _rows, _skipped, files = gs.generate(gs.ROOT)
        catalog_keys = json.loads(files[gs.OUTPUT])["strings"]
        for key, reason in gs.NOT_RENDERED.items():
            with self.subTest(key=key):
                self.assertTrue(reason)
                self.assertNotIn(f'"{key}"', files[gs.KEYS])
                self.assertIn(key, catalog_keys)

    def test_stale_never_shown_entry_is_error(self):
        for stale in ("", "| `about.body` | A | B | C | retired |\n"):
            without = NEVER.replace("| `about.body` | X | X | X | proposed |\n", stale)
            self.assertNotEqual(without, NEVER)
            rows, _ = gs.parse_markdown(HEADER + without)
            with self.subTest(stale=stale), self.assertRaisesRegex(ValueError, "about\\.body"):
                gs.render_keys(rows)

    def test_info_plist_catalog_holds_camera_sentence(self):
        with tempfile.TemporaryDirectory() as d:
            root = project(d, PRIMER)
            self.assertEqual(gs.main([], root=root), 0)
            out = json.loads(
                (root / "App/Resources/InfoPlist.xcstrings").read_text(encoding="utf-8"))
            self.assertEqual(sorted(out["strings"]),
                             ["CFBundleName", "NSCameraUsageDescription"])
            entry = out["strings"]["NSCameraUsageDescription"]
            self.assertIn("Generated by tools/gen_strings.py", entry["comment"])
            self.assertEqual(unit(entry, "en"), {"state": "translated", "value": "Camera"})
            self.assertEqual(unit(entry, "nb"), {"state": "translated", "value": "Kamera"})
            self.assertEqual(unit(entry, "so"), {"state": "needs_review", "value": "Kamarad"})

    def test_every_entry_is_marked_as_written_by_hand(self):
        # without this Xcode marks the entry stale: no source code names a key literally
        _rows, _skipped, files = gs.generate(gs.ROOT)
        for rel in (gs.OUTPUT, gs.INFO_PLIST):
            for key, entry in json.loads(files[rel])["strings"].items():
                if key == "CFBundleName":  # not a text: its own test
                    continue
                with self.subTest(file=str(rel), key=key):
                    self.assertEqual(entry.get("extractionState"), "manual")

    def test_bundle_name_is_not_a_text_to_translate(self):
        # Xcode adds CFBundleName itself unless the catalog already has it, in this form. A
        # "manual" entry would compile a CFBundleName into InfoPlist.strings.
        _rows, _skipped, files = gs.generate(gs.ROOT)
        entry = json.loads(files[gs.INFO_PLIST])["strings"]["CFBundleName"]
        self.assertIs(entry["shouldTranslate"], False)
        self.assertEqual(entry["extractionState"], "extracted_with_value")
        # the source name only, never a translation of it
        self.assertEqual(entry["localizations"],
                         {"en": {"stringUnit": {"state": "new", "value": "Brevhjelp"}}})
        self.assertRegex((gs.ROOT / "project.yml").read_text(encoding="utf-8"),
                         r"(?m)^  Brevhjelp:\n    type: application$")

    def test_check_covers_every_generated_file(self):
        for rel in (gs.OUTPUT, gs.INFO_PLIST, gs.KEYS):
            with self.subTest(file=str(rel)), tempfile.TemporaryDirectory() as d:
                root = project(d, PRIMER)
                self.assertEqual(gs.main([], root=root), 0)
                self.assertEqual(gs.main(["--check"], root=root), 0)
                (root / rel).write_text(
                    (root / rel).read_text(encoding="utf-8") + " ", encoding="utf-8")
                self.assertEqual(gs.main(["--check"], root=root), 1)

    def test_check_fails_when_a_plist_base_value_differs_from_english(self):
        for debug, release in (("Other", "Camera"), ("Camera", "Other"), ("Camera", False)):
            with self.subTest(debug=debug, release=release), \
                    tempfile.TemporaryDirectory() as d:
                root = project(d, PRIMER)
                self.assertEqual(gs.main([], root=root), 0)
                write_plists(root, debug, release)
                self.assertEqual(gs.main(["--check"], root=root), 1)

    def test_rule_breaking_table_stops_the_run_without_writing(self):
        with tempfile.TemporaryDirectory() as d:
            root = project(d, PRIMER + "| `a.b` | {n} | {n} | x | proposed |\n")
            self.assertEqual(gs.main([], root=root), 2)
            self.assertFalse((root / gs.OUTPUT).exists())


if __name__ == "__main__":
    unittest.main()
