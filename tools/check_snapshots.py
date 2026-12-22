#!/usr/bin/env python3
"""Compare the snapshot pictures with design/snapshot-coverage.md and its Figma frames.

Usage: python3 tools/check_snapshots.py [--allow-missing] [--root PATH]
Exits 0 printing `snapshots OK: N of M states recorded`, or 1 listing `<rule>: <detail>`.
`--allow-missing` accepts a state that has no pictures at all yet. A state with only some of
its pictures is always an error.

Also checks that every Swift file named in design/code-map.md exists, once that file does.
"""
import argparse
import re
import sys
from pathlib import Path
from typing import NamedTuple

COVERAGE = "design/snapshot-coverage.md"
CODE_MAP = "design/code-map.md"
REFERENCES = "SnapshotTests/References"
# The system the pictures were made on; the snapshot helper reads it.
ENVIRONMENT = "ENVIRONMENT"
IGNORED = {".DS_Store"}

SOMALI = ["so-light-default.png", "so-dark-default.png", "so-light-ax5.png"]
TIERS = {
    "M": [f"{language}-{look}-{size}.png" for language in ("so", "nb", "en")
          for look in ("light", "dark") for size in ("default", "ax5")],
    "S": SOMALI,
    "1": SOMALI[:1],
}
NONE = "—"
FRAME_RE = re.compile(r"\d+:\d+")
RULE_RE = re.compile(r":?-+:?")
SWIFT_RE = re.compile(r"[\w./+-]+\.swift\b")


class State(NamedTuple):
    id: str
    frames: list
    tier: str


class Coverage(NamedTuple):
    states: list
    excluded: dict  # frame id -> reason
    frames: dict  # frame id -> name
    problems: list


def tables(lines):
    """Every table row as a {column name: cell} dictionary."""
    rows, header = [], None
    for line in lines:
        line = line.strip()
        if not line.startswith("|"):
            header = None
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        if header is None:
            header = cells
        elif not all(RULE_RE.fullmatch(cell) for cell in cells):
            rows.append(dict(zip(header, cells)))
    return rows


def section(text, heading):
    """The lines under `## heading`, up to the next heading of that level."""
    lines, inside = [], False
    for line in text.splitlines():
        if line.startswith("## "):
            inside = line[3:].strip() == heading
        elif inside:
            lines.append(line)
    return lines


def read_coverage(root):
    text = (Path(root) / COVERAGE).read_text(encoding="utf-8")
    problems, found = [], {}
    for heading, columns in (("States", ("State id", "Figma", "Tier")),
                             ("Frames without a picture", ("Figma", "Reason")),
                             ("Figma frames", ("Figma", "Name"))):
        rows = [row for row in tables(section(text, heading))
                if all(column in row for column in columns)]
        if not rows:
            problems.append(f"coverage: no table under '## {heading}'")
        found[heading] = rows

    states = []
    for row in found["States"]:
        name = row["State id"].strip("`")
        frames = [] if row["Figma"] == NONE else [f.strip() for f in row["Figma"].split(",")]
        if any(name == state.id for state in states):
            problems.append(f"coverage: {name}: listed twice")
            continue
        if row["Tier"] not in TIERS:
            problems.append(f"coverage: {name}: unknown tier '{row['Tier']}'")
        for frame in frames:
            if not FRAME_RE.fullmatch(frame):
                problems.append(f"coverage: {name}: '{frame}' is not a frame id or {NONE}")
        states.append(State(name, [f for f in frames if FRAME_RE.fullmatch(f)], row["Tier"]))
    return Coverage(
        states,
        {row["Figma"]: row["Reason"] for row in found["Frames without a picture"]},
        {row["Figma"]: row["Name"] for row in found["Figma frames"]},
        problems)


def check_frames(coverage):
    violations = []
    pictured = {frame for state in coverage.states for frame in state.frames}
    for state in coverage.states:
        for frame in state.frames:
            if frame not in coverage.frames:
                violations.append(
                    f"frame: {state.id} names {frame}, which is not a listed frame")
    for frame, reason in coverage.excluded.items():
        if frame not in coverage.frames:
            violations.append(
                f"frame: an exclusion names {frame}, which is not a listed frame")
        if not reason:
            violations.append(f"frame: {frame} is left out without a reason")
        if frame in pictured:
            violations.append(f"frame: {frame} has a state and is also left out")
    for frame, name in coverage.frames.items():
        if frame not in pictured and frame not in coverage.excluded:
            violations.append(f"frame: {frame} ({name}) has no state and no reason")
    return violations


def files(folder):
    """Paths below `folder`, relative to it."""
    return {path.relative_to(folder).as_posix() for path in Path(folder).rglob("*")
            if path.is_file() and path.name not in IGNORED}


def check_pictures(root, coverage, allow_missing):
    present = files(Path(root) / REFERENCES)
    violations = []
    if ENVIRONMENT not in present:
        violations.append(f"missing: {REFERENCES}/{ENVIRONMENT}")
    expected = {ENVIRONMENT}
    for state in coverage.states:
        names = [f"{state.id}/{name}" for name in TIERS.get(state.tier, ())]
        expected.update(names)
        if allow_missing and not present.intersection(names):
            continue
        violations += [f"missing: {REFERENCES}/{name}" for name in names if name not in present]
    known = {state.id for state in coverage.states}
    unknown = set()
    for path in sorted(present - expected):
        folder, slash, _ = path.partition("/")
        if slash and folder not in known:
            unknown.add(folder)
        else:
            violations.append(f"extra: {REFERENCES}/{path}")
    return violations + [f"unknown state: {REFERENCES}/{name}" for name in sorted(unknown)]


def check_code_map(root):
    path = Path(root) / CODE_MAP
    if not path.is_file():
        return []
    rows = [row for row in tables(path.read_text(encoding="utf-8").splitlines())
            if "Swift file" in row]
    if not rows:
        return ["code map: no table with a 'Swift file' column"]
    violations = []
    for row in rows:
        named = SWIFT_RE.findall(row["Swift file"])
        if not named:
            violations.append(f"code map: {next(iter(row.values()))}: no Swift file")
        violations += [f"code map: {name} does not exist" for name in named
                       if not (Path(root) / name).is_file()]
    return violations


def check(root, allow_missing=False):
    coverage = read_coverage(root)
    return (coverage.problems + check_frames(coverage)
            + check_pictures(root, coverage, allow_missing) + check_code_map(root))


def recorded(root):
    """How many states have pictures, and how many there are."""
    states = read_coverage(root).states
    folders = {path.partition("/")[0] for path in files(Path(root) / REFERENCES)}
    return sum(state.id in folders for state in states), len(states)


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--allow-missing", action="store_true")
    parser.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = parser.parse_args(argv)
    violations = check(args.root, args.allow_missing)
    if violations:
        print("\n".join(violations))
        return 1
    print("snapshots OK: {} of {} states recorded".format(*recorded(args.root)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
