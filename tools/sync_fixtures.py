#!/usr/bin/env python3
"""Copy evals/letters/L*.md, the six vector files and the proxy's allowlist.json
unchanged into the LetterSchema test resources, the letters also into the LetterPipeline,
AppTests and AppUITests resources, and L01 plus its expected-output JSON block into the
PipelineTests resources.

SwiftPM cannot bundle resources from outside the package, so evals/ and the proxy's
contract folder stay the single sources and this script keeps the copies in step.

Usage: python3 tools/sync_fixtures.py [--check] [--root PATH]
  (no flag)  copy; report stale copies of L*.md that no longer exist in the source
  --check    change nothing; exit 1 if the copy differs in any way
"""
import argparse
import sys
from pathlib import Path

DEST = Path("DocumentCore/Tests/LetterSchemaTests/Letters")
SRC = Path("evals/letters")
# (folder, label in messages)
LETTER_DESTS = ((DEST, ""), (Path("AppTests/Letters"), "AppTests/Letters/"),
                (Path("AppUITests/Letters"), "AppUITests/Letters/"),
                (Path("DocumentCore/Tests/LetterPipelineTests/Letters"),
                 "LetterPipelineTests/Letters/"))
VECTOR_FILES = ("quote-normalisation-vectors.json", "quote-match-vectors.json",
                "deadline-anchor-vectors.json", "deadline-limit-vectors.json",
                "explanation-length-vectors.json", "sender-phone-vectors.json")
CONTRACT_FILES = ("allowlist.json",)
# Folders that hold only the named JSON files: (source folder, folder, label, names)
JSON_COPIES = (
    (Path("evals"), Path("DocumentCore/Tests/LetterSchemaTests/Vectors"), "Vectors/",
     VECTOR_FILES),
    (Path("proxy/brevhjelp_proxy/contract"),
     Path("DocumentCore/Tests/LetterSchemaTests/Contract"), "Contract/", CONTRACT_FILES),
)
PIPELINE_DEST = Path("DocumentCore/Tests/PipelineTests/Fixtures")
PIPELINE_LETTER = "L01-nav-vedtak.md"
PIPELINE_RESPONSE = "L01-response.json"


def expected_output_json(text):
    """The ```json block after `## Expected output`, plus a newline; None when absent."""
    heading = text.find("## Expected output")
    if heading < 0:
        return None
    start = text.find("```json\n", heading)
    if start < 0:
        return None
    start += len("```json\n")
    end = text.find("\n```", start)
    if end < 0:
        return None
    return text[start:end] + "\n"


def pipeline_files(src):
    """Name -> bytes of what PipelineTests/Fixtures must hold, or an error string."""
    letter = src / PIPELINE_LETTER
    if not letter.is_file():
        return f"source missing: {PIPELINE_LETTER}"
    data = letter.read_bytes()
    response = expected_output_json(data.decode("utf-8"))
    if response is None:
        return f"no expected-output JSON block: {PIPELINE_LETTER}"
    return {PIPELINE_LETTER: data, PIPELINE_RESPONSE: response.encode("utf-8")}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = ap.parse_args()
    root = Path(args.root)
    src = root / SRC
    sources = {p.name: p for p in sorted(src.glob("L*.md"))}
    letter_copies = [  # (folder, label, name -> copy)
        (root / d, label, {p.name: p for p in sorted((root / d).glob("L*.md"))})
        for d, label in LETTER_DESTS]
    json_copies = [  # (folder, label, name -> source, name -> copy)
        (root / d, label, {n: root / s / n for n in names},
         {p.name: p for p in sorted((root / d).glob("*.json"))})
        for s, d, label, names in JSON_COPIES]
    pdest = root / PIPELINE_DEST
    pipeline = pipeline_files(src)
    pipeline_error = pipeline if isinstance(pipeline, str) else None
    if pipeline_error:
        pipeline = {}
    pcopies = {p.name: p for p in sorted(pdest.iterdir()) if p.is_file()} if pdest.is_dir() else {}
    problems = [pipeline_error] if pipeline_error else []
    for name, data in pipeline.items():
        if name not in pcopies:
            problems.append(f"missing: PipelineTests/{name}")
        elif pcopies[name].read_bytes() != data:
            problems.append(f"differs: PipelineTests/{name}")
    for name in pcopies:
        if name not in pipeline:
            problems.append(f"stale: PipelineTests/{name}")
    for _, label, copies in letter_copies:
        for name, p in sources.items():
            if name not in copies:
                problems.append(f"missing: {label}{name}")
            elif copies[name].read_bytes() != p.read_bytes():
                problems.append(f"differs: {label}{name}")
        for name in copies:
            if name not in sources:
                problems.append(f"stale: {label}{name}")
    for _, label, jsources, copies in json_copies:
        for name, p in jsources.items():
            if not p.is_file():
                problems.append(f"source missing: {name}")
            elif name not in copies:
                problems.append(f"missing: {label}{name}")
            elif copies[name].read_bytes() != p.read_bytes():
                problems.append(f"differs: {label}{name}")
        for name in copies:
            if name not in jsources:
                problems.append(f"stale: {label}{name}")
    counts = (f"{len(sources)} letters, {len(VECTOR_FILES)} vector files, "
              f"{len(CONTRACT_FILES)} contract file(s), {len(pipeline)} pipeline fixtures")
    if args.check:
        if problems:
            print("fixtures out of sync (run tools/sync_fixtures.py):")
            for line in problems:
                print("  " + line)
            return 1
        print(f"fixtures in sync ({counts})")
        return 0
    if pipeline_error:
        print(pipeline_error)
        return 1
    pdest.mkdir(parents=True, exist_ok=True)
    for dest, label, copies in letter_copies:
        dest.mkdir(parents=True, exist_ok=True)
        for name, p in sources.items():
            (dest / name).write_bytes(p.read_bytes())
        for name in copies:
            if name not in sources:
                print(f"stale copy not removed (delete by hand): {label}{name}")
    for dest, label, jsources, copies in json_copies:
        dest.mkdir(parents=True, exist_ok=True)
        for name, p in jsources.items():
            if not p.is_file():
                print(f"source missing: {name}")
                return 1
            (dest / name).write_bytes(p.read_bytes())
        for name in copies:
            if name not in jsources:
                print(f"stale copy not removed (delete by hand): {label}{name}")
    for name, data in pipeline.items():
        (pdest / name).write_bytes(data)
    for name in pcopies:
        if name not in pipeline:
            print(f"stale copy not removed (delete by hand): PipelineTests/{name}")
    print(f"synced {counts}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
