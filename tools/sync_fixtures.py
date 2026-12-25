#!/usr/bin/env python3
"""Copy what the Swift tests share with the proxy and the evals, unchanged, into the package.

The letters go into the target TestMaterial, which the tests of the package and of the app use;
the vector files and the proxy's allowlist.json into the tests of LetterSchema.

SwiftPM cannot bundle resources from outside the package, so evals/ and the proxy's contract
folder stay the single sources and this script keeps the copies in step.

Usage: python3 tools/sync_fixtures.py [--check] [--root PATH]
  (no flag)  copy; report copies whose source is gone
  --check    change nothing; exit 1 if a copy differs in any way
"""
import argparse
import sys
from pathlib import Path

TESTS = "DocumentCore/Tests"
VECTORS = ("quote-normalisation-vectors.json", "quote-match-vectors.json",
           "deadline-anchor-vectors.json", "deadline-limit-vectors.json",
           "explanation-length-vectors.json", "sender-phone-vectors.json")
# (source folder, folder of the copies, file names, or a pattern for them)
SETS = (("evals/letters", f"{TESTS}/TestMaterial/Letters", "L*.md"),
        ("evals", f"{TESTS}/LetterSchemaTests/Vectors", VECTORS),
        ("proxy/brevhjelp_proxy/contract", f"{TESTS}/LetterSchemaTests/Contract",
         ("allowlist.json",)))


def compare(root):
    """(files to copy as (source, copy), problems, number of files)"""
    pairs, problems, count = [], [], 0
    for source, dest, names in SETS:
        source, dest = root / source, root / dest
        if isinstance(names, str):
            names = sorted(path.name for path in source.glob(names))
        count += len(names)
        for name in names:
            original, copy, label = source / name, dest / name, f"{dest.name}/{name}"
            if not original.is_file():
                problems.append(f"source missing: {name}")
            elif not copy.is_file():
                problems.append(f"missing: {label}")
                pairs.append((original, copy))
            elif copy.read_bytes() != original.read_bytes():
                problems.append(f"differs: {label}")
                pairs.append((original, copy))
        if dest.is_dir():
            problems += [f"stale: {dest.name}/{path.name}" for path in sorted(dest.iterdir())
                         if path.name not in names and not path.name.startswith(".")]
    return pairs, problems, count


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    if not args.check:
        for original, copy in compare(root)[0]:
            copy.parent.mkdir(parents=True, exist_ok=True)
            copy.write_bytes(original.read_bytes())
    # After copying, what is left is a missing source or a stale copy, to be removed by hand.
    _, problems, count = compare(root)
    if problems:
        print("fixtures out of sync (run tools/sync_fixtures.py):" if args.check
              else "copied, but not in sync:")
        print("\n".join("  " + problem for problem in problems))
        return 1
    print(f"fixtures in sync ({count} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
