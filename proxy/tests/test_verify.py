"""Quote verification (docs/ai-pipeline.md 7.2); mirrors QuoteGuardTests.swift.

Every result is checked against schema 1.0: a failure action must never leave an
invalid object.
"""
import copy
import json
import pathlib
import unittest

from brevhjelp_proxy.contract import SCHEMA
from brevhjelp_proxy.postprocess import pair_link
from brevhjelp_proxy.schema_check import validate
from brevhjelp_proxy.verify import PROXY_REASONS, add_reason, verify

VECTORS = pathlib.Path(__file__).resolve().parents[2] / "evals" / "sender-phone-vectors.json"

LETTER = (
    "NAV Arbeid og ytelser\nDato: 10.12.2026\nFødselsnummer: [ID number removed]\n"
    "Vedtak om dagpenger\n"
    "Du må betale innen 20.12.2026 ellers følger det kostnader.\n"
    "Klagefristen er 6 uker fra dato. Vennligst ring oss på 55 55 33 33 eller skriv til\n"
    "post@eksempel.no for spørsmål. Du må sende meldekort hver 14. dag."
)

TWO_PAGES = LETTER.replace("\nKlagefristen", "\n\u2014 Page 2 \u2014\nKlagefristen")

MELDEKORT = "Du må sende meldekort hver 14. dag."
ANCHORED_QUOTE = "Klagefristen er 6 uker fra dato."
PHONE_QUOTE = "ring oss på 55 55 33 33 eller"


def item(quote):
    return {"text_so": "so", "text_nb_easy": "nb", "text_en": "en", "source_quote": quote,
            "uncertain": False}


def base(**changes):
    e = {
        "schema_version": "1.0",
        "sender": "NAV Arbeid og ytelser",
        "sender_key": "nav",
        "sender_source_quote": "NAV Arbeid og ytelser",
        "letter_type": "vedtak",
        "letter_type_source_quote": "Vedtak om dagpenger",
        "letter_date": "2026-12-10",
        "letter_date_source_quote": "Dato: 10.12.2026",
        "summary_so": "so",
        "summary_nb_easy": "nb",
        "summary_en": "en",
        "deadline": "2026-12-20",
        "deadline_source_quote": "Du må betale innen 20.12.2026 ellers",
        "deadline_basis": "absolute",
        "what_to_do": [item(MELDEKORT)],
        "contact": {"phone": "+47 55 55 33 33", "email": None, "source_quote": PHONE_QUOTE},
        "official_link": {"domain": "nav.no", "url": None},
        "confidence": "high",
        "confidence_reasons": [],
        "uncertain_fields": [],
        "needs_human_help": False,
        "original_language_detected": "nb",
    }
    e.update(changes)
    return e


def letters():
    """(name, recognised text, expected output) for L01–L20."""
    root = pathlib.Path(__file__).resolve().parents[2] / "evals" / "letters"
    out = []
    for path in sorted(root.glob("L[0-9][0-9]-*.md")):
        md = path.read_text(encoding="utf-8")
        head = "## Letter text (as recognised)\n"
        start = md.index(head) + len(head)
        end = md.index("\n## Expected output", start)
        block = md.index("```json\n", end) + len("```json\n")
        out.append((path.name, md[start:end], json.loads(md[block:md.index("\n```", block)])))
    return out


class VerifyCase(unittest.TestCase):
    def run_verify(self, e, text=LETTER):
        before = copy.deepcopy(e)
        result, failures = verify(e, text)
        self.assertEqual(e, before, "verify mutated its input")
        self.assertIsNot(result, e)
        self.assertEqual(validate(result), [], "failure action left an invalid object")
        return result, failures

    def assert_deadline_gone(self, r):
        self.assertIsNone(r["deadline"])
        self.assertIsNone(r["deadline_basis"])
        self.assertIsNone(r["deadline_source_quote"])


class BaseCases(VerifyCase):
    def test_base_is_schema_valid_and_unchanged(self):
        self.assertEqual(validate(base()), [])
        r, n = self.run_verify(base())
        self.assertEqual(r, base())
        self.assertEqual(n, 0)

    def test_result_is_a_deep_copy(self):
        e = base()
        r, _ = verify(e, LETTER)
        r["contact"]["phone"] = None
        r["what_to_do"][0]["source_quote"] = "changed"
        self.assertEqual(e, base())

    def test_all_fixtures_stable(self):
        found = letters()
        self.assertEqual(len(found), 20)
        for name, text, expected in found:
            with self.subTest(letter=name):
                self.assertEqual(validate(expected), [])
                result, failures = self.run_verify(expected, text)
                self.assertEqual(result, expected)
                self.assertEqual(failures, 0)


class AbsoluteDeadline(VerifyCase):
    def test_date_differs(self):
        r, n = self.run_verify(base(deadline="2026-12-21"))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(r["uncertain_fields"], [])
        self.assertEqual(n, 1)

    def test_quote_not_in_text(self):
        r, n = self.run_verify(base(deadline_source_quote="Betal innen 20.12.2026 for å unngå gebyr"))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(n, 1)

    def test_quote_states_no_date(self):
        r, _ = self.run_verify(base(deadline_source_quote="ellers følger det kostnader."))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])


class AnchoredDeadline(VerifyCase):
    def anchored(self, deadline="2027-01-21", quote=ANCHORED_QUOTE, **changes):
        return base(deadline=deadline, deadline_source_quote=quote,
                    deadline_basis="relative_anchored", **changes)

    def test_correct_arithmetic_kept(self):
        r, n = self.run_verify(self.anchored())
        self.assertEqual(r, self.anchored())
        self.assertEqual(n, 0)

    def test_wrong_arithmetic(self):
        r, n = self.run_verify(self.anchored(deadline="2027-01-22"))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(r["letter_date"], "2026-12-10")
        self.assertEqual(n, 1)

    def test_no_period_in_quote(self):
        r, _ = self.run_verify(self.anchored(quote="Du må betale innen 20.12.2026 ellers"))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence"], "medium")

    def test_start_not_the_letter_date(self):
        # The arithmetic is right, but the letter never says the period starts at its date.
        for sentence in ("Klagefristen er 6 uker.", "Klagefristen er 6 uker fra du mottok vedtaket.",
                         "Vedtaket ble fattet 3. november 2026. Klagefristen er 6 uker fra dato."):
            with self.subTest(sentence):
                r, n = verify(self.anchored(quote=sentence),
                              LETTER.replace(ANCHORED_QUOTE, sentence))
                self.assertEqual(validate(r), [])
                self.assert_deadline_gone(r)
                self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
                self.assertEqual(r["confidence"], "medium")
                self.assertEqual(n, 1)

    def test_letter_date_mismatch_cascades(self):
        # The letter-date quote verifies but states 10.12, not 11.12; 11.12 + 6 weeks would
        # be 2027-01-22, so the deadline is only right if the letter date were.
        r, n = self.run_verify(self.anchored(deadline="2027-01-22", letter_date="2026-12-11"))
        self.assertIsNone(r["letter_date"])
        self.assertIsNone(r["letter_date_source_quote"])
        self.assertEqual(r["uncertain_fields"], ["letter_date"])
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(n, 2)

    def test_letter_date_quote_not_in_text_cascades(self):
        r, n = self.run_verify(self.anchored(letter_date_source_quote="Dato: 11.12.2026"))
        self.assertIsNone(r["letter_date"])
        self.assertEqual(r["uncertain_fields"], ["letter_date"])
        self.assert_deadline_gone(r)
        self.assertEqual(n, 2)


class LetterDate(VerifyCase):
    def test_mismatch_only_marks_letter_date(self):
        # R25: no quote_not_found and no cap for a failed letter date alone.
        r, n = self.run_verify(base(letter_date="2026-12-11"))
        self.assertIsNone(r["letter_date"])
        self.assertIsNone(r["letter_date_source_quote"])
        self.assertEqual(r["uncertain_fields"], ["letter_date"])
        self.assertEqual(r["confidence_reasons"], [])
        self.assertEqual(r["confidence"], "high")
        self.assertEqual(r["deadline"], "2026-12-20")
        self.assertEqual(n, 1)


class UnanchoredDeadline(VerifyCase):
    def unanchored(self, quote=ANCHORED_QUOTE, deadline=None):
        return base(deadline=deadline, deadline_source_quote=quote,
                    deadline_basis="relative_unanchored")

    def test_verified_quote_kept(self):
        r, n = self.run_verify(self.unanchored())
        self.assertEqual(r, self.unanchored())
        self.assertEqual(n, 0)

    def test_quote_not_in_text(self):
        # R25: quote, basis and deadline nulled, quote_not_found, no cap.
        r, n = self.run_verify(self.unanchored(quote="Klagefristen er seks uker fra du mottok brevet."))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "high")
        self.assertEqual(n, 1)

    def test_with_a_deadline_date(self):
        r, _ = self.run_verify(self.unanchored(deadline="2027-01-21"))
        self.assert_deadline_gone(r)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "high")


class ContactChecks(VerifyCase):
    def assert_contact_gone(self, r):
        self.assertEqual(r["contact"], {"phone": None, "email": None, "source_quote": None})
        self.assertEqual(r["confidence_reasons"], ["no_contact", "quote_not_found"])
        self.assertEqual(r["confidence"], "medium")

    def test_phone_digits_absent(self):
        r, n = self.run_verify(base(contact={"phone": "+47 55 55 33 34", "email": None,
                                             "source_quote": PHONE_QUOTE}))
        self.assert_contact_gone(r)
        self.assertEqual(n, 1)

    def test_phone_separators_ignored(self):
        e = base(contact={"phone": "+47 (55) 55-33-33", "email": None, "source_quote": PHONE_QUOTE})
        r, n = self.run_verify(e)
        self.assertEqual(r, e)
        self.assertEqual(n, 0)

    def test_country_code_0047_not_stripped(self):
        r, _ = self.run_verify(base(contact={"phone": "0047 55 55 33 33", "email": None,
                                             "source_quote": PHONE_QUOTE}))
        self.assert_contact_gone(r)

    def test_email_absent(self):
        r, n = self.run_verify(base(contact={"phone": None, "email": "kontakt@eksempel.no",
                                             "source_quote": "skriv til post@eksempel.no for"}))
        self.assert_contact_gone(r)
        self.assertEqual(n, 1)

    def test_email_case_insensitive(self):
        e = base(contact={"phone": None, "email": "Post@Eksempel.no",
                          "source_quote": "skriv til post@eksempel.no for"})
        r, n = self.run_verify(e)
        self.assertEqual(r, e)
        self.assertEqual(n, 0)

    def test_contact_quote_not_in_text(self):
        r, _ = self.run_verify(base(contact={"phone": "55 55 33 33", "email": None,
                                             "source_quote": "ring oss på 55 55 33 33 i dag"}))
        self.assert_contact_gone(r)

    def test_empty_contact_untouched(self):
        e = base(contact={"phone": None, "email": None, "source_quote": None})
        r, n = self.run_verify(e)
        self.assertEqual(r, e)
        self.assertEqual(n, 0)


class SenderPhoneVectors(unittest.TestCase):
    """The name, the number and the link the letter proves, from the vectors shared with Swift."""

    def test_vectors(self):
        vectors = json.loads(VECTORS.read_text(encoding="utf-8"))
        self.assertEqual(len(vectors), 293)
        nothing = dict.fromkeys((
            "sender", "sender_source_quote", "letter_type_source_quote", "letter_date",
            "letter_date_source_quote", "deadline", "deadline_source_quote", "deadline_basis"))
        for v in vectors:
            with self.subTest(v["id"]):
                contact = {"phone": None, "email": None, "source_quote": None}
                e = base(**nothing, what_to_do=[], contact=contact)
                if v["field"] == "sender":
                    e.update(sender=v["value"], sender_source_quote=v["quote"])
                elif v["field"] == "link":
                    e.update(sender=v["value"], sender_source_quote=v["quote"],
                             sender_key=v["sender_key"],
                             official_link={"domain": v["domain"], "url": None})
                    out, dropped = pair_link(verify(e, v["text"])[0])
                    self.assertEqual(not dropped, v["expected"] == "pass")
                    self.assertEqual(out["official_link"]["domain"], None if dropped else v["domain"])
                    self.assertEqual("link_dropped" in out["confidence_reasons"], dropped)
                    continue
                else:
                    e["contact"] = {"phone": v["value"], "email": None, "source_quote": v["quote"]}
                r, failures = verify(e, v["text"])
                self.assertEqual(r == e, v["expected"] == "pass")
                self.assertEqual(failures, 0 if v["expected"] == "pass" else 1)


class WhatToDo(VerifyCase):
    def test_item_quote_absent_removed(self):
        # R25: removal adds quote_not_found with no cap.
        r, n = self.run_verify(base(what_to_do=[item(MELDEKORT), item("Ring oss i morgen tidlig")]))
        self.assertEqual(r["what_to_do"], [item(MELDEKORT)])
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "high")
        self.assertEqual(n, 1)

    def test_all_items_removed(self):
        r, n = self.run_verify(base(what_to_do=[item("Ring oss i morgen tidlig"),
                                                item("Send klagen til oss i dag")]))
        self.assertEqual(r["what_to_do"], [])
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(n, 2)


class SenderAndType(VerifyCase):
    def test_sender_quote_absent(self):
        r, n = self.run_verify(base(sender_source_quote="Helse og omsorgsetaten"))
        self.assertIsNone(r["sender_source_quote"])
        self.assertEqual(r["sender"], "NAV Arbeid og ytelser")
        self.assertEqual(r["uncertain_fields"], ["sender"])
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(n, 1)

    def test_sender_name_not_in_quote(self):
        # Exactly what a quote that is not in the letter does.
        r, n = self.run_verify(base(sender="NAV", sender_source_quote="Arbeid og ytelser"))
        self.assertIsNone(r["sender_source_quote"])
        self.assertEqual(r["sender"], "NAV")
        self.assertEqual(r["uncertain_fields"], ["sender"])
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(n, 1)

    def test_no_sender_or_no_quote_untouched(self):
        # A quote without a name claims no name; a name without a quote stays unproven.
        for changes in ({"sender": None}, {"sender_source_quote": None}):
            with self.subTest(changes):
                e = base(**changes)
                r, n = self.run_verify(e)
                self.assertEqual(r, e)
                self.assertEqual(n, 0)

    def test_type_quote_absent(self):
        r, n = self.run_verify(base(letter_type_source_quote="Vedtak om uføretrygd"))
        self.assertIsNone(r["letter_type_source_quote"])
        self.assertEqual(r["letter_type"], "vedtak")
        self.assertEqual(r["uncertain_fields"], ["letter_type"])
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["confidence"], "medium")
        self.assertEqual(n, 1)

    def test_reason_and_fields_not_duplicated(self):
        e = base(sender_source_quote="finnes ikke her", letter_type_source_quote="finnes heller ikke",
                 confidence_reasons=["quote_not_found"], uncertain_fields=["sender"])
        r, n = self.run_verify(e)
        self.assertEqual(r["confidence_reasons"], ["quote_not_found"])
        self.assertEqual(r["uncertain_fields"], ["sender", "letter_type"])
        self.assertEqual(n, 2)

    def test_existing_reasons_kept_in_order(self):
        e = base(sender_source_quote="finnes ikke her", confidence_reasons=["ocr_noisy"])
        r, _ = self.run_verify(e)
        self.assertEqual(r["confidence_reasons"], ["ocr_noisy", "quote_not_found"])


class BaseCheck(VerifyCase):
    """The four base conditions of 7.2 apply to every quote."""

    def test_redaction_token_fails(self):
        r, _ = self.run_verify(base(sender_source_quote="Fødselsnummer: [ID number removed]"))
        self.assertIsNone(r["sender_source_quote"])
        self.assertEqual(r["uncertain_fields"], ["sender"])

    def test_page_marker_fails(self):
        quote = "kostnader. \u2014 Page 2 \u2014 Klagefristen er 6 uker"
        r, n = self.run_verify(base(what_to_do=[item(MELDEKORT), item(quote)]), TWO_PAGES)
        self.assertEqual(r["what_to_do"], [item(MELDEKORT)])
        self.assertEqual(n, 1)

    def test_quote_on_one_page_of_two_passes(self):
        e = base(what_to_do=[item(MELDEKORT)])
        r, n = self.run_verify(e, TWO_PAGES)
        self.assertEqual(r, e)
        self.assertEqual(n, 0)

    def test_seven_characters_fail(self):
        quote = "om dagp"
        self.assertIn(quote, LETTER)
        self.assertEqual(len(quote), 7)
        r, n = self.run_verify(base(letter_type_source_quote=quote))
        self.assertIsNone(r["letter_type_source_quote"])
        self.assertEqual(n, 1)

    def test_normalised_match_passes(self):
        # Case and an NBSP differ from the text; 7.1 makes them equal.
        e = base(letter_type_source_quote="VEDTAK\u00a0OM DAGPENGER")
        r, n = self.run_verify(e)
        self.assertEqual(r, e)
        self.assertEqual(n, 0)


MODEL_REASONS = [
    "ocr_noisy", "text_too_short", "no_sender", "sender_unclear", "letter_type_unclear",
    "no_letter_date", "conflicting_dates", "relative_date_without_anchor",
]


class ReasonsCap(VerifyCase):
    """Ruling R7: confidence_reasons never exceeds the schema's 8; proxy reasons stay."""

    def test_proxy_reasons_are_schema_reasons(self):
        enum = set(SCHEMA["$defs"]["confidenceReason"]["enum"])
        self.assertLessEqual(PROXY_REASONS, enum)
        self.assertTrue(set(MODEL_REASONS).isdisjoint(PROXY_REASONS))
        self.assertEqual(SCHEMA["properties"]["confidence_reasons"]["maxItems"], 8)

    def test_reasons_cap_keeps_proxy_reasons(self):
        model = MODEL_REASONS[:7]
        e = base(confidence_reasons=list(model),
                 contact={"phone": "+47 55 55 33 34", "email": None, "source_quote": PHONE_QUOTE})
        self.assertEqual(validate(e), [])
        r, n = self.run_verify(e)
        reasons = r["confidence_reasons"]
        self.assertEqual(len(reasons), 8)
        self.assertIn("no_contact", reasons)
        self.assertIn("quote_not_found", reasons)
        self.assertEqual(reasons[:6], model[:6])
        self.assertEqual(reasons, model[:6] + ["no_contact", "quote_not_found"])
        self.assertEqual(n, 1)

    def test_add_reason_drops_last_model_reason(self):
        e = {"confidence_reasons": list(MODEL_REASONS)}
        add_reason(e, "link_dropped")
        self.assertEqual(e["confidence_reasons"], MODEL_REASONS[:7] + ["link_dropped"])

    def test_add_reason_skips_last_proxy_reason_when_dropping(self):
        e = {"confidence_reasons": MODEL_REASONS[:6] + ["quote_not_found", "no_contact"]}
        add_reason(e, "digits_blanked")
        self.assertEqual(e["confidence_reasons"],
                         MODEL_REASONS[:5] + ["quote_not_found", "no_contact", "digits_blanked"])

    def test_add_reason_no_duplicate_and_no_drop(self):
        e = {"confidence_reasons": MODEL_REASONS[:7] + ["quote_not_found"]}
        add_reason(e, "quote_not_found")
        self.assertEqual(e["confidence_reasons"], MODEL_REASONS[:7] + ["quote_not_found"])


class ConfidenceCap(VerifyCase):
    def test_high_becomes_medium(self):
        r, _ = self.run_verify(base(deadline="2026-12-21"))
        self.assertEqual(r["confidence"], "medium")

    def test_medium_and_low_unchanged(self):
        for level in ("medium", "low"):
            with self.subTest(level=level):
                r, _ = self.run_verify(base(deadline="2026-12-21", confidence=level,
                                            needs_human_help=level == "low"))
                self.assertEqual(r["confidence"], level)


if __name__ == "__main__":
    unittest.main()
