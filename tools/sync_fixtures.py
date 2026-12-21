#!/usr/bin/env python3
"""Copy evals/letters/L*.md and the two quote vector files unchanged into the
LetterSchema test resources.

SwiftPM cannot bundle resources from outside the package, so evals/ stays the
single source and this script keeps the copies in step.

Usage: python3 tools/sync_fixtures.py [--check] [--root PATH]
  (no flag)  copy; report stale copies of L*.md that no longer exist in the source
  --check    change nothing; exit 1 if the copy differs in any way
"""
import argparse
import sys
from pathlib import Path

DEST = Path("DocumentCore/Tests/LetterSchemaTests/Letters")
SRC = Path("evals/letters")
VECTORS_DEST = Path("DocumentCore/Tests/LetterSchemaTests/Vectors")
VECTOR_FILES = ("quote-normalisation-vectors.json", "quote-match-vectors.json")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    src, dest = root / SRC, root / DEST
    vdest = root / VECTORS_DEST
    sources = {p.name: p for p in sorted(src.glob("L*.md"))}
    copies = {p.name: p for p in sorted(dest.glob("L*.md"))} if dest.is_dir() else {}
    vsources = {n: root / "evals" / n for n in VECTOR_FILES}
    vcopies = {p.name: p for p in sorted(vdest.glob("*.json"))} if vdest.is_dir() else {}
    problems = []
    for name, p in sources.items():
        if name not in copies:
            problems.append(f"missing: {name}")
        elif copies[name].read_bytes() != p.read_bytes():
            problems.append(f"differs: {name}")
    for name in copies:
        if name not in sources:
            problems.append(f"stale: {name}")
    for name, p in vsources.items():
        if not p.is_file():
            problems.append(f"source missing: {name}")
        elif name not in vcopies:
            problems.append(f"missing: Vectors/{name}")
        elif vcopies[name].read_bytes() != p.read_bytes():
            problems.append(f"differs: Vectors/{name}")
    for name in vcopies:
        if name not in vsources:
            problems.append(f"stale: Vectors/{name}")
    if args.check:
        if problems:
            print("fixtures out of sync (run tools/sync_fixtures.py):")
            for line in problems:
                print("  " + line)
            return 1
        print(f"fixtures in sync ({len(sources)} letters, {len(vsources)} vector files)")
        return 0
    dest.mkdir(parents=True, exist_ok=True)
    vdest.mkdir(parents=True, exist_ok=True)
    for name, p in sources.items():
        (dest / name).write_bytes(p.read_bytes())
    for name in copies:
        if name not in sources:
            print(f"stale copy not removed (delete by hand): {name}")
    for name, p in vsources.items():
        if not p.is_file():
            print(f"source missing: {name}")
            return 1
        (vdest / name).write_bytes(p.read_bytes())
    for name in vcopies:
        if name not in vsources:
            print(f"stale copy not removed (delete by hand): Vectors/{name}")
    print(f"synced {len(sources)} letters, {len(vsources)} vector files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
