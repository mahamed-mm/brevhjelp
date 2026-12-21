"""Advice, frame-phrase, URL and digit scans (docs/ai-pipeline.md 9, P10 e, f, f2).

Rulings: R2 (which prompt phrases are scanned), R9 (URL scan fields), R10 (digit runs),
R11 (normalised, whole-phrase matching). Every blanked object is checked against
schema 1.0.
"""
import copy
import unittest

from brevhjelp_proxy import scans
from brevhjelp_proxy.scans import advice_hits, blank_digits, forbidden_phrases, url_hits
from brevhjelp_proxy.schema_check import validate

from tests.test_verify import base, item

NB_ITEM = "Brevet sier at du må sende meldekort hver 14. dag."
EN_ITEM = "The letter says you must send a report card every 14 days."
QUOTE = "Du må sende meldekort hver 14. dag."
# Never-valid prefix 010203 123 (constraints: committed ID-like strings).
RUN_11 = "010203 12345"
RUN_10 = "010203 1234"


def framed(**changes):
    """A schema-valid explanation whose what_to_do item carries both frame phrases."""
    entry = item(QUOTE)
    entry.update(text_nb_easy=NB_ITEM, text_en=EN_ITEM)
    e = base(what_to_do=[entry])
    e.update(changes)
    return e


def with_item(**texts):
    entry = item(QUOTE)
    entry.update(text_nb_easy=NB_ITEM, text_en=EN_ITEM)
    entry.update(texts)
    return framed(what_to_do=[entry])


class ForbiddenPhrases(unittest.TestCase):
    def test_nb_list(self):
        nb = forbidden_phrases("nb")
        self.assertIn("du bør", nb)
        self.assertIn("sørg for", nb)
        self.assertIn("du har krav på", nb)  # "(unless ... verbatim quote)" is kept
        self.assertIn("du vil ikke få", nb)  # wrapped across two prompt lines
        self.assertEqual(len(nb), 19)  # a prompt edit that drops a phrase is caught
        for instruction in ("klag", "søk", "betal"):
            self.assertNotIn(instruction, nb)

    def test_en_list(self):
        en = forbidden_phrases("en")
        self.assertIn("you should", en)
        self.assertIn("you are entitled to", en)
        self.assertIn("in my opinion", en)
        # "(as your voice)" and the "appeal" / "pay" / "apply" instruction group.
        for excluded in ("you need to", "appeal", "pay", "apply"):
            self.assertNotIn(excluded, en)
        self.assertEqual(len(en), 15)

    def test_so_list(self):
        so = forbidden_phrases("so")
        self.assertIn("waa inaad", so)
        self.assertIn("xusuusnow inaad", so)
        self.assertEqual(len(so), 10)

    def test_lists_do_not_leak_into_each_other(self):
        self.assertNotIn("you should", forbidden_phrases("nb"))
        self.assertNotIn("du bør", forbidden_phrases("en"))
        self.assertNotIn("waa inaad", forbidden_phrases("en"))

    def test_unknown_language(self):
        with self.assertRaises(ValueError):
            forbidden_phrases("ar")

    def test_empty_extraction_raises(self):
        with self.assertRaises(RuntimeError):
            scans._extract_lists("Norwegian (bokmål), forbidden:\n  nothing quoted\n")
        with self.assertRaises(RuntimeError):
            scans._extract_lists("no lists at all")


class AdviceHits(unittest.TestCase):
    def hits(self, e, somali_confirmed=False):
        return advice_hits(e, somali_confirmed=somali_confirmed)

    def test_clean_object_has_no_hits(self):
        self.assertEqual(self.hits(framed()), [])

    def test_en_summary_you_should(self):
        e = framed(summary_en="This letter is from NAV. You should send the form.")
        self.assertEqual(self.hits(e), ["/summary_en"])

    def test_letter_says_you_can_complain_is_not_a_hit(self):
        e = framed(summary_en="The letter says you can complain within 6 weeks.",
                   summary_nb_easy="Brevet sier at du kan klage innen 6 uker.")
        self.assertEqual(self.hits(e), [])

    def test_case_and_whitespace_normalised(self):
        e = framed(summary_nb_easy="Du\u00a0Bør sende skjemaet.")
        self.assertEqual(self.hits(e), ["/summary_nb_easy"])

    def test_phrase_needs_word_boundaries(self):
        e = framed(summary_nb_easy="Det er utrolig mye tekst i brevet.")
        self.assertEqual(self.hits(e), [])
        e = framed(summary_nb_easy="Det er trolig riktig.")
        self.assertEqual(self.hits(e), ["/summary_nb_easy"])
        e = framed(summary_nb_easy="Det er trolig.")  # punctuation is a boundary
        self.assertEqual(self.hits(e), ["/summary_nb_easy"])

    def test_every_active_list_on_every_field(self):
        # Advice in the wrong language is still advice.
        e = framed(summary_so="You should pay now.")
        self.assertEqual(self.hits(e), ["/summary_so"])

    def test_somali_list_only_when_confirmed(self):
        e = framed(summary_so="Warqaddu waxay sheegaysaa. Waa inaad bixiso.")
        self.assertEqual(self.hits(e, somali_confirmed=False), [])
        self.assertEqual(self.hits(e, somali_confirmed=True), ["/summary_so"])

    def test_item_texts_scanned(self):
        e = with_item(text_en="The letter says you should reply.")
        self.assertEqual(self.hits(e), ["/what_to_do/0/text_en"])

    def test_missing_nb_frame(self):
        e = with_item(text_nb_easy="Du må sende meldekort hver 14. dag.")
        self.assertEqual(self.hits(e), ["/what_to_do/0/text_nb_easy"])

    def test_missing_en_frame(self):
        e = with_item(text_en="Send a report card every 14 days.")
        self.assertEqual(self.hits(e), ["/what_to_do/0/text_en"])

    def test_all_frame_phrases_accepted(self):
        e = with_item(text_nb_easy="Brevet ber deg om å sende meldekort.",
                      text_en="The letter asks you to send a report card.")
        self.assertEqual(self.hits(e), [])

    def test_frame_phrase_must_end_at_a_word(self):
        e = with_item(text_en="The letter saysx you must send a report card.")
        self.assertEqual(self.hits(e), ["/what_to_do/0/text_en"])

    def test_so_frame_not_checked(self):
        e = with_item(text_so="Dir kaarka.")
        self.assertEqual(self.hits(e, somali_confirmed=True), [])

    def test_path_reported_once(self):
        e = with_item(text_en="You should reply; you should also call.")
        self.assertEqual(self.hits(e), ["/what_to_do/0/text_en"])

    def test_paths_follow_item_index(self):
        second = item(QUOTE)
        second.update(text_nb_easy="Husk å sende meldekort.", text_en=EN_ITEM)
        e = framed()
        e["what_to_do"].append(second)
        self.assertEqual(self.hits(e), ["/what_to_do/1/text_nb_easy"])

    def test_quotes_sender_and_enums_not_scanned(self):
        e = framed(sender="Du bør AS", sender_source_quote="Du bør sende inn skjemaet")
        e["what_to_do"][0]["source_quote"] = "Husk å sende meldekort hver 14. dag."
        self.assertEqual(self.hits(e), [])

    def test_input_not_changed(self):
        e = framed(summary_en="You should reply.")
        before = copy.deepcopy(e)
        self.hits(e)
        self.assertEqual(e, before)


class UrlHits(unittest.TestCase):
    def test_clean_object_has_no_hits(self):
        # official_link.domain "nav.no" and contact fields are never scanned (R9).
        e = framed(contact={"phone": None, "email": "post@eksempel.no",
                            "source_quote": "skriv til post@eksempel.no for spørsmål"})
        self.assertEqual(url_hits(e), [])

    def test_www_in_nb_summary(self):
        e = framed(summary_nb_easy="Les mer på www.nav.no i dag.")
        self.assertEqual(url_hits(e), ["/summary_nb_easy"])

    def test_scheme(self):
        e = with_item(text_en="The letter says you can read https://eksempel.invalid/x.")
        self.assertEqual(url_hits(e), ["/what_to_do/0/text_en"])

    def test_bare_domains_case_insensitive(self):
        for domain in ("NAV.NO", "eksempel.se", "eksempel.dk", "eksempel.eu", "eks-empel.com"):
            with self.subTest(domain=domain):
                e = framed(summary_en=f"The letter names {domain} here.")
                self.assertEqual(url_hits(e), ["/summary_en"])

    def test_sender_scanned(self):
        e = framed(sender="Eksempel.no AS")
        self.assertEqual(url_hits(e), ["/sender"])

    def test_null_sender_skipped(self):
        self.assertEqual(url_hits(framed(sender=None)), [])

    def test_invisible_character_does_not_hide_a_domain(self):
        e = framed(summary_en="The letter names nav\u200b.no here.")
        self.assertEqual(url_hits(e), ["/summary_en"])

    def test_quotes_not_scanned(self):
        e = framed(sender_source_quote="Les mer på www.nav.no")
        e["what_to_do"][0]["source_quote"] = "Se https://www.nav.no for mer."
        self.assertEqual(url_hits(e), [])

    def test_order_sender_then_summaries_then_items(self):
        e = with_item(text_en="The letter says www.x.no")
        e.update(sender="x.no", summary_en="See x.no.")
        self.assertEqual(url_hits(e), ["/sender", "/summary_en", "/what_to_do/0/text_en"])


class BlankDigits(unittest.TestCase):
    def test_eleven_digit_run_in_summary(self):
        e = framed(summary_en=f"The letter gives the number {RUN_11} for the case.")
        out, blanked = blank_digits(e)
        self.assertTrue(blanked)
        self.assertEqual(out["summary_en"], "The letter gives the number [number removed] for the case.")
        self.assertEqual(out["confidence_reasons"], ["digits_blanked"])
        self.assertEqual(out["confidence"], "high")  # confidence is not changed
        self.assertEqual(validate(out), [])

    def test_quote_untouched(self):
        e = framed(sender_source_quote=f"NAV Arbeid og ytelser {RUN_11}")
        e["what_to_do"][0]["source_quote"] = f"Saksnummer {RUN_11} gjelder."
        out, blanked = blank_digits(e)
        self.assertFalse(blanked)
        self.assertEqual(out, e)

    def test_item_texts(self):
        e = with_item(text_so=f"Lambarka {RUN_10}.", text_nb_easy=f"Brevet sier at KID er {RUN_10}.")
        out, blanked = blank_digits(e)
        self.assertTrue(blanked)
        self.assertEqual(out["what_to_do"][0]["text_so"], "Lambarka [number removed].")
        self.assertEqual(out["what_to_do"][0]["text_nb_easy"], "Brevet sier at KID er [number removed].")
        self.assertEqual(out["what_to_do"][0]["text_en"], EN_ITEM)

    def test_separators(self):
        for run in ("0102031234", "010203.1234", "0102-0312-34", "01/02/03/1234", "0 1 0 2 0 3 1 2 3 4"):
            with self.subTest(run=run):
                out, blanked = blank_digits(framed(summary_en=f"Number {run} here."))
                self.assertTrue(blanked)
                self.assertEqual(out["summary_en"], "Number [number removed] here.")

    def test_unicode_separators_are_caught(self):
        runs = {
            "NBSP": "010203\u00a012345",
            "narrow NBSP": "010203\u202f12345",
            "tab": "010203\t12345",
            "en dash": "010203\u201312345",
            "em dash": "010203\u201412345",
            "minus sign": "010203\u221212345",
            "hyphen U+2010": "010203\u201012345",
            "ZWSP inside a group": "0102\u200b03 12345",
            "soft hyphen": "010203\u00ad12345",
            "invisibles around a separator": "010203\u200b \ufeff12345",
            "invisibles only": "0\u200c1\u200d0203\u00ad\u00ad12345",
        }
        for label, run in runs.items():
            with self.subTest(separator=label):
                out, blanked = blank_digits(framed(summary_en=f"Number {run} here."))
                self.assertTrue(blanked)
                self.assertEqual(out["summary_en"], "Number [number removed] here.")

    def test_two_separators_in_a_row_break_the_run(self):
        for text in ("Number 01020  312345 here.", "Number 01020\u00a0 312345 here.",
                     "Number 01020-.312345 here."):
            with self.subTest(text=text):
                e = framed(summary_en=text)
                out, blanked = blank_digits(e)
                self.assertFalse(blanked)
                self.assertEqual(out, e)

    def test_many_invisibles_without_a_run_are_fast(self):
        # Each gap splits one way, so a near-miss does not backtrack exponentially.
        text = ("1" + "\u200b" * 60) * 9 + "x"
        out, blanked = blank_digits(framed(summary_so=text))
        self.assertFalse(blanked)

    def test_short_runs_kept(self):
        kept = (
            "Ring 12 34 56 78 for spørsmål.",       # phone, 8 digits
            "Du får 1 180 kroner fra 01.12.2026.",  # amount and date
            "Number 010203 123 here.",              # 9 digits
            "Number 01020  31234 here.",            # two spaces break the run
            "Number 01020, 31234 here.",            # comma is not a separator
            "Fra 01.12.2026 til 31.12.2026.",
        )
        for text in kept:
            with self.subTest(text=text):
                e = framed(summary_nb_easy=text)
                out, blanked = blank_digits(e)
                self.assertFalse(blanked)
                self.assertEqual(out, e)

    def test_non_ascii_digits_not_counted(self):
        e = framed(summary_en="Number \u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669 here.")
        self.assertFalse(blank_digits(e)[1])

    def test_trailing_separator_kept(self):
        out, _ = blank_digits(framed(summary_en=f"Number {RUN_10}. Next."))
        self.assertEqual(out["summary_en"], "Number [number removed]. Next.")

    def test_several_runs(self):
        out, _ = blank_digits(framed(summary_en=f"A {RUN_10} and B {RUN_11}."))
        self.assertEqual(out["summary_en"], "A [number removed] and B [number removed].")

    def test_result_never_exceeds_max_length(self):
        text = "The letter says " + "x" * (200 - 16 - len(RUN_10)) + RUN_10
        self.assertEqual(len(text), 200)
        e = with_item(text_en=text)
        self.assertEqual(validate(e), [])
        out, blanked = blank_digits(e)
        self.assertTrue(blanked)
        result = out["what_to_do"][0]["text_en"]
        self.assertLessEqual(len(result), 200)
        self.assertNotIn("010203", result)
        self.assertEqual(validate(out), [])

        summary = "y" * (700 - len(RUN_10)) + RUN_10
        out, _ = blank_digits(framed(summary_so=summary))
        self.assertLessEqual(len(out["summary_so"]), 700)
        self.assertEqual(validate(out), [])

    def test_cut_never_splits_a_token(self):
        # After blanking, the token spans 185..201 and the cut would fall at 199.
        prefix = "The letter says " + "x" * (185 - 16)
        text = prefix + RUN_10 + " end"
        self.assertEqual(len(text), 200)
        out, _ = blank_digits(with_item(text_en=text))
        self.assertEqual(out["what_to_do"][0]["text_en"], prefix + "…")
        self.assertEqual(validate(out), [])

    def test_cut_keeps_a_whole_token_before_the_limit(self):
        text = "The letter says " + RUN_10 + " " + "z" * (200 - 16 - 11 - 1)
        self.assertEqual(len(text), 200)
        out, _ = blank_digits(with_item(text_en=text))
        result = out["what_to_do"][0]["text_en"]
        self.assertTrue(result.startswith("The letter says [number removed] z"))
        self.assertEqual(len(result), 200)
        self.assertTrue(result.endswith("…"))

    def test_reason_added_once_and_input_unchanged(self):
        e = framed(summary_en=f"A {RUN_10}.", summary_nb_easy=f"B {RUN_10}.",
                   confidence_reasons=["digits_blanked"])
        before = copy.deepcopy(e)
        out, _ = blank_digits(e)
        self.assertEqual(out["confidence_reasons"], ["digits_blanked"])
        self.assertEqual(e, before)


if __name__ == "__main__":
    unittest.main()
