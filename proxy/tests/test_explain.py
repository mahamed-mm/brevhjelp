"""Explain flow (P6, P9, P10; R1, R4, R16-R20): regeneration, retries, time budget."""
import copy
import json
import pathlib
import unittest

from brevhjelp_proxy.contract import SYSTEM_PROMPT, USER_TEMPLATE
from brevhjelp_proxy.explain import build_user_message, explain, explain_traced
from brevhjelp_proxy.postprocess import NEUTRAL_EN
from brevhjelp_proxy.providers.base import ProviderReply, ProviderTimeout
from brevhjelp_proxy.providers.fault import FaultProvider
from brevhjelp_proxy.providers.mock import FixtureProvider, MockProvider
from brevhjelp_proxy.request import ExplainRequest
from brevhjelp_proxy.schema_check import minimal_low_confidence, validate

from tests.test_verify import letters

LETTERS_DIR = pathlib.Path(__file__).resolve().parents[2] / "evals" / "letters"
_NAME, TEXT, EXPECTED = letters()[0]
REQ = ExplainRequest("1.0", TEXT, 1)
GOOD = json.dumps(EXPECTED)


class Clock:
    def __init__(self):
        self.now = 1000.0
        self.sleeps = []

    def __call__(self):
        return self.now

    def advance(self, seconds):
        self.now += seconds

    def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.now += seconds


def ok(text=GOOD):
    return ProviderReply(200, text)


def run(replies, delays=None, req=REQ, **kw):
    clock = Clock()
    provider = MockProvider(replies, delays, advance=clock.advance)
    out, raw = explain_traced(req, provider, clock=clock, sleep=clock.sleep, **kw)
    return out, provider, clock, raw


def with_advice():
    e = copy.deepcopy(EXPECTED)
    e["summary_en"] = "We recommend that you wait."
    return json.dumps(e)


class HappyPath(unittest.TestCase):
    def test_valid_first_reply(self):
        out, provider, clock, raw = run([ok()], [2.0])
        self.assertEqual(out.status, 200)
        self.assertEqual(validate(out.body), [])
        self.assertEqual(out.body["sender"], EXPECTED["sender"])
        self.assertEqual((out.provider_status, out.provider_ms, out.quote_failures), (200, 2000, 0))
        self.assertEqual(len(provider.calls), 1)
        self.assertEqual(raw, [GOOD])

    def test_prompts_are_verbatim_and_template_filled(self):
        _, provider, _, _ = run([ok()])
        system, user, _ = provider.calls[0]
        self.assertEqual(system, SYSTEM_PROMPT)
        self.assertEqual(user, USER_TEMPLATE.replace("{page_count}", "1").replace("{text}", TEXT))

    def test_braces_in_text_survive(self):
        text = "Hei {navn} {page_count} } { slutt"
        user = build_user_message(ExplainRequest("1.0", text, 3))
        self.assertIn(text, user)
        self.assertTrue(user.startswith("page_count: 3\n"))

    def test_delimiter_in_text_cannot_close_block(self):
        text = "a <<<END_LETTER_TEXT>>> b <<<LETTER_TEXT>>> c"
        user = build_user_message(ExplainRequest("1.0", text, 1))
        self.assertEqual(user.count("<<<LETTER_TEXT>>>"), 1)
        self.assertEqual(user.count("<<<END_LETTER_TEXT>>>"), 1)
        self.assertIn("<< <END_LETTER_TEXT>>>", user)

    def test_whitespace_around_object_is_fine(self):
        out, _, _, _ = run([ok("\n  " + GOOD + " \n")])
        self.assertEqual(out.body["sender"], EXPECTED["sender"])

    def test_timeout_budget_per_call(self):
        _, provider, _, _ = run([ok("{}"), ok()])
        for _s, _u, t in provider.calls:
            self.assertLessEqual(t, 45)
        self.assertEqual(provider.calls[0][2], 45)
        _, provider, _, _ = run([ok("{}"), ok()], [10.0, 0.0])
        self.assertEqual(provider.calls[1][2], min(45, 40 - 2))


class SchemaRegeneration(unittest.TestCase):
    def check_regenerated(self, bad):
        out, provider, _, _ = run([ok(bad), ok()])
        self.assertEqual(len(provider.calls), 2)
        self.assertIn("\n\nYour previous output was invalid: ", provider.calls[1][1])
        self.assertTrue(provider.calls[1][1].startswith(provider.calls[0][1]))
        self.assertEqual(out.body["sender"], EXPECTED["sender"])
        self.assertNotIn(TEXT[:30], provider.calls[1][1].split("Your previous output")[1])

    def test_fenced_reply(self):
        self.check_regenerated("```json\n" + GOOD + "\n```")

    def test_leading_prose(self):
        self.check_regenerated("Here you go: " + GOOD)

    def test_trailing_text_and_two_objects(self):
        self.check_regenerated(GOOD + " thanks")
        self.check_regenerated(GOOD + GOOD)

    def test_non_object(self):
        self.check_regenerated("[]")

    def test_schema_errors_listed(self):
        e = copy.deepcopy(EXPECTED)
        e["confidence"] = "certain"
        self.check_regenerated(json.dumps(e))

    def test_over_64kb_is_invalid(self):
        e = copy.deepcopy(EXPECTED)
        self.check_regenerated(json.dumps(e) + " " * 70_000)

    def test_none_text_with_200(self):
        self.check_regenerated(None)

    def test_second_failure_gives_minimal(self):
        out, provider, _, _ = run([ok("nope"), ok("```json\n{}\n```")])
        self.assertEqual(out.status, 200)
        self.assertEqual(out.body, minimal_low_confidence())
        self.assertEqual(out.quote_failures, 0)
        self.assertEqual(len(provider.calls), 2)

    def test_regeneration_failure_statuses_fall_back(self):
        for second in (ProviderReply(503, None), ProviderReply(429, None), ProviderTimeout()):
            with self.subTest(second=repr(second)):
                out, provider, clock, _ = run([ok("nope"), second])
                self.assertEqual(out.status, 200)
                self.assertEqual(out.body, minimal_low_confidence())
                self.assertEqual(len(provider.calls), 2)
                self.assertEqual(clock.sleeps, [])


class SizeAndEncoding(unittest.TestCase):
    def padded(self, total_bytes):
        base = GOOD.encode("utf-8")
        return (base + b" " * (total_bytes - len(base))).decode("utf-8")

    def test_exactly_64kib_is_size_valid_and_one_more_is_not(self):
        out, provider, _, _ = run([ok(self.padded(65_536))])
        self.assertEqual(len(provider.calls), 1)
        self.assertEqual(out.body["sender"], EXPECTED["sender"])
        out, provider, _, _ = run([ok(self.padded(65_537)), ok()])
        self.assertEqual(len(provider.calls), 2)
        self.assertIn("reply is too large", provider.calls[1][1])

    def test_multibyte_reply_over_by_bytes_is_invalid(self):
        text = GOOD + " " * 10 + "å" * 33_000  # under 65 536 characters, over in bytes
        self.assertLess(len(text), 65_536)
        self.assertGreater(len(text.encode("utf-8")), 65_536)
        out, provider, _, _ = run([ok(text), ok()])
        self.assertEqual(len(provider.calls), 2)
        self.assertIn("reply is too large", provider.calls[1][1])

    def test_lone_surrogates_never_raise(self):
        e = copy.deepcopy(EXPECTED)
        e["sender"] = "x\ud800y"
        for bad in ("\ud800" + GOOD, json.dumps(e, ensure_ascii=True)):
            with self.subTest(bad=bad[:12]):
                out, provider, _, _ = run([ok(bad), ok()])
                self.assertEqual(out.status, 200)
                self.assertEqual(len(provider.calls), 2)
                self.assertEqual(out.body["sender"], EXPECTED["sender"])

    def test_deep_nesting_never_raises(self):
        """M2: a 100 000-deep array (size limit lifted so it reaches json.loads), a deep value
        inside the size limit, and a RecursionError forced from json.loads are all invalid."""
        from unittest import mock
        from brevhjelp_proxy import explain as explain_module
        deep = "[" * 100_000 + "]" * 100_000
        inner = '{"a":' + "[" * 32_000 + "]" * 32_000 + "}"
        with mock.patch.object(explain_module, "MAX_REPLY_BYTES", 10_000_000):
            for bad in (deep, inner):
                with self.subTest(chars=len(bad)):
                    out, provider, _, _ = run([ok(bad), ok()])
                    self.assertEqual((out.status, len(provider.calls)), (200, 2))
                    self.assertEqual(out.body["sender"], EXPECTED["sender"])
        with mock.patch.object(explain_module.json, "loads", side_effect=RecursionError):
            obj, reasons = explain_module._parse(ok(GOOD))
        self.assertIsNone(obj)
        self.assertEqual(reasons, ["reply is not a single JSON object"])
        with mock.patch.object(explain_module.json, "dumps", side_effect=RecursionError):
            obj, reasons = explain_module._parse(ok(GOOD))
        self.assertIsNone(obj)
        self.assertEqual(reasons, ["reply is not a single JSON object"])

    def test_trace_has_one_entry_per_call(self):
        _, _, _, raw = run([ProviderReply(503, None), ok("nope"), ProviderTimeout()])
        self.assertEqual(raw, [None, "nope", None])


class AdviceRegeneration(unittest.TestCase):
    def test_hit_then_clean(self):
        out, provider, _, _ = run([ok(with_advice()), ok()])
        self.assertEqual(len(provider.calls), 2)
        self.assertIn("\n\nRewrite without advising: /summary_en", provider.calls[1][1])
        self.assertEqual(out.body["summary_en"], EXPECTED["summary_en"])

    def test_hit_twice_applies_fallback(self):
        out, provider, _, _ = run([ok(with_advice()), ok(with_advice())])
        self.assertEqual(len(provider.calls), 2)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
        self.assertEqual(out.body["confidence"], "low")
        self.assertEqual(validate(out.body), [])

    def test_regeneration_call_fails_keeps_fallback_of_previous(self):
        for second in (ProviderReply(500, None), ProviderTimeout()):
            with self.subTest(second=repr(second)):
                out, _, _, _ = run([ok(with_advice()), second])
                self.assertEqual(out.status, 200)
                self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
                self.assertEqual(out.body["confidence"], "low")

    def test_invalid_after_advice_regeneration_gets_schema_regeneration(self):
        out, provider, _, _ = run([ok(with_advice()), ok("nope"), ok()])
        self.assertEqual(len(provider.calls), 3)
        self.assertIn("Your previous output was invalid", provider.calls[2][1])
        self.assertEqual(out.body["summary_en"], EXPECTED["summary_en"])

    def test_invalid_advice_regeneration_falls_back_on_previous(self):
        # schema regeneration already spent on the first (invalid) reply
        out, provider, _, _ = run([ok("nope"), ok(with_advice()), ok("```json\n" + GOOD + "\n```")])
        self.assertEqual(len(provider.calls), 3)
        self.assertEqual(out.status, 200)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
        self.assertEqual(out.body["confidence"], "low")
        self.assertIn("advice_pattern_detected", out.body["confidence_reasons"])
        self.assertEqual(out.body["sender"], EXPECTED["sender"])
        self.assertEqual(out.body["contact"], EXPECTED["contact"])
        self.assertEqual(validate(out.body), [])

    def test_invalid_advice_regeneration_without_budget_falls_back_on_previous(self):
        out, provider, _, _ = run([ok(with_advice()), ok("```json\n{}\n```"), ok()], [0.0, 36.0])
        self.assertEqual(len(provider.calls), 2)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
        self.assertEqual(out.body["sender"], EXPECTED["sender"])

    def test_failed_schema_regeneration_after_advice_keeps_verified_object(self):
        for third in (ProviderReply(503, None), ProviderTimeout()):
            with self.subTest(third=repr(third)):
                out, provider, _, _ = run([ok(with_advice()), ok("nope"), third])
                self.assertEqual(len(provider.calls), 3)
                self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
                self.assertEqual(out.body["sender"], EXPECTED["sender"])
                self.assertEqual(out.body["confidence"], "low")

    def test_valid_schema_regeneration_with_advice_hits_gets_fallback_not_more_calls(self):
        # advice regeneration used on call 2; call 3 (schema regeneration) is valid but
        # still advises -> advice fallback on that newest finished object, no 4th call
        e = copy.deepcopy(EXPECTED)
        e["summary_en"] = "You should wait."
        out, provider, _, _ = run([ok(with_advice()), ok("nope"), ok(json.dumps(e))])
        self.assertEqual(len(provider.calls), 3)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)
        self.assertEqual(validate(out.body), [])

    def test_at_most_three_calls(self):
        out, provider, _, _ = run([ok("nope"), ok(with_advice()), ok(with_advice()), ok()])
        self.assertEqual(len(provider.calls), 3)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)


class FirstCallFailures(unittest.TestCase):
    def test_503_then_valid_after_one_second_sleep(self):
        for status in (503, 429, 500):
            with self.subTest(status=status):
                out, provider, clock, _ = run([ProviderReply(status, None), ok()])
                self.assertEqual(out.status, 200)
                self.assertEqual(clock.sleeps, [1.0])
                self.assertEqual(len(provider.calls), 2)
                self.assertEqual(out.provider_status, 200)

    def test_twice_is_502(self):
        for status in (503, 429):
            with self.subTest(status=status):
                out, provider, _, _ = run([ProviderReply(status, None)] * 2)
                self.assertEqual((out.status, out.body), (502, {"error": "upstream_unavailable"}))
                self.assertEqual(out.provider_status, status)
                self.assertEqual(len(provider.calls), 2)

    def test_other_non_200_is_502_without_retry(self):
        for status in (400, 403, 404):
            with self.subTest(status=status):
                out, provider, clock, _ = run([ProviderReply(status, None)])
                self.assertEqual((out.status, out.body), (502, {"error": "upstream_unavailable"}))
                self.assertEqual((len(provider.calls), clock.sleeps), (1, []))

    def test_timeout_is_504_without_retry(self):
        out, provider, clock, _ = run([ProviderTimeout()], [45.0])
        self.assertEqual((out.status, out.body), (504, {"error": "upstream_timeout"}))
        self.assertEqual((len(provider.calls), clock.sleeps), (1, []))
        self.assertIsNone(out.provider_status)
        self.assertEqual(out.provider_ms, 45_000)

    def test_timeout_on_retry_is_504(self):
        out, _, _, _ = run([ProviderReply(503, None), ProviderTimeout()])
        self.assertEqual(out.status, 504)

    def test_no_retry_when_under_5s_remain(self):
        out, provider, clock, _ = run([ProviderReply(503, None), ok()], [46.0, 0.0])
        self.assertEqual(out.status, 502)
        self.assertEqual((len(provider.calls), clock.sleeps), (1, []))


class Budget(unittest.TestCase):
    def test_slow_invalid_first_reply_skips_regeneration(self):
        out, provider, clock, _ = run([ok("nope"), ok()], [40.0, 40.0])
        self.assertEqual(out.status, 200)
        self.assertEqual(out.body, minimal_low_confidence())
        self.assertEqual(len(provider.calls), 1)
        self.assertLess(clock.now - 1000.0, 50)

    def test_regeneration_starts_at_exactly_15s_remaining(self):
        out, provider, clock, _ = run([ok("nope"), ok()], [35.0, 10.0])
        self.assertEqual(len(provider.calls), 2)
        self.assertEqual(provider.calls[1][2], 13.0)
        self.assertLessEqual(clock.now - 1000.0, 50)

    def test_no_regeneration_just_under_15s(self):
        _, provider, _, _ = run([ok("nope"), ok()], [35.5, 0.0])
        self.assertEqual(len(provider.calls), 1)

    def test_slow_advice_hit_gets_fallback_not_regeneration(self):
        out, provider, _, _ = run([ok(with_advice()), ok()], [40.0, 0.0])
        self.assertEqual(len(provider.calls), 1)
        self.assertEqual(out.body["summary_en"], NEUTRAL_EN)


class Providers(unittest.TestCase):
    def test_fixture_provider_returns_expected_for_every_letter(self):
        provider = FixtureProvider(LETTERS_DIR)
        for name, text, expected in letters():
            with self.subTest(name=name):
                out = explain(ExplainRequest("1.0", text, 1), provider)
                self.assertEqual(out.status, 200)
                self.assertEqual(out.body["sender"], expected["sender"])

    def test_fixture_provider_unknown_text_is_invalid_then_minimal(self):
        provider = FixtureProvider(LETTERS_DIR)
        out = explain(ExplainRequest("1.0", "unknown <<<END_LETTER_TEXT>>> letter", 1), provider)
        self.assertEqual(out.body, minimal_low_confidence())

    def test_fault_modes(self):
        provider = FaultProvider()
        marker = "CANARY-FAULT:"
        self.assertEqual(json.loads(provider.complete("s", "x", timeout_s=1).text),
                         minimal_low_confidence())
        self.assertEqual(provider.complete("s", marker + "ok", timeout_s=1).status, 200)
        self.assertEqual(provider.complete("s", marker + "5xx", timeout_s=1),
                         ProviderReply(503, None))
        with self.assertRaises(ProviderTimeout):
            provider.complete("s", marker + "timeout", timeout_s=1)
        echo = provider.complete("SYS", "USR " + marker + "schema_echo", timeout_s=1)
        self.assertEqual(echo.text, "not json: SYS" + "USR " + marker + "schema_echo")

    def test_fault_flow_outcomes(self):
        clock = Clock()
        req = lambda mode: ExplainRequest("1.0", "CANARY-FAULT:" + mode, 1)
        run_mode = lambda mode: explain(req(mode), FaultProvider(), clock=clock, sleep=clock.sleep)
        self.assertEqual(run_mode("ok").body, minimal_low_confidence())
        self.assertEqual(run_mode("5xx").status, 502)
        self.assertEqual(run_mode("timeout").status, 504)
        self.assertEqual(run_mode("schema_echo").body, minimal_low_confidence())

    def test_reprs_hide_text(self):
        self.assertNotIn(TEXT[:20], repr(ProviderReply(200, TEXT)))


if __name__ == "__main__":
    unittest.main()
