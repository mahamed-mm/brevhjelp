"""Tests for the reference quote normaliser (docs/ai-pipeline.md 7.1).

Run from the repository root:
    python3 -m unittest evals/tools/test_normalise.py
"""
import json
import os
import sys
import unittest

_HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, _HERE)

from normalise import check_quote, normalise  # noqa: E402

VECTORS_PATH = os.path.join(_HERE, "..", "quote-normalisation-vectors.json")
MATCH_VECTORS_PATH = os.path.join(_HERE, "..", "quote-match-vectors.json")
ALLOWED_RULES = {"1", "2", "3", "4", "5", "6", "marker"}


def load_vectors():
    with open(VECTORS_PATH, encoding="utf-8") as f:
        return json.load(f)


class NormaliseVectorTests(unittest.TestCase):
    def test_vectors(self):
        for vector in load_vectors():
            with self.subTest(id=vector["id"]):
                self.assertEqual(normalise(vector["input"]), vector["expected"])

    def test_vector_file_shape(self):
        vectors = load_vectors()
        ids = [v["id"] for v in vectors]
        self.assertEqual(len(ids), len(set(ids)), "vector ids must be unique")
        for vector in vectors:
            with self.subTest(id=vector["id"]):
                self.assertEqual(set(vector), {"id", "input", "expected", "rule"})
                self.assertIn(vector["rule"], ALLOWED_RULES)


class QuoteMatchVectorTests(unittest.TestCase):
    """Quote/text pass-fail pairs for docs/ai-pipeline.md 7.2 (architecture 3.7, P4-5)."""

    @staticmethod
    def load():
        with open(MATCH_VECTORS_PATH, encoding="utf-8") as f:
            return json.load(f)

    def test_match_vectors(self):
        for vector in self.load():
            with self.subTest(id=vector["id"]):
                expected = vector["expected"] == "pass"
                self.assertEqual(check_quote(vector["text"], vector["quote"]), expected)

    def test_match_vector_file_shape(self):
        vectors = self.load()
        ids = [v["id"] for v in vectors]
        self.assertEqual(len(ids), len(set(ids)), "vector ids must be unique")
        self.assertGreaterEqual({v["expected"] for v in vectors}, {"pass", "fail"})
        for vector in vectors:
            with self.subTest(id=vector["id"]):
                self.assertEqual(set(vector), {"id", "text", "quote", "expected", "reason"})
                self.assertIn(vector["expected"], {"pass", "fail"})


if __name__ == "__main__":
    unittest.main()
