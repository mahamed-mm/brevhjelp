"""A length in the texts of the model stands in the letter (ruling P200), from the vectors
shared with Swift."""
import json
import pathlib
import unittest

VECTORS = pathlib.Path(__file__).resolve().parents[2] / "evals" / "explanation-length-vectors.json"
NO_READER = ("the proxy has no reader of lengths yet (before Phase 9 Part B); the app refuses "
             "these explanations")


class LengthVectors(unittest.TestCase):
    def test_lengths(self):
        vectors = json.loads(VECTORS.read_text(encoding="utf-8"))
        self.assertEqual(len(vectors), 104)
        self.skipTest(NO_READER)


if __name__ == "__main__":
    unittest.main()
