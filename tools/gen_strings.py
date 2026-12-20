#!/usr/bin/env python3
"""Generate App/Resources/Localizable.xcstrings from design/mockups/strings.md.

Usage: python3 tools/gen_strings.py [--check]

Only tables whose header is exactly `| key | EN | NB | SO (draft) | status |`
are read. Somali text is copied byte-for-byte and marked `needs_review`
(founder-owned). `--check` exits 1 if the catalog on disk differs from what
would be generated.
"""
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = Path("design/mockups/strings.md")
OUTPUT = Path("App/Resources/Localizable.xcstrings")
HEADER = ["key", "en", "nb", "so (draft)", "status"]
LANGS = ("en", "nb", "so")
STATE = {"en": "translated", "nb": "translated", "so": "needs_review"}

KEY_RE = re.compile(r"^`([^`]+)`(?:\s+\((one|other)\))?$")
PLACEHOLDER_RE = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")


@dataclass
class Row:
    key: str
    plural: str  # "", "one" or "other"
    en: str
    nb: str
    so: str
    status: str


def split_cells(line):
    """Split a table row on unescaped pipes outside backtick code spans."""
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|") and not s.endswith("\\|"):
        s = s[:-1]
    cells, cur, in_code, i = [], [], False, 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s) and s[i + 1] == "|":
            cur.append("|")
            i += 2
            continue
        if c == "`":
            in_code = not in_code
        if c == "|" and not in_code:
            cells.append("".join(cur).strip())
            cur = []
        else:
            cur.append(c)
        i += 1
    cells.append("".join(cur).strip())
    return cells


def parse_markdown(text):
    """Return (rows, skipped). skipped is a list of (line_no, reason)."""
    rows, skipped = [], []
    in_table = False
    for n, line in enumerate(text.splitlines(), 1):
        if not line.lstrip().startswith("|"):
            in_table = False
            continue
        cells = split_cells(line)
        if [c.lower() for c in cells] == HEADER:
            in_table = True
            continue
        if not in_table:
            continue
        if all(re.fullmatch(r":?-{3,}:?", c) for c in cells if c):
            continue
        if len(cells) != 5:
            skipped.append((n, f"expected 5 cells, got {len(cells)}"))
            continue
        m = KEY_RE.match(cells[0])
        if not m:
            skipped.append((n, "no backticked key (section row)"))
            continue
        if re.search(r"\bretired\b", cells[4], re.I):
            skipped.append((n, f"retired: {m.group(1)}"))
            continue
        rows.append(Row(m.group(1), m.group(2) or "", cells[1], cells[2], cells[3], cells[4]))
    return rows, skipped


def placeholder_names(*texts):
    names = []
    for t in texts:
        for name in PLACEHOLDER_RE.findall(t):
            if name not in names:
                names.append(name)
    return names


def convert(text, names, plural):
    """{name} -> %@ (or %lld for {n} in plural rows). Positional if ambiguous."""
    positional = len(names) > 1 or any(
        len(PLACEHOLDER_RE.findall(t)) > 1 for t in [text])

    def repl(m):
        name = m.group(1)
        spec = "lld" if (plural and name == "n") else "@"
        if positional:
            return f"%{names.index(name) + 1}${spec}"
        return f"%{spec}"

    return PLACEHOLDER_RE.sub(repl, text)


def _unit(lang, value):
    return {"stringUnit": {"state": STATE[lang], "value": value}}


def build_catalog(rows):
    groups = {}
    for r in rows:
        groups.setdefault(r.key, []).append(r)
    strings = {}
    for key, rs in groups.items():
        is_plural = any(r.plural for r in rs)
        en_names = placeholder_names(*[r.en for r in rs])
        other = placeholder_names(*[getattr(r, lang) for r in rs for lang in ("nb", "so")])
        names = en_names + [n for n in other if n not in en_names]
        entry = {}
        if names:
            entry["comment"] = "Placeholders: " + ", ".join(names)
        locs = {}
        for lang in LANGS:
            if is_plural:
                variations = {r.plural: _unit(lang, convert(getattr(r, lang), names, True))
                              for r in rs if r.plural}
                locs[lang] = {"variations": {"plural": variations}}
            else:
                r = rs[0]
                locs[lang] = _unit(lang, convert(getattr(r, lang), names, False))
        entry["localizations"] = locs
        strings[key] = entry
    return {"sourceLanguage": "en", "strings": strings, "version": "1.0"}


def render(catalog):
    return json.dumps(catalog, indent=2, sort_keys=True, ensure_ascii=False,
                      separators=(",", " : ")) + "\n"


def main(argv=None, root=ROOT):
    argv = sys.argv[1:] if argv is None else argv
    check = "--check" in argv
    root = Path(root)
    rows, skipped = parse_markdown((root / SOURCE).read_text(encoding="utf-8"))
    catalog = build_catalog(rows)
    out = render(catalog)
    target = root / OUTPUT
    if check:
        current = target.read_text(encoding="utf-8") if target.exists() else None
        if current != out:
            print(f"{OUTPUT} is out of date: run python3 tools/gen_strings.py", file=sys.stderr)
            return 1
        return 0
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(out, encoding="utf-8")
    plural_keys = len({r.key for r in rows if r.plural})
    print(f"rows parsed: {len(rows)}; keys generated: {len(catalog['strings'])}; "
          f"plural keys: {plural_keys}; skipped rows: {len(skipped)}")
    for n, why in skipped:
        print(f"  skipped line {n}: {why}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
