#!/usr/bin/env python3
"""Compare the snapshot pictures with design/snapshot-coverage.md and its Figma frames.

Usage: python3 tools/check_snapshots.py [--allow-missing] [--root PATH]
Exits 0 printing `snapshots OK: N of M states recorded`, or 1 listing `<rule>: <detail>`.
`--allow-missing` accepts a state that has no pictures at all yet. A state with only some of
its pictures is always an error.

Every recorded state needs exactly one `snapshot("<id>", .<tier>)` call in SnapshotTests/, with
the tier of its row: `rtl.*` states with `rtl: true`, `contrast.*` states with `contrast: true`.
Only a call written directly in an enabled `@Test` function counts. Ids that start with `test.`
belong to the helper's own tests and are left out.

Also checks that every Swift file named in design/code-map.md exists, once that file does.
"""
import argparse
import re
import sys
from itertools import zip_longest
from pathlib import Path
from typing import NamedTuple

COVERAGE = "design/snapshot-coverage.md"
CODE_MAP = "design/code-map.md"
TESTS = "SnapshotTests"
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
HELPER_PREFIX = "test."

STRING_RE = re.compile(r'(#*)("""|")')
CALL_RE = re.compile(r"(?<![\w.])(func\s+)?snapshot\s*\(\s*")
ID_RE = re.compile(r'"([^"\\\n]+)"\s*,\s*')
TIER_RE = re.compile(r"(?:Tier)?(\.matrix|\.somali|\.single\(\s*rtl:\s*(?:true|false)\s*,"
                     r"\s*contrast:\s*(?:true|false)\s*\))\s*[,)]")
CONDITION_RE = re.compile(r"^[ \t]*#(if|endif)\b", re.MULTILINE)
SWITCHED_RE = re.compile(r"\.(disabled|enabled)\b")


class State(NamedTuple):
    id: str
    frames: list
    tier: str


class Call(NamedTuple):
    where: str  # file:line
    id: str  # or None when it is not a plain string
    tier: str  # as Swift writes it, or None
    counts: bool  # directly in an enabled test


class Coverage(NamedTuple):
    states: list
    excluded: dict  # frame id -> reason
    frames: dict  # frame id -> name
    problems: list


def tables(lines):
    """Every table row as a {column name: cell} dictionary; a missing cell is None."""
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
            rows.append(dict(zip_longest(header, cells)))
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
        found[heading] = []
        for row in rows:
            # An exclusion with an empty reason has its own message.
            missing = [column for column in columns
                       if row[column] is None or not row[column] and column != "Reason"]
            if missing:
                cells = " | ".join(cell for cell in row.values() if cell is not None)
                problems.append(f"coverage: '| {cells} |' has no {missing[0]}")
            elif heading != "States" and any(row["Figma"] == r["Figma"] for r in found[heading]):
                problems.append(f"coverage: {row['Figma']}: listed twice under '## {heading}'")
            else:
                found[heading].append(row)

    states = []
    for row in found["States"]:
        name = row["State id"].strip("`")
        frames = [] if row["Figma"] == NONE else [f.strip() for f in row["Figma"].split(",")]
        if any(name == state.id for state in states):
            problems.append(f"coverage: {name}: listed twice")
            continue
        if name.startswith(HELPER_PREFIX):
            problems.append(f"coverage: {name}: '{HELPER_PREFIX}' is for the helper's own tests")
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


def blank_text(source):
    """`source` with comments and the contents of strings blanked. Every position is kept."""
    out = list(source)

    def blank(start, end):
        for i in range(start, end):
            if out[i] != "\n":
                out[i] = " "

    def comment(i):
        if source[i + 1] == "/":
            end = source.find("\n", i)
            return len(source) if end < 0 else end
        depth = 0
        while i < len(source):
            if source.startswith("/*", i):
                depth, i = depth + 1, i + 2
            elif source.startswith("*/", i):
                depth, i = depth - 1, i + 2
                if depth == 0:
                    break
            else:
                i += 1
        return i

    def string(match):
        hashes, quote = match.groups()
        i = match.end()
        while i < len(source):
            if source.startswith(quote + hashes, i):
                return i + len(quote + hashes)
            if source.startswith("\\" + hashes, i):
                i += 1 + len(hashes)
                i = code(i + 1, ")") if source.startswith("(", i) else i + 1
            else:
                i += 1
        return i

    def code(i, closing=None):
        """Reads code up to the `closing` parenthesis that ends an interpolation."""
        depth = 0
        while i < len(source):
            text = STRING_RE.match(source, i)
            if source.startswith(("//", "/*"), i):
                end = comment(i)
                blank(i, end)
            elif text:
                end = string(text)
                blank(text.end(), end - len(text.group()))
            else:
                end = i + 1
                if closing and source[i] == closing:
                    if depth == 0:
                        return end
                    depth -= 1
                elif closing and source[i] == "(":
                    depth += 1
            i = end
        return i

    code(0)
    return "".join(out)


def is_in_a_test(code, position):
    """Whether the test runner always reaches `position`: it is directly in the body of a
    function with `@Test`, and neither that nor a type around it can be switched off."""
    if sum(1 if m[1] == "if" else -1 for m in CONDITION_RE.finditer(code, 0, position)):
        return False
    headers, start = [], 0
    for brace in re.finditer(r"[{}]", code[:position]):
        if brace[0] == "{":
            headers.append(code[start:brace.start()])
        elif headers:
            headers.pop()
        start = brace.end()
    return (bool(headers) and re.search(r"@Test\b.*\bfunc\b", headers[-1], re.DOTALL) is not None
            and not any(SWITCHED_RE.search(header) for header in headers))


def read_calls(root):
    """The `snapshot(…)` calls in the tests, without the ones of the helper's own tests."""
    calls = []
    for path in sorted((Path(root) / TESTS).rglob("*.swift")):
        source = path.read_text(encoding="utf-8")
        code = blank_text(source)
        for match in CALL_RE.finditer(code):
            if match[1]:
                continue
            name = ID_RE.match(source, match.end())
            if name and name[1].startswith(HELPER_PREFIX):
                continue
            tier = TIER_RE.match(source, name.end()) if name else None
            line = source.count("\n", 0, match.start()) + 1
            calls.append(Call(
                f"{path.relative_to(root).as_posix()}:{line}", name and name[1],
                tier and re.sub(r"\s+", "", tier[1]).replace(":", ": ").replace(",", ", "),
                is_in_a_test(code, match.start())))
    return calls


def tier_in_swift(state):
    if state.tier == "1":
        rtl, contrast = (str(state.id.startswith(prefix)).lower()
                         for prefix in ("rtl.", "contrast."))
        return f".single(rtl: {rtl}, contrast: {contrast})"
    return {"M": ".matrix", "S": ".somali"}[state.tier]


def check_calls(root, coverage):
    present = files(Path(root) / REFERENCES)
    calls = read_calls(root)
    readable = [call for call in calls if call.id and call.tier]
    violations = []
    for state in coverage.states:
        if state.tier not in TIERS:
            continue
        own = [call for call in readable if call.id == state.id]
        active = [call.where for call in own if call.counts]
        recorded = any(f"{state.id}/{name}" in present for name in TIERS[state.tier])
        if len(active) > 1:
            violations.append(
                f"call: {state.id}: {len(active)} tests make its pictures ({', '.join(active)})")
        elif recorded and not active:
            idle = ", ".join(call.where for call in own)
            violations.append(f"call: {state.id}: no test makes its pictures"
                              + (f" (not counted: {idle})" if idle else ""))
        needed = tier_in_swift(state)
        violations += [f"call: {call.where}: {state.id} has {call.tier}, its row needs {needed}"
                       for call in own if call.tier != needed]
    known = {state.id for state in coverage.states}
    for call in calls:
        if not call.id:
            violations.append(f"call: {call.where}: the id is not a plain string")
        elif not call.tier:
            violations.append(f"call: {call.where}: the tier of {call.id} is not written out")
        elif call.id not in known:
            violations.append(f"call: {call.where}: '{call.id}' is not in the table")
    return violations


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
        named = SWIFT_RE.findall(row["Swift file"] or "")
        if not named:
            violations.append(f"code map: {next(iter(row.values()))}: no Swift file")
        violations += [f"code map: {name} does not exist" for name in named
                       if not (Path(root) / name).is_file()]
    return violations


def check(root, allow_missing=False):
    coverage = read_coverage(root)
    return (coverage.problems + check_frames(coverage)
            + check_pictures(root, coverage, allow_missing) + check_calls(root, coverage)
            + check_code_map(root))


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
