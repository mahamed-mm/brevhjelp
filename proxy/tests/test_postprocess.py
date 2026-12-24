"""Post-processing (docs/ai-pipeline.md 9, P10 c, e, g, h) and the fixture checks.

Review Focus 4 (failureActionsKeepSchemaValid): every failure action on every expected
output leaves an object that validates against schema 1.0. fixturesHaveNoScanHits:
L01-L20's expected outputs pass every scan and come back from ``finish`` unchanged
apart from the link URL the proxy fills (ruling P4: a fixture never changes without a
decision record).
"""
import copy
import unittest

from brevhjelp_proxy.contract import ALLOWLIST
from brevhjelp_proxy.postprocess import (
    NEUTRAL_EN, NEUTRAL_NB, Finished, apply_advice_fallback, finish, pair_link, strip_unknown,
)
from brevhjelp_proxy.scans import advice_hits, url_hits
from brevhjelp_proxy.schema_check import validate

from tests.test_verify import LETTER, base, letters

CANARY = "CANARY-7Q4Z-NOT-LETTER"
RUN_11 = "010203 12345"  # never-valid prefix 010203 123


def nb_framed(**changes):
    """test_verify's base with frame phrases on its what_to_do item."""
    e = base(**changes)
    for entry in e["what_to_do"]:
        entry.update(text_nb_easy="Brevet sier at du må sende meldekort.",
                     text_en="The letter says you must send a report card.")
    return e


def with_url(expl):
    """``expl`` with ``official_link.url`` filled from the allowlist, as pair_link does."""
    out = copy.deepcopy(expl)
    domain = out["official_link"]["domain"]
    out["official_link"]["url"] = ALLOWLIST[domain].url if domain is not None else None
    return out


def quote_paths(expl):
    """(container path, key) for every non-null quote in ``expl``."""
    paths = [((), k) for k in expl if k.endswith("_source_quote") and expl[k] is not None]
    if expl["contact"]["source_quote"] is not None:
        paths.append((("contact",), "source_quote"))
    paths += [(("what_to_do", i), "source_quote") for i in range(len(expl["what_to_do"]))]
    return paths


def text_paths(expl):
    """Every field path the advice and URL scans can report for ``expl``."""
    paths = ["/sender", "/summary_so", "/summary_nb_easy", "/summary_en"]
    for i in range(len(expl["what_to_do"])):
        paths += [f"/what_to_do/{i}/text_{lang}" for lang in ("so", "nb_easy", "en")]
    return paths


def at(expl, container):
    for key in container:
        expl = expl[key]
    return expl


def with_digits(s, limit):
    suffix = f" {RUN_11}"
    return s[: limit - len(suffix)] + suffix


class StripUnknown(unittest.TestCase):
    def test_valid_input_unchanged(self):
        e = base()
        self.assertEqual(strip_unknown(e), e)

    def test_extras_dropped_at_every_level(self):
        e = base()
        e["extra"] = 1
        e["contact"]["fax"] = "1"
        e["official_link"]["path"] = "/x"
        e["what_to_do"][0]["note"] = "x"
        out = strip_unknown(e)
        self.assertEqual(out, base())
        self.assertIn("extra", e)  # input not changed

    def test_result_is_a_copy(self):
        e = base()
        out = strip_unknown(e)
        out["contact"]["phone"] = None
        out["what_to_do"].clear()
        self.assertEqual(e, base())


class PairLink(unittest.TestCase):
    def test_domain_not_permitted_for_sender_is_dropped(self):
        e = base(official_link={"domain": "altinn.no", "url": None})  # sender_key nav
        out, dropped = pair_link(e)
        self.assertTrue(dropped)
        self.assertEqual(out["official_link"], {"domain": None, "url": None})
        self.assertEqual(out["confidence_reasons"], ["link_dropped"])
        self.assertEqual(validate(out), [])
        self.assertEqual(e["official_link"]["domain"], "altinn.no")  # input not changed

    def test_permitted_domain_gets_canonical_url(self):
        e = base(sender="Skatteetaten", sender_key="skatteetaten",
                 official_link={"domain": "altinn.no", "url": None})
        out, dropped = pair_link(e)
        self.assertFalse(dropped)
        self.assertEqual(out["official_link"], {"domain": "altinn.no", "url": "https://www.altinn.no/"})
        self.assertEqual(out["confidence_reasons"], [])
        self.assertEqual(validate(out), [])

    def test_model_url_replaced(self):
        e = base(official_link={"domain": "nav.no", "url": "https://www.nav.no/dagpenger"})
        out, _ = pair_link(e)
        self.assertEqual(out["official_link"]["url"], "https://www.nav.no/")

    def test_null_domain_stays_null(self):
        e = base(official_link={"domain": None, "url": "https://eksempel.invalid/"})
        out, dropped = pair_link(e)
        self.assertFalse(dropped)
        self.assertEqual(out["official_link"], {"domain": None, "url": None})
        self.assertEqual(out["confidence_reasons"], [])

    def test_key_without_url_dropped(self):
        e = base(sender_key="kommune", official_link={"domain": "kommune", "url": None})
        out, dropped = pair_link(e)
        self.assertTrue(dropped)
        self.assertEqual(out["official_link"], {"domain": None, "url": None})

    def test_unknown_or_unpaired_key_dropped(self):
        for domain in ("eksempel.no", "regjeringen.no"):
            with self.subTest(domain=domain):
                out, dropped = pair_link(base(official_link={"domain": domain, "url": None}))
                self.assertTrue(dropped)
                self.assertEqual(out["official_link"], {"domain": None, "url": None})


class AdviceFallback(unittest.TestCase):
    def test_paths_blanked_and_flags_set(self):
        e = nb_framed()
        paths = ["/summary_so", "/summary_nb_easy", "/summary_en", "/what_to_do/0/text_so",
                 "/what_to_do/0/text_nb_easy", "/what_to_do/0/text_en", "/sender"]
        out = apply_advice_fallback(e, paths)
        self.assertEqual(out["summary_so"], NEUTRAL_EN)  # until the founder sets the Somali one
        self.assertEqual(out["summary_nb_easy"], NEUTRAL_NB)
        self.assertEqual(out["summary_en"], NEUTRAL_EN)
        self.assertEqual(out["what_to_do"][0]["text_so"], NEUTRAL_EN)
        self.assertEqual(out["what_to_do"][0]["text_nb_easy"], NEUTRAL_NB)
        self.assertEqual(out["what_to_do"][0]["text_en"], NEUTRAL_EN)
        self.assertIsNone(out["sender"])
        self.assertEqual(out["confidence"], "low")
        self.assertTrue(out["needs_human_help"])
        # Without a sender there is no link either.
        self.assertEqual(out["official_link"], {"domain": None, "url": None})
        self.assertEqual(out["confidence_reasons"], ["advice_pattern_detected", "link_dropped"])
        self.assertEqual(validate(out), [])
        self.assertEqual(e, nb_framed())  # input not changed

    def test_only_given_paths_blanked(self):
        e = nb_framed()
        out = apply_advice_fallback(e, ["/summary_en"])
        self.assertEqual(out["summary_en"], NEUTRAL_EN)
        self.assertEqual(out["summary_nb_easy"], e["summary_nb_easy"])
        self.assertEqual(out["sender"], e["sender"])
        self.assertEqual(out["official_link"], e["official_link"])
        self.assertEqual(out["what_to_do"], e["what_to_do"])

    def test_neutral_sentences_pass_the_scans(self):
        out = apply_advice_fallback(nb_framed(), text_paths(nb_framed())[1:])
        # The blanked item texts carry no frame phrase; the fallback is final, so that
        # is reported, but no forbidden phrase or URL is.
        self.assertEqual([p for p in advice_hits(out, somali_confirmed=True)
                          if not p.startswith("/what_to_do/")], [])
        self.assertEqual(url_hits(out), [])

    def test_unknown_path_rejected(self):
        for path in ("/contact/phone", "/what_to_do/5/text_en", "/summary_ar", "summary_en"):
            with self.subTest(path=path):
                with self.assertRaises(ValueError):
                    apply_advice_fallback(nb_framed(), [path])


class Finish(unittest.TestCase):
    def test_clean_object(self):
        e = nb_framed()
        result = finish(e, LETTER, somali_confirmed=False)
        self.assertIsInstance(result, Finished)
        self.assertEqual(result.explanation, with_url(e))
        self.assertEqual(result.quote_failures, 0)
        self.assertEqual(result.advice_paths, [])

    def test_low_confidence_needs_human_help(self):
        # The only object that reaches step (h) breaks the schema's "low => needs help"
        # rule and nothing else, so verify's precondition (every key, every type) holds.
        e = nb_framed(confidence="low", needs_human_help=False)
        self.assertEqual(validate(e), ["/needs_human_help: const"])
        result = finish(e, LETTER, somali_confirmed=False)
        self.assertTrue(result.explanation["needs_human_help"])
        self.assertEqual(validate(result.explanation), [])

    def test_steps_applied(self):
        e = nb_framed(summary_en=f"The letter gives {RUN_11}.", deadline_source_quote=CANARY,
                      deadline=None, deadline_basis="relative_unanchored")
        self.assertEqual(validate(e), [])
        result = finish(e, LETTER, somali_confirmed=False)
        out = result.explanation
        self.assertEqual(result.quote_failures, 1)
        self.assertIsNone(out["deadline_source_quote"])
        self.assertEqual(out["summary_en"], "The letter gives [number removed].")
        self.assertEqual(out["official_link"]["url"], "https://www.nav.no/")
        self.assertEqual(out["confidence_reasons"], ["quote_not_found", "digits_blanked"])
        self.assertEqual(validate(out), [])

    def test_hits_reported_not_applied(self):
        # Schema 4.1 already rejects .no/.com/.org/.net names; the scan adds .se/.dk/.eu.
        e = nb_framed(summary_en="You should reply. See eksempel.se.",
                      summary_nb_easy="Les eksempel.se.")
        self.assertEqual(validate(e), [])
        result = finish(e, LETTER, somali_confirmed=False)
        self.assertEqual(result.advice_paths, ["/summary_en", "/summary_nb_easy"])
        self.assertEqual(result.explanation["summary_en"], e["summary_en"])
        self.assertEqual(result.explanation["confidence"], "high")

    def test_paths_index_the_returned_items(self):
        e = nb_framed()
        first = copy.deepcopy(e["what_to_do"][0])
        first["source_quote"] = CANARY  # fails verification and is removed
        second = copy.deepcopy(e["what_to_do"][0])
        second["text_en"] = "Send the report card."
        e["what_to_do"] = [first, second]
        result = finish(e, LETTER, somali_confirmed=False)
        self.assertEqual(len(result.explanation["what_to_do"]), 1)
        self.assertEqual(result.advice_paths, ["/what_to_do/0/text_en"])

    def test_input_not_changed(self):
        e = nb_framed(summary_en=f"The letter gives {RUN_11}.")
        before = copy.deepcopy(e)
        finish(e, LETTER, somali_confirmed=True)
        self.assertEqual(e, before)


class Fixtures(unittest.TestCase):
    def setUp(self):
        self.fixtures = letters()
        self.assertEqual(len(self.fixtures), 20)

    def test_fixtures_have_no_scan_hits(self):
        """fixturesHaveNoScanHits."""
        for name, text, expected in self.fixtures:
            with self.subTest(letter=name):
                self.assertEqual(validate(expected), [])
                for confirmed in (False, True):
                    self.assertEqual(advice_hits(expected, somali_confirmed=confirmed), [])
                self.assertEqual(url_hits(expected), [])
                result = finish(expected, text, somali_confirmed=True)
                self.assertEqual(result.explanation, with_url(expected))
                self.assertEqual(result.quote_failures, 0)
                self.assertEqual(result.advice_paths, [])

    def test_failure_actions_keep_schema_valid(self):
        """failureActionsKeepSchemaValid (Review Focus 4)."""
        for name, text, expected in self.fixtures:
            # Each quote in turn replaced by a canary that is not in the letter.
            for container, key in quote_paths(expected):
                with self.subTest(letter=name, quote="/".join(map(str, (*container, key)))):
                    e = copy.deepcopy(expected)
                    at(e, container)[key] = CANARY
                    self.assertEqual(validate(e), [])  # finish's precondition holds
                    result = finish(e, text, somali_confirmed=False)
                    self.assertGreaterEqual(result.quote_failures, 1)
                    self.assertEqual(validate(result.explanation), [])

            # The link: a key no sender is permitted. Schema-invalid by construction, so
            # the step that repairs it, pair_link, is checked on its own.
            with self.subTest(letter=name, step="domain"):
                e = copy.deepcopy(expected)
                e["official_link"]["domain"] = "regjeringen.no"
                out, dropped = pair_link(e)
                self.assertTrue(dropped)
                self.assertEqual(validate(out), [])

            # A digit run in every summary and every item text.
            with self.subTest(letter=name, step="digits"):
                e = copy.deepcopy(expected)
                for lang in ("so", "nb_easy", "en"):
                    e[f"summary_{lang}"] = with_digits(e[f"summary_{lang}"], 700)
                    for entry in e["what_to_do"]:
                        entry[f"text_{lang}"] = with_digits(entry[f"text_{lang}"], 200)
                self.assertEqual(validate(e), [])
                result = finish(e, text, somali_confirmed=False)
                self.assertIn("digits_blanked", result.explanation["confidence_reasons"])
                out = result.explanation
                texts = [out[f"summary_{lang}"] for lang in ("so", "nb_easy", "en")]
                texts += [entry[k] for entry in out["what_to_do"] for k in entry if k.startswith("text_")]
                self.assertFalse(any("010203" in t for t in texts))
                self.assertEqual(validate(result.explanation), [])

            # The advice fallback on every field path, one at a time and all together.
            done = finish(expected, text, somali_confirmed=False).explanation
            paths = text_paths(done)
            for path in [[p] for p in paths] + [paths]:
                with self.subTest(letter=name, advice=",".join(path)):
                    out = apply_advice_fallback(done, path)
                    self.assertEqual(validate(out), [])
                    self.assertEqual(out["confidence"], "low")


if __name__ == "__main__":
    unittest.main()
