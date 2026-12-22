import contextlib
import io
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import gen_tokens as gt  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DOC = (ROOT / gt.SOURCE).read_text(encoding="utf-8")


def luminance(hex6):
    channels = [int(hex6[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    r, g, b = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    high, low = sorted([luminance(a), luminance(b)], reverse=True)
    return (high + 0.05) / (low + 0.05)


def ledger():
    """(appearance, foreground, background, expected, needs) per pair of design-system 2.5."""
    section = DOC.split("### 2.5 Contrast ledger")[1].split("### 2.6")[0]
    appearance, rows = None, []
    for line in section.splitlines():
        if line.startswith(("Light appearance", "Dark appearance")):
            appearance = line.split()[0].lower()
        if not line.startswith("| `"):
            continue
        fg_cell, bg_cell, expected_cell, needs = [c.strip() for c in line.strip("|").split("|")]
        foreground = re.findall(r"`([a-z-]+)`", fg_cell)[0]
        # The banner's nested quote rule keeps the light value in both appearances: in the
        # dark ledger it is its own token.
        if "light value" in fg_cell:
            foreground = "deadline-quote-rule"
        backgrounds = re.findall(r"`([a-z-]+)`", bg_cell)
        ratios = [float(x) for x in expected_cell.split("/")]
        assert len(backgrounds) == len(ratios), line
        # "exempt, met anyway" rows are held to the text threshold.
        needed = float(needs) if needs[0].isdigit() else 4.5
        rows += [(appearance, foreground, bg, e, needed) for bg, e in zip(backgrounds, ratios)]
    return rows


class TableTests(unittest.TestCase):
    def test_38_tokens(self):
        tokens = gt.parse_tokens(DOC)
        section = DOC.split("### 2.4 Token table")[1].split("### 2.5")[0]
        table = re.findall(r"^\| `([a-z-]+)` \|", section, re.M)
        self.assertEqual(len(table), 37)
        self.assertEqual([t.name for t in tokens], table + ["deadline-quote-rule"])
        self.assertEqual(len(tokens), 38)
        by_name = {t.name: t for t in tokens}
        derived = by_name["deadline-quote-rule"]
        self.assertEqual((derived.light, derived.dark),
                         (by_name["quote-rule"].light, by_name["quote-rule"].light))

    def test_derived_token_follows_the_quote_rule_row(self):
        changed = DOC.replace("| `quote-rule` | `#78716A` |", "| `quote-rule` | `#123456` |")
        by_name = {t.name: t for t in gt.parse_tokens(changed)}
        self.assertEqual(by_name["deadline-quote-rule"].light, gt.Rgba("123456", 1.0))
        self.assertEqual(by_name["deadline-quote-rule"].dark, gt.Rgba("123456", 1.0))

    def test_scrim_alpha_is_0_60(self):
        scrim = {t.name: t for t in gt.parse_tokens(DOC)}["scrim"]
        self.assertEqual(scrim.light, gt.Rgba("1C1A17", 0.6))
        self.assertEqual(scrim.dark, gt.Rgba("1C1A17", 0.6))

    def test_high_contrast_maps_only_border_and_secondary_text(self):
        tokens = gt.parse_tokens(DOC)
        by_name = {t.name: t for t in tokens}
        swaps = {"border": "border-strong", "text-secondary": "text-primary"}
        for token in tokens:
            source = by_name[swaps.get(token.name, token.name)]
            self.assertEqual(gt.high_contrast(token, by_name), (source.light, source.dark),
                             token.name)

    def test_contrast_ledger(self):
        by_name = {t.name: t for t in gt.parse_tokens(DOC)}
        rows = ledger()
        self.assertEqual({r[0] for r in rows}, {"light", "dark"})
        self.assertGreater(len(rows), 60)
        for appearance, fg, bg, expected, needs in rows:
            with self.subTest(appearance=appearance, fg=fg, bg=bg):
                ratio = contrast(getattr(by_name[fg], appearance).hex,
                                 getattr(by_name[bg], appearance).hex)
                self.assertGreaterEqual(ratio, needs)
                self.assertLessEqual(abs(ratio - expected), 0.1)

    def test_unreadable_row_is_an_error(self):
        broken = DOC.replace("| `bg` | `#F8F6F3` |", "| `bg` | cream |")
        with self.assertRaises(ValueError):
            gt.parse_tokens(broken)

    def test_symbol_swift_names_every_symbol_of_5_2_and_no_other(self):
        section = DOC.split("### 5.2 Symbol table")[1].split("### 5.3")[0]
        table = set()
        fallbacks = {}
        for line in section.splitlines():
            if not line.startswith("| ") or line.startswith("| Concept"):
                continue
            cells = [c.strip() for c in line.strip("|").split("|")]
            table |= set(re.findall(r"`([a-z0-9.]+)`", cells[1]))
            if "**verify**" in cells[-1]:
                symbol = re.findall(r"`([a-z0-9.]+)`", cells[1])[0]
                fallbacks[symbol] = re.search(r"fallback `([a-z0-9.]+)`", cells[-1]).group(1)
        swift = (ROOT / "App/DesignSystem/Symbol.swift").read_text(encoding="utf-8")
        cases = re.findall(r'^  case \w+ = "([a-z0-9.]+)"$', swift, re.M)
        self.assertEqual(len(cases), len(set(cases)))
        self.assertEqual(set(cases), table)
        self.assertEqual(len(fallbacks), 5)
        in_swift = {
            re.search(r'case %s = "([a-z0-9.]+)"' % case, swift).group(1): name
            for case, name in re.findall(r'case \.(\w+): "([a-z0-9.]+)"', swift)}
        self.assertEqual(in_swift, fallbacks)


class OutputTests(unittest.TestCase):
    def root(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        (root / gt.SOURCE).parent.mkdir(parents=True)
        (root / gt.SOURCE).write_text(DOC, encoding="utf-8")
        return root

    def run_tool(self, root, *args):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = gt.main(list(args), root=root)
        return code, out.getvalue() + err.getvalue()

    def test_colour_set_has_four_appearances(self):
        root = self.root()
        self.assertEqual(self.run_tool(root)[0], 0)
        data = json.loads((root / gt.ASSETS / "border.colorset/Contents.json").read_text())
        seen = {}
        for entry in data["colors"]:
            key = tuple(sorted(a["value"] for a in entry.get("appearances", [])))
            c = entry["color"]["components"]
            seen[key] = c["red"][2:] + c["green"][2:] + c["blue"][2:]
        self.assertEqual(seen, {(): "D9D4CC", ("dark",): "3A363F",
                                ("high",): "78716A", ("dark", "high"): "8E8894"})

    def test_check_mode_passes_on_fresh_output(self):
        root = self.root()
        self.run_tool(root)
        self.assertEqual(self.run_tool(root, "--check")[0], 0)

    def test_check_mode_fails_on_stale_output(self):
        for stale in (gt.ASSETS / "bg.colorset/Contents.json", gt.SWIFT):
            with self.subTest(stale=str(stale)):
                root = self.root()
                self.run_tool(root)
                (root / stale).write_text("{}\n", encoding="utf-8")
                code, output = self.run_tool(root, "--check")
                self.assertEqual(code, 1)
                self.assertIn(str(stale), output)

    def test_check_mode_fails_on_a_colour_set_without_a_token(self):
        root = self.root()
        self.run_tool(root)
        extra = root / gt.ASSETS / "crimson.colorset"
        extra.mkdir()
        (extra / "Contents.json").write_text("{}\n", encoding="utf-8")
        code, output = self.run_tool(root, "--check")
        self.assertEqual(code, 1)
        self.assertIn("crimson.colorset", output)

    def test_repository_is_up_to_date(self):
        self.assertEqual(self.run_tool(ROOT, "--check")[0], 0)


if __name__ == "__main__":
    unittest.main()
