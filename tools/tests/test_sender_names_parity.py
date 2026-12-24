"""The names that prove a sender's key are the same in Python and in Swift."""
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "proxy"))
from brevhjelp_proxy.contract import ALLOWLIST  # noqa: E402
from brevhjelp_proxy.postprocess import SENDER_NAMES  # noqa: E402

SWIFT = ROOT / "DocumentCore/Sources/LetterSchema/Allowlist.swift"


def swift_names():
    """key -> names, from the cases of `names(for:)`."""
    source = SWIFT.read_text(encoding="utf-8")
    body = re.search(r"static func names\(for .*?\n  }\n", source, re.S).group()
    out = {}
    for keys, names in re.findall(r"case (\.[^:]+):\s*\[(.*?)\]", body, re.S):
        for key in keys.split(","):
            out[key.strip().removeprefix(".")] = tuple(re.findall(r'"([^"]+)"', names))
    return out


class SenderNamesParity(unittest.TestCase):
    def test_same_names(self):
        self.assertEqual({k: v for k, v in swift_names().items() if v}, SENDER_NAMES)

    def test_every_key_with_a_link_has_names(self):
        linked = {s for entry in ALLOWLIST.values() if entry.url for s in entry.senders}
        self.assertEqual(set(SENDER_NAMES), linked)


if __name__ == "__main__":
    unittest.main()
