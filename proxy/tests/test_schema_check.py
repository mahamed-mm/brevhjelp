import copy
import json
import pathlib
import unittest

import jsonschema

from brevhjelp_proxy.contract import SCHEMA
from brevhjelp_proxy.schema_check import SUPPORTED_KEYWORDS, minimal_low_confidence, validate

CANARY = "CANARY-7Q4Z-NOT-LETTER"


def expected_outputs():
    root = pathlib.Path(__file__).resolve().parents[2] / "evals" / "letters"
    out = []
    for path in sorted(root.glob("L[0-9][0-9]-*.md")):
        text = path.read_text(encoding="utf-8")
        heading = text.find("## Expected output")
        start = text.find("```json\n", heading) + len("```json\n")
        end = text.find("\n```", start)
        out.append((path.name, json.loads(text[start:end])))
    return out


def keywords(node, in_names=False):
    """Every schema keyword used; property and definition names are not keywords."""
    found = set()
    if isinstance(node, dict):
        for key, sub in node.items():
            if in_names:
                found |= keywords(sub)
            else:
                found.add(key)
                found |= keywords(sub, key in ("properties", "$defs"))
    elif isinstance(node, list):
        for sub in node:
            found |= keywords(sub)
    return found


def mutate(kind, obj):
    obj = copy.deepcopy(obj)
    if kind == 0:
        obj["sender_key"] = "not-a-key"
    elif kind == 1:
        obj["extra_key"] = 1
    elif kind == 2:
        del obj["contact"]
    elif kind == 3:
        obj["sender_source_quote"] = "x" * 401
    elif kind == 4:
        obj["summary_en"] = 5
    elif kind == 5:
        obj["confidence"] = "low"
        obj["needs_human_help"] = False
    else:
        obj["summary_en"] += " See https://example.com now"
    return obj


class SchemaCheckTests(unittest.TestCase):
    def test_schemaUsesOnlySupportedKeywords(self):
        self.assertEqual(keywords(SCHEMA) - SUPPORTED_KEYWORDS, set())

    def test_expectedOutputsValidate(self):
        outputs = expected_outputs()
        self.assertEqual(len(outputs), 20)
        for name, obj in outputs:
            with self.subTest(name):
                self.assertEqual(validate(obj), [])

    def test_minimalLowConfidenceValidates(self):
        self.assertEqual(validate(minimal_low_confidence()), [])
        low = minimal_low_confidence()
        self.assertEqual(
            (low["schema_version"], low["confidence"], low["needs_human_help"],
             low["confidence_reasons"], low["original_language_detected"]),
            ("1.0", "low", True, ["schema_invalid"], "unknown"))

    def test_minimalLowConfidenceIsFresh(self):
        first = minimal_low_confidence()
        first["what_to_do"].append("x")
        first["contact"]["phone"] = "1"
        self.assertEqual(minimal_low_confidence()["what_to_do"], [])
        self.assertIsNone(minimal_low_confidence()["contact"]["phone"])

    def test_errorsAreContentFree(self):
        obj = copy.deepcopy(expected_outputs()[0][1])
        obj["summary_en"] = CANARY * 40
        obj["sender_key"] = CANARY
        obj[CANARY] = CANARY
        errors = validate(obj)
        self.assertIn("/summary_en: maxLength", errors)
        self.assertIn("/sender_key: enum", errors)
        self.assertIn("/: additionalProperties", errors)
        for error in errors:
            self.assertNotIn("CANARY", error)

    def test_errorPointersAndKeywords(self):
        obj = copy.deepcopy(expected_outputs()[0][1])
        del obj["contact"]
        obj["what_to_do"] = [{"text_so": "a"}]
        errors = validate(obj)
        self.assertIn("/contact: required", errors)
        self.assertIn("/what_to_do/0/text_nb_easy: required", errors)
        self.assertEqual(validate([]), ["/: type"])

    def test_trailingNewlineFailsAnchoredPattern(self):
        obj = copy.deepcopy(expected_outputs()[0][1])
        obj["letter_date"] = "2027-01-21\n"
        self.assertTrue(any(e.startswith("/letter_date") for e in validate(obj)))
        obj["letter_date"] = "2027-01-21"
        self.assertEqual(validate(obj), [])

    def test_booleansAreNotNumbers(self):
        obj = copy.deepcopy(expected_outputs()[0][1])
        obj["needs_human_help"] = 1
        self.assertIn("/needs_human_help: type", validate(obj))
        obj = copy.deepcopy(expected_outputs()[0][1])
        obj["schema_version"] = True
        self.assertIn("/schema_version: const", validate(obj))
        obj["schema_version"] = 1.0
        self.assertIn("/schema_version: const", validate(obj))

    def test_lengthCountsCodePoints(self):
        obj = copy.deepcopy(expected_outputs()[0][1])
        obj["summary_en"] = "\U0001F600" * 700
        self.assertEqual(validate(obj), [])
        obj["summary_en"] = "\U0001F600" * 701
        self.assertIn("/summary_en: maxLength", validate(obj))

    def test_crossCheckWithJsonschema(self):
        reference = jsonschema.Draft202012Validator(SCHEMA)
        outputs = [obj for _, obj in expected_outputs()]
        corpus = list(outputs)
        corpus += [mutate(i % 7, outputs[i % 20]) for i in range(40)]
        self.assertEqual(len(corpus), 60)
        invalid = 0
        for index, obj in enumerate(corpus):
            with self.subTest(index):
                expected = reference.is_valid(obj)
                self.assertEqual(validate(obj) == [], expected)
                invalid += not expected
        self.assertGreaterEqual(invalid, 35)


if __name__ == "__main__":
    unittest.main()
