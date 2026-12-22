import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SWIFT = ROOT / "DocumentCore/Sources/DocumentText/PageLimits.swift"
PROXY = ROOT / "proxy/brevhjelp_proxy/request.py"
# Swift constant in PageLimits -> proxy constant
PAIRS = {"maxCharacters": "MAX_TEXT_CHARS", "maxBodyBytes": "MAX_BODY_BYTES",
         "hardCap": "MAX_PAGES"}


def constant(path, pattern):
    """The one integer that `pattern` gives in the file; None when absent or not unique."""
    found = re.findall(pattern + r" = ([0-9_]+)$", path.read_text(encoding="utf-8"), re.MULTILINE)
    return int(found[0]) if len(found) == 1 else None


class RequestLimitsTests(unittest.TestCase):
    """The app must never build a request that the proxy refuses for its size."""

    def test_app_and_proxy_limits_are_equal(self):
        for swift, proxy in PAIRS.items():
            with self.subTest(swift):
                expected = constant(PROXY, "^" + proxy)
                self.assertIsNotNone(expected, f"{proxy} not found in request.py")
                self.assertEqual(constant(SWIFT, "static let " + swift), expected)


if __name__ == "__main__":
    unittest.main()
