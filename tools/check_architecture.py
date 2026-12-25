#!/usr/bin/env python3
"""Architecture, logging and key-name checks for Brevhjelp.

Usage: python3 tools/check_architecture.py [--root PATH]
Exits 0 printing `architecture OK`, or 1 listing `<rule>: <where>: <detail>`.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

EXPECTED_EDGES = {
    "Capture": [],
    "DocumentText": [],
    "Recognition": ["Capture", "DocumentText"],
    "Redaction": ["DocumentText"],
    "Schema": [],
    "DiagnosticLog": [],
    "ExplainClient": ["Redaction", "Schema", "DiagnosticLog"],
    "SecureStore": ["DiagnosticLog"],
    "PrivacyUI": ["Redaction"],
    "LetterSchema": ["Schema", "Redaction"],
    "LetterReview": ["DocumentText"],
    "LetterPipeline": ["DocumentText", "Redaction", "Schema", "ExplainClient", "LetterSchema"],
}

# Integration test targets: the only test targets allowed to depend on any production
# target (end-to-end pipeline tests, architecture 9.4 and 9.7, and the tests of
# LetterPipeline, whose inputs and outputs are other targets' types). Every other test
# target may depend only on the target it tests.
INTEGRATION_TESTS = {"PipelineTests", "LetterPipelineTests"}

# The made-up letters and the maker of valid ID numbers: for test targets only, in no product.
TEST_MATERIAL = "TestMaterial"

# Targets whose transitive closure must reach neither Capture nor Recognition.
NO_VISION_CLOSURE = {"ExplainClient", "Redaction", "LetterSchema", "SecureStore",
                     "LetterPipeline"}
CLOSURE_FORBIDDEN = ("Capture", "Recognition")

FORBIDDEN_IMPORTS = {
    "ExplainClient": {"UIKit", "Vision", "VisionKit", "Capture", "Recognition", "SecureStore",
                      "DocumentText"},
    "SecureStore": {"Vision", "VisionKit", "Capture", "Recognition", "Network", "DocumentText"},
    "Redaction": {"UIKit", "Network", "Vision", "VisionKit"},
    "LetterSchema": {"UIKit", "Network", "Vision", "VisionKit"},
    "LetterReview": {"UIKit", "Network", "Vision", "VisionKit"},
    "LetterPipeline": {"UIKit", "Network", "Vision", "VisionKit"},
    "Capture": {"Network", "Vision"},
    "Recognition": {"Network", "Schema"},
    "PrivacyUI": {"Network"},
    "DocumentText": {"Vision", "VisionKit", "UIKit", "Network"},
    "DiagnosticLog": {"Vision", "VisionKit", "UIKit", "Network"},
}
# Schema may import nothing except Foundation (the stdlib "Swift" is implicit).
ONLY_FOUNDATION = {"Schema"}

IMPORT_RE = re.compile(
    r"^\s*(@\w+(\([^)]*\))?\s+)*((public|package|internal|fileprivate|private)\s+)?"
    r"import\s+(\w+\s+)?(?P<mod>\w+)"
)
LOG_RE = re.compile(r"\b(print|debugPrint|dump|NSLog|os_log)\s*\(|\bLogger(\.init)?\s*\(")
# The only file allowed to construct a Logger.
LOG_EXEMPT = {"DocumentCore/Sources/DiagnosticLog/Log.swift"}
KEY_NAMES = ("ANTHROPIC_API_KEY", "AWS_SECRET_ACCESS_KEY", "MISTRAL_API_KEY", "sk-ant-")
KEY_EXEMPT_PREFIXES = ("proxy/", "docs/", "tools/check_architecture.py",
                       "tools/tests/test_check_architecture.py")


def strip_comment(line):
    """Cut a trailing `//` comment, ignoring `//` inside a double-quoted string."""
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if in_string:
            if c == "\\":
                i += 1
            elif c == '"':
                in_string = False
        elif c == '"':
            in_string = True
        elif line.startswith("//", i):
            return line[:i]
        i += 1
    return line


def dump_package(root):
    out = subprocess.run(
        ["swift", "package", "dump-package", "--package-path", str(Path(root) / "DocumentCore")],
        check=True, capture_output=True, text=True,
    )
    return json.loads(out.stdout)


def check_edges(manifest):
    violations = []
    targets = {t["name"]: t for t in manifest["targets"]}
    for name, expected in EXPECTED_EDGES.items():
        if name not in targets:
            violations.append(f"edge: {name}: target missing from manifest")
            continue
        actual = _deps(targets[name])
        for dep in sorted(set(actual) - set(expected)):
            violations.append(f"edge: {name}: unexpected dependency on {dep}")
        for dep in sorted(set(expected) - set(actual)):
            violations.append(f"edge: {name}: missing dependency on {dep}")
        test = targets.get(name + "Tests")
        if test is not None and test["name"] not in INTEGRATION_TESTS:
            for dep in sorted(set(_deps(test)) - {name, TEST_MATERIAL}):
                violations.append(f"edge: {name}Tests: test target may depend only on {name}, found {dep}")
    for name in sorted(INTEGRATION_TESTS & set(targets)):
        for dep in sorted(set(_deps(targets[name])) - set(EXPECTED_EDGES) - {TEST_MATERIAL}):
            violations.append(f"edge: {name}: unknown dependency {dep}")
    if TEST_MATERIAL in targets and _deps(targets[TEST_MATERIAL]):
        violations.append(f"edge: {TEST_MATERIAL}: may depend on nothing")
    for product in manifest.get("products", []):
        if TEST_MATERIAL in product["targets"]:
            violations.append(f"edge: {TEST_MATERIAL}: in the product {product['name']}")
    for name, t in targets.items():
        if name != TEST_MATERIAL and name not in EXPECTED_EDGES and name not in INTEGRATION_TESTS and not (
            name.endswith("Tests") and name[:-5] in EXPECTED_EDGES
        ):
            violations.append(f"edge: {name}: unknown target")
    return violations


def check_closure(manifest):
    deps = {t["name"]: _deps(t) for t in manifest["targets"]}
    violations = []
    for name in sorted(NO_VISION_CLOSURE):
        seen, stack = set(), list(deps.get(name, []))
        while stack:
            d = stack.pop()
            if d not in seen:
                seen.add(d)
                stack.extend(deps.get(d, []))
        for bad in CLOSURE_FORBIDDEN:
            if bad in seen:
                violations.append(f"closure: {name} reaches {bad}")
    return violations


def _deps(target):
    names = []
    for d in target.get("dependencies", []):
        for kind in ("target", "byName", "product"):
            if kind in d:
                names.append(d[kind][0])
    return names


def swift_files(directory):
    return sorted(Path(directory).rglob("*.swift")) if Path(directory).is_dir() else []


def check_imports(root):
    violations = []
    sources = Path(root) / "DocumentCore" / "Sources"
    for name in EXPECTED_EDGES:
        for f in swift_files(sources / name):
            for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
                m = IMPORT_RE.match(strip_comment(line))
                if not m:
                    continue
                mod = m.group("mod")
                bad = name in ONLY_FOUNDATION and mod not in ("Foundation", "Swift")
                bad = bad or mod in FORBIDDEN_IMPORTS.get(name, ())
                if bad:
                    rel = f.relative_to(root)
                    violations.append(f"import: {rel}:{n}: {name} must not import {mod}")
    return violations


def check_logs(root):
    violations = []
    for f in swift_files(Path(root) / "DocumentCore" / "Sources"):
        if f.relative_to(root).as_posix() in LOG_EXEMPT:
            continue
        for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
            m = LOG_RE.search(strip_comment(line))
            if m:
                violations.append(f"log: {f.relative_to(root)}:{n}: {m.group(0)} is not allowed in core code")
    return violations


def tracked_files(root):
    root = Path(root)
    if (root / ".git").exists():
        out = subprocess.run(["git", "-C", str(root), "ls-files", "-z"],
                             check=True, capture_output=True, text=True).stdout
        return [p for p in out.split("\0") if p]
    return [str(p.relative_to(root)) for p in root.rglob("*") if p.is_file()]


def check_keys(root):
    violations = []
    for rel in tracked_files(root):
        if rel.startswith(KEY_EXEMPT_PREFIXES):
            continue
        p = Path(root) / rel
        try:
            text = p.read_text()
        except (UnicodeDecodeError, OSError):
            continue
        for key in KEY_NAMES:
            if key in text:
                violations.append(f"key: {rel}: contains {key}")
    return violations


def check(root, manifest_loader=dump_package):
    root = Path(root)
    manifest = manifest_loader(root)
    return (check_edges(manifest) + check_closure(manifest) + check_imports(root)
            + check_logs(root) + check_keys(root))


def main():
    default_root = Path(__file__).resolve().parent.parent
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=str(default_root))
    args = ap.parse_args()
    violations = check(args.root)
    if violations:
        print("\n".join(violations))
        return 1
    print("architecture OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
