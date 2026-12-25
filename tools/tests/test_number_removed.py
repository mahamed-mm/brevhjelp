import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SWIFT = ROOT / "DocumentCore/Sources/LetterSchema/NumberRemoved.swift"
PROXY = ROOT / "proxy/brevhjelp_proxy/scans.py"


def constant(path, pattern):
    """The one string that `pattern` gives in the file; None when absent or not unique."""
    found = re.findall(pattern + r' = "([^"]+)"$', path.read_text(encoding="utf-8"), re.MULTILINE)
    return found[0] if len(found) == 1 else None


class NumberRemovedTests(unittest.TestCase):
    """The app translates the mark only when it is exactly the one the proxy writes (P30)."""

    def test_app_and_proxy_write_the_same_mark(self):
        expected = constant(PROXY, "^NUMBER_REMOVED")
        self.assertIsNotNone(expected, "NUMBER_REMOVED not found in scans.py")
        self.assertEqual(constant(SWIFT, "static let token"), expected)


if __name__ == "__main__":
    unittest.main()
