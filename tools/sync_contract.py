#!/usr/bin/env python3
"""Generate the proxy's contract files from their single sources.

Sources (docs/ai-pipeline.md unless noted) and generated files in
proxy/brevhjelp_proxy/contract/:
  4.1 ```json block                    -> schema-1.0.json
  section 5, first ````text block      -> system-prompt.txt
  section 5, second ````text block     -> user-template.txt
  section 6 allowlist table            -> allowlist.json
  evals/tools/normalise.py             -> normalise.py (byte copy)
The hand-written contract/__init__.py is never written or checked.

Usage: python3 tools/sync_contract.py [--check] [--root PATH]
  (no flag)  write the generated files
  --check    change nothing; exit 1 if a file is missing or differs
"""
import argparse
import json
import re
import sys
from pathlib import Path

DOC = Path("docs/ai-pipeline.md")
NORMALISE_SRC = Path("evals/tools/normalise.py")
DEST = Path("proxy/brevhjelp_proxy/contract")


def section(text, heading):
    """Text from the line starting with `heading` up to the next heading of the same or higher level."""
    start = text.find("\n" + heading)
    if start < 0:
        raise ValueError(f"heading not found: {heading}")
    start += 1
    level = len(heading) - len(heading.lstrip("#"))
    pattern = re.compile(r"^#{1,%d} " % level, re.MULTILINE)
    m = pattern.search(text, start + len(heading))
    return text[start:m.start() if m else len(text)]


def fenced_blocks(text, fence):
    """Contents (without fence lines) of every block opened by the exact line `fence`
    and closed by a line of the bare backtick run."""
    close = "`" * len(fence.rstrip("abcdefghijklmnopqrstuvwxyz"))
    blocks, lines, current = [], text.split("\n"), None
    for line in lines:
        if current is None:
            if line == fence:
                current = []
        elif line == close:
            blocks.append("\n".join(current) + "\n")
            current = None
        else:
            current.append(line)
    return blocks


def allowlist(text):
    rows = {}
    for line in section(text, "## 6. Allowlist").split("\n"):
        if not line.startswith("| `"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        key = cells[0].strip("`")
        url = re.fullmatch(r"`([^`]+)`", cells[1])
        rows[key] = {"url": url.group(1) if url else None,
                     "senders": sorted(re.findall(r"`([^`]+)`", cells[3]))}
    if not rows:
        raise ValueError("no allowlist rows in section 6")
    return rows


def expected(root):
    """Name -> bytes of every generated file; raises ValueError when a source is unusable."""
    doc = (root / DOC).read_text(encoding="utf-8")
    schema = fenced_blocks(section(doc, "### 4.1 JSON Schema"), "```json")
    prompts = fenced_blocks(section(doc, "## 5. System prompt"), "````text")
    if len(schema) != 1:
        raise ValueError(f"expected one json block in 4.1, found {len(schema)}")
    if len(prompts) != 2:
        raise ValueError(f"expected two text blocks in section 5, found {len(prompts)}")
    json.loads(schema[0])
    normalise = root / NORMALISE_SRC
    if not normalise.is_file():
        raise ValueError(f"source missing: {NORMALISE_SRC}")
    allow = json.dumps(allowlist(doc), indent=2, ensure_ascii=False) + "\n"
    return {
        "schema-1.0.json": schema[0].encode("utf-8"),
        "system-prompt.txt": prompts[0].encode("utf-8"),
        "user-template.txt": prompts[1].encode("utf-8"),
        "allowlist.json": allow.encode("utf-8"),
        "normalise.py": normalise.read_bytes(),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    dest = root / DEST
    try:
        files = expected(root)
    except (OSError, ValueError) as e:
        print(f"contract source problem: {e}")
        return 1
    if args.check:
        problems = []
        for name, data in files.items():
            path = dest / name
            if not path.is_file():
                problems.append(f"missing: {name}")
            elif path.read_bytes() != data:
                problems.append(f"differs: {name}")
        if problems:
            print("contract out of sync (run tools/sync_contract.py):")
            for line in problems:
                print("  " + line)
            return 1
        print(f"contract in sync ({len(files)} files)")
        return 0
    dest.mkdir(parents=True, exist_ok=True)
    for name, data in files.items():
        (dest / name).write_bytes(data)
    print(f"synced {len(files)} contract files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
