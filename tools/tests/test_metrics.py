"""App/DesignSystem/Metrics.swift against the figures design/design-system.md states."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOC = (ROOT / "design/design-system.md").read_text(encoding="utf-8")
CSS = (ROOT / "design/mockups/assets/components.css").read_text(encoding="utf-8")
SWIFT = (ROOT / "App/DesignSystem/Metrics.swift").read_text(encoding="utf-8")


def section(heading):
    return DOC.split(f"\n### {heading}")[1].split("\n##")[0]


def rows(heading):
    """First cell -> other cells of each table row."""
    table = {}
    for line in section(heading).splitlines():
        if line.startswith("| "):
            first, *rest = [c.strip() for c in line.strip("|").split("|")]
            table[first] = rest
    return table


def constants(enum):
    """Name -> value of one enum of Metrics.swift, following `= otherName`."""
    body = SWIFT.split(f"\nenum {enum} {{\n")[1].split("\n}\n")[0]
    values = {}
    for name, value in re.findall(r"static let (\w+)(?:: \w+)? = (.+)$", body, re.M):
        size = re.fullmatch(r"CGSize\(width: (\d+), height: (\d+)\)", value)
        if size:
            values[name] = (float(size[1]), float(size[2]))
        else:
            values[name] = values[value] if value in values else float(value)
    return values


class MetricsTests(unittest.TestCase):
    def test_space_scale_of_4_1(self):
        stated = {f"s{n}": float(v)
                  for n, v in re.findall(r"`space-(\d+)`\s+(\d+)", section("4.1 Grid and scale"))}
        self.assertEqual(len(stated), 9)
        space = constants("Space")
        self.assertEqual({k: v for k, v in space.items() if re.fullmatch(r"s\d+", k)}, stated)

    def test_layout_measures_of_4_1(self):
        table = rows("4.1 Grid and scale")
        space = constants("Space")
        for measure, name in (
                ("Screen margin (leading and trailing)", "screenMargin"),
                ("Top content inset below the navigation bar", "topInset"),
                ("Gap between content blocks", "blockGap"),
                ("Gap between cards in a list", "cardGap"), ("Card padding", "cardPadding"),
                ("Icon-to-text gap in rows", "iconText"),
                ("Gap between stacked buttons", "buttonGap")):
            with self.subTest(name=name):
                self.assertEqual(space[name], float(table[measure][0].split()[0]))

    def test_radii_of_4_2(self):
        stated = {family.split()[0].strip(","): float(cells[0])
                  for family, cells in rows("4.2 Radii").items() if cells[0].isdigit()}
        radius = constants("Radius")
        self.assertEqual(radius, {"card": stated["Cards"], "control": stated["Buttons"],
                                  "chip": stated["Chips"]})

    def test_sizes_of_4_3(self):
        table = rows("4.3 Touch targets")
        size = constants("Size")

        def height(control):
            return float(next(v for k, v in table.items() if k.startswith(control))[0].split()[0])

        for control, name in (("Primary Button", "button"), ("Secondary Button", "button"),
                              ("Option Row", "row"), ("Language Switcher segment", "segment"),
                              ("Quiet Link", "quietLink"), ("Sheet Close", "closeControl")):
            with self.subTest(control=control):
                self.assertEqual(size[name], height(control))
        thumbnail = next(v for k, v in table.items() if k.startswith("Thumbnail"))[0]
        width, tall = re.match(r"(\d+) wide × (\d+) tall", thumbnail).groups()
        self.assertEqual(size["thumbnail"], (float(width), float(tall)))

    def test_progress_bar_of_6_18(self):
        size = constants("Size")
        tall, inline = re.search(
            r"indeterminate bar, (\d+) pt tall.*?smaller (\d+) pt bar",
            section("6.18 Progress/Reassurance"), re.S).groups()
        self.assertEqual((size["progressBar"], size["inlineProgressBar"]),
                         (float(tall), float(inline)))
        # The document gives no figures for the segment; the mockup does.
        segment = CSS.split("\n.progress-reassurance__segment {\n")[1].split("\n}\n")[0]
        share = re.search(r"inline-size: (\d+)%;", segment)[1]
        seconds = re.search(r"animation: progress-travel ([\d.]+)s", segment)[1]
        self.assertEqual(size["progressSegment"], float(share) / 100)
        self.assertEqual(constants("Motion")["crossing"], float(seconds))
        # With Reduce Motion: "one crossing in about four seconds, linear".
        reduced = CSS.split("@media (prefers-reduced-motion: reduce)")
        slow = [found[1] for part in reduced[1:]
                if (found := re.search(r"animation: progress-travel (\d+)s linear infinite;",
                                       part))]
        self.assertEqual(constants("Motion")["slowCrossing"], float(slow[0]))

    def test_figures_stated_in_a_sentence(self):
        for enum, name, value, sentence in (
                ("Size", "edge", 1, "1 pt `border`"),
                ("Size", "outline", 1.5, "1.5 pt outline"),
                ("Size", "ring", 2, "2 pt ring"),
                ("Size", "ringGap", 2, "2 pt outside the edge"),
                ("Size", "emptyStateMax", 320, "max width 320"),
                ("Space", "chipLine", 2, "2 pt extra line\nspacing"),
                # SwiftUI's shadow radius is half a design tool's blur.
                ("Elevation", "radius", 8 / 2, "8 pt blur"),
                ("Elevation", "offset", 2, "2 pt offset"),
                ("Elevation", "opacity", 0.12, "at 12 %"),
                ("Motion", "fade", 0.15, "150\n  ms fade")):
            with self.subTest(name=name):
                self.assertIn(sentence, DOC)
                self.assertEqual(constants(enum)[name], value)


if __name__ == "__main__":
    unittest.main()
