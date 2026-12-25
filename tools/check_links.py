#!/usr/bin/env python3
"""Every document that a document names has to exist.

Usage: python3 tools/check_links.py [--root PATH]
Exits 0 printing `links OK: N`, or 1 listing `<file>:<line>: <path>`.

Looks for `docs/…md`, `design/…md`, `research/…md` and `evals/…md`, written from the top of the
repository. docs/plans/ may name files that are still to be made, and docs/archive/ is left as it
was written.
"""
import argparse
import re
import sys
from pathlib import Path

FOLDERS = ("docs", "design", "research", "evals", ".claude/agents")
LEFT_OUT = ("docs/plans/", "docs/archive/")
LINK_RE = re.compile(r"(?<![\w/.-])(?:docs|design|research|evals)/[\w./-]+\.md\b")


def check(root):
    """The dead links, and how many links there are."""
    root = Path(root)
    files = [root / "CLAUDE.md"]
    for folder in FOLDERS:
        files += sorted((root / folder).rglob("*.md"))
    dead, count = [], 0
    for path in files:
        rel = path.relative_to(root).as_posix()
        if rel.startswith(LEFT_OUT) or not path.is_file():
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for link in LINK_RE.findall(line):
                count += 1
                if not (root / link).is_file():
                    dead.append(f"{rel}:{number}: {link}")
    return dead, count


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    dead, count = check(parser.parse_args(argv).root)
    if dead or not count:
        print("\n".join(dead) or "no links found")
        return 1
    print(f"links OK: {count}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
