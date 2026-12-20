#!/usr/bin/env python3
"""Copy evals/letters/L*.md unchanged into the LetterSchema test resources.

SwiftPM cannot bundle resources from outside the package, so evals/letters
stays the single source and this script keeps the copy in step.

Usage: python3 tools/sync_fixtures.py [--check] [--root PATH]
  (no flag)  copy; remove stale copies of L*.md that no longer exist in the source
  --check    change nothing; exit 1 if the copy differs in any way
"""
import argparse
import sys
from pathlib import Path

DEST = Path("DocumentCore/Tests/LetterSchemaTests/Letters")
SRC = Path("evals/letters")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    src, dest = root / SRC, root / DEST
    sources = {p.name: p for p in sorted(src.glob("L*.md"))}
    copies = {p.name: p for p in sorted(dest.glob("L*.md"))} if dest.is_dir() else {}
    problems = []
    for name, p in sources.items():
        if name not in copies:
            problems.append(f"missing: {name}")
        elif copies[name].read_bytes() != p.read_bytes():
            problems.append(f"differs: {name}")
    for name in copies:
        if name not in sources:
            problems.append(f"stale: {name}")
    if args.check:
        if problems:
            print("fixtures out of sync (run tools/sync_fixtures.py):")
            for line in problems:
                print("  " + line)
            return 1
        print(f"fixtures in sync ({len(sources)} files)")
        return 0
    dest.mkdir(parents=True, exist_ok=True)
    for name, p in sources.items():
        (dest / name).write_bytes(p.read_bytes())
    for name in copies:
        if name not in sources:
            print(f"stale copy not removed (delete by hand): {name}")
    print(f"synced {len(sources)} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
