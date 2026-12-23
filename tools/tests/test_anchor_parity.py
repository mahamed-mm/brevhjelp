"""The start rule of a counted deadline has the same patterns in Python and in Swift."""
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "proxy"))
from brevhjelp_proxy import anchor  # noqa: E402

SWIFT = ROOT / "DocumentCore/Sources/LetterSchema/DeadlineAnchor.swift"
ANCHORED = {"atOwnDate", "periodFromOwnDate", "tail"}
_TOKEN = re.compile(r'#"(?P<raw>.*?)"#|"(?P<plain>[^"]*)"|(?P<name>[A-Za-z]+)')


def swift_patterns():
    """name -> pattern, with every `static let` before the first function put together."""
    source = SWIFT.read_text(encoding="utf-8").split("private static func", 1)[0]
    source = re.sub(r"^\s*///.*$", "", source, flags=re.M)
    out = {}
    for part in source.split("private static let ")[1:]:
        name, value = re.split(r"\s=\s+", part, maxsplit=1)
        value = value.strip().rstrip("}").strip()
        if value.isdigit():
            out[name] = int(value)
            continue
        value = value.removeprefix("regex(")
        out[name] = "".join(
            out[m["name"]] if m["name"] else m["raw"] if m["raw"] is not None else m["plain"]
            for m in _TOKEN.finditer(value))
    return out


def python_patterns():
    out = {}
    for name, value in vars(anchor).items():
        if re.fullmatch(r"_[A-Z][A-Z_]*", name):
            first, *rest = name.strip("_").lower().split("_")
            value = value.pattern if isinstance(value, re.Pattern) else value
            out[first + "".join(w.title() for w in rest)] = value
    return out


class AnchorParity(unittest.TestCase):
    def test_same_patterns(self):
        swift, python = swift_patterns(), python_patterns()
        self.assertGreater(len(python), 15)
        self.assertEqual(set(swift), set(python))
        for name, pattern in python.items():
            if isinstance(pattern, str):
                pattern = pattern.replace(r"[^\W_]", r"[\p{L}\p{N}]")
                if name in ANCHORED:  # Python anchors these with match()
                    self.assertTrue(swift[name].startswith(r"\G"), name)
                    swift[name] = swift[name].removeprefix(r"\G")
            with self.subTest(name):
                self.assertEqual(swift[name], pattern)


if __name__ == "__main__":
    unittest.main()
