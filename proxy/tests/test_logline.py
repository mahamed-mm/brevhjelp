"""Log line, docs/ai-pipeline.md 9 rule P3, ruling R21."""
import io
import json
import re
import unittest

from brevhjelp_proxy.logline import LogFields, emit, kb, new_rid, utc_ts

KEYS = ["ts", "status", "latency_ms", "req_kb", "resp_kb", "provider_status",
        "provider_ms", "rate_limit", "quote_failures", "rid"]


def good(**over):
    d = dict(ts="2026-12-21T10:11:12.345Z", status=200, latency_ms=1200, req_kb=3, resp_kb=2,
             provider_status=200, provider_ms=900, rate_limit="allow", quote_failures=0,
             rid="0123456789abcdef")
    d.update(over)
    return LogFields(**d)


class LogLineTest(unittest.TestCase):
    def test_emit_one_line_exact_keys(self):
        out = io.StringIO()
        emit(good(), out)
        text = out.getvalue()
        self.assertTrue(text.endswith("\n"))
        self.assertEqual(text.count("\n"), 1)
        self.assertEqual(list(json.loads(text)), KEYS)
        self.assertNotIn(" ", text)  # compact separators

    def test_null_provider_fields(self):
        out = io.StringIO()
        emit(good(provider_status=None, provider_ms=None), out)
        d = json.loads(out.getvalue())
        self.assertIsNone(d["provider_status"])
        self.assertIsNone(d["provider_ms"])

    def test_flushes(self):
        class S(io.StringIO):
            flushed = 0

            def flush(self):
                self.flushed += 1

        s = S()
        emit(good(), s)
        self.assertEqual(s.flushed, 1)

    def test_kb(self):
        self.assertEqual(kb(0), 0)
        self.assertEqual(kb(1023), 0)
        self.assertEqual(kb(1024), 1)
        self.assertEqual(kb(2047), 1)

    def test_rejects_string_for_int(self):
        with self.assertRaises((TypeError, ValueError)):
            good(status="200")

    def test_rejects_bool_and_other_bad_values(self):
        for over in ({"status": True}, {"latency_ms": 1.5}, {"provider_status": "200"},
                     {"provider_ms": False}, {"rate_limit": "maybe"}, {"rid": "ABCDEF0123456789"},
                     {"rid": "abc"}, {"rid": 5}, {"quote_failures": None}, {"ts": "yesterday"}):
            with self.assertRaises((TypeError, ValueError), msg=str(list(over))):
                good(**over)

    def test_error_names_field_not_value(self):
        try:
            good(rid="SECRET-VALUE-XYZ")
        except ValueError as e:
            self.assertIn("rid", str(e))
            self.assertNotIn("SECRET", str(e))
        else:
            self.fail("no error")

    def test_new_rid(self):
        a, b = new_rid(), new_rid()
        self.assertRegex(a, r"^[0-9a-f]{16}$")
        self.assertNotEqual(a, b)

    def test_utc_ts(self):
        self.assertEqual(utc_ts(0), "1970-01-01T00:00:00.000Z")
        self.assertEqual(utc_ts(1_000_000.1239), "1970-01-12T13:46:40.123Z")
        self.assertRegex(utc_ts(), r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$")

    def test_ts_validated_by_helper_output(self):
        good(ts=utc_ts(1.0))


if __name__ == "__main__":
    unittest.main()
