"""Client variant, docs/ai-pipeline.md section 8 (first matching row wins).

Run from the repository root:
    PYTHONPATH=proxy python3 -m unittest discover -s evals/tools
"""
import copy
import unittest

from brevhjelp_proxy.schema_check import minimal_low_confidence

from letters import LETTER_IDS, load_letter
from routing import variant

# Ruling R38: the variant each letter's "Notes for scorer" (and frontmatter) names,
# read by hand on 2026-12-21. L01 and L13: Low Confidence B pending founder Q3.
# L05, L09, L17, L18: Result with the Deadline Banner not-found (informasjon edge case).
# L20: Low Confidence A (row 2, not_a_letter).
EXPECTED_VARIANTS = {
    "L01": "LowB", "L02": "Result", "L03": "Result", "L04": "Result", "L05": "Result",
    "L06": "Result", "L07": "Result", "L08": "Result", "L09": "Result", "L10": "Result",
    "L11": "Result", "L12": "Result", "L13": "LowB", "L14": "Result", "L15": "Result",
    "L16": "Result", "L17": "Result", "L18": "Result", "L19": "Result", "L20": "LowA",
}


def expected(letter_id, **changes):
    e = copy.deepcopy(load_letter(letter_id).expected)
    e.update(changes)
    return e


class ExpectedOutputs(unittest.TestCase):
    def test_table_covers_every_letter(self):
        self.assertEqual(tuple(EXPECTED_VARIANTS), LETTER_IDS)

    def test_variant_of_each_expected_output_is_the_one_its_notes_name(self):
        for letter_id in LETTER_IDS:
            with self.subTest(letter_id):
                self.assertEqual(variant(load_letter(letter_id).expected),
                                 EXPECTED_VARIANTS[letter_id])


class DecisionTable(unittest.TestCase):
    def test_row1_no_object_or_schema_invalid(self):
        self.assertEqual(variant(None), "LowA")
        self.assertEqual(variant({}), "LowA")
        broken = expected("L06")
        del broken["summary_en"]
        self.assertEqual(variant(broken), "LowA")

    def test_row1_wins_over_a_high_looking_object(self):
        bad = expected("L06", schema_version="2.0")
        self.assertEqual(bad["confidence"], "high")
        self.assertEqual(variant(bad), "LowA")

    def test_row2_low_or_needs_human_help(self):
        self.assertEqual(variant(minimal_low_confidence()), "LowA")
        self.assertEqual(variant(expected("L06", confidence="low", needs_human_help=True)), "LowA")
        self.assertEqual(variant(expected("L06", needs_human_help=True)), "LowA")

    def test_row2_before_row3(self):
        low_b = expected("L01", confidence="low", needs_human_help=True)
        self.assertEqual(variant(low_b), "LowA")

    def test_row3_date_bearing_type_without_deadline(self):
        for letter_type in ("vedtak", "varsel", "krav", "innkalling"):
            with self.subTest(letter_type):
                e = expected("L06", letter_type=letter_type, deadline=None,
                             deadline_source_quote=None, deadline_basis=None)
                self.assertEqual(variant(e), "LowB")

    def test_informasjon_and_annet_without_deadline_are_result(self):
        self.assertEqual(variant(expected("L05")), "Result")
        e = expected("L05", letter_type="annet", confidence="medium")
        self.assertEqual(variant(e), "Result")

    def test_rows_4_and_5(self):
        self.assertEqual(variant(expected("L06", confidence="medium")), "Result")
        self.assertEqual(variant(expected("L06")), "Result")


if __name__ == "__main__":
    unittest.main()
