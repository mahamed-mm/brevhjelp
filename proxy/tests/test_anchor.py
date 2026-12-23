"""The start of a counted deadline (docs/ai-pipeline.md 7.2), from the vectors shared with Swift."""
import json
import pathlib
import unittest

from brevhjelp_proxy.anchor import starts_at_letter_date

VECTORS = pathlib.Path(__file__).resolve().parents[2] / "evals" / "deadline-anchor-vectors.json"


class AnchorVectors(unittest.TestCase):
    def test_vectors(self):
        vectors = json.loads(VECTORS.read_text(encoding="utf-8"))
        self.assertEqual(len(vectors), 116)
        for v in vectors:
            with self.subTest(v["id"]):
                self.assertEqual(
                    starts_at_letter_date(v["quote"], v["text"]), v["expected"] == "pass")


if __name__ == "__main__":
    unittest.main()
