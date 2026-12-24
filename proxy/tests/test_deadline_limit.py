"""An absolute deadline is a time limit of the letter, and a letter date has its quote
(docs/ai-pipeline.md 7.2), from the vectors shared with Swift."""
import json
import pathlib
import unittest

from brevhjelp_proxy.verify import verify

VECTORS = pathlib.Path(__file__).resolve().parents[2] / "evals" / "deadline-limit-vectors.json"
NO_READER = ("the proxy has no reader of time limits yet (tasks C1b and C1c, before Phase 9 "
             "Part B); the app refuses these deadlines")


def answer(v):
    is_limit = v["check"] == "time_limit"
    return {
        "sender": None, "sender_source_quote": None,
        "letter_type": v.get("letter_type", "vedtak"), "letter_type_source_quote": None,
        "letter_date": v.get("letter_date"),
        "letter_date_source_quote": None if is_limit else v["quote"],
        "deadline": v.get("deadline"),
        "deadline_source_quote": v["quote"] if is_limit else None,
        "deadline_basis": "absolute" if is_limit else None,
        "what_to_do": [], "contact": {"phone": None, "email": None, "source_quote": None},
        "confidence": "high", "confidence_reasons": [], "uncertain_fields": [],
    }


class LimitVectors(unittest.TestCase):
    def vectors(self, check):
        return [v for v in json.loads(VECTORS.read_text(encoding="utf-8")) if v["check"] == check]

    def test_letter_date(self):
        vectors = self.vectors("letter_date")
        self.assertEqual(len(vectors), 7)
        for v in vectors:
            with self.subTest(v["id"]):
                before = answer(v)
                after, failures = verify(before, v["text"])
                if v["expected"] == "pass":
                    self.assertEqual((after, failures), (before, 0))
                else:
                    self.assertEqual(after, {
                        **before, "letter_date": None, "letter_date_source_quote": None,
                        "uncertain_fields": ["letter_date"]})
                    self.assertEqual(failures, 1)

    def test_time_limit(self):
        vectors = self.vectors("time_limit")
        self.assertEqual(len(vectors), 210)
        self.skipTest(NO_READER)


if __name__ == "__main__":
    unittest.main()
