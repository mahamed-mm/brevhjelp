"""HTTP layer: routing, order, headers, log line, no header leakage (P4, P10 i, P11, P12, P16)."""
import base64
import contextlib
import io
import json
import os
import pathlib
import tempfile
import unittest
from unittest import mock

from brevhjelp_proxy import config, handler
from brevhjelp_proxy.providers.base import ProviderReply
from brevhjelp_proxy.ratelimit import RateLimiter
from brevhjelp_proxy.schema_check import minimal_low_confidence

CANARY = "CANARY-7Q4Z-NOT-LETTER"
BODY = json.dumps({"schema_version": "1.0", "text": "Hei, dette er et brev.",
                   "page_count": 1}).encode()
JSON_CT = {"content-type": "application/json"}
KEYS = ["ts", "status", "latency_ms", "req_kb", "resp_kb", "provider_status", "provider_ms",
        "rate_limit", "quote_failures", "rid"]
HEADER_NAMES = {"Content-Type", "Cache-Control", "Pragma", "Strict-Transport-Security"}


class Spy:
    def __init__(self, exc=None):
        self.calls = []
        self.exc = exc

    def complete(self, system, user, *, timeout_s):
        self.calls.append((system, user, timeout_s))
        if self.exc:
            raise self.exc
        return ProviderReply(200, json.dumps(minimal_low_confidence()))


def run(method="POST", path="/v1/explain", headers=JSON_CT, body=BODY, ip="203.0.113.7",
        provider=None, limiter=None):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        resp = handler.handle(method, path, headers, body, ip,
                              provider=provider or Spy(), limiter=limiter or RateLimiter(),
                              somali_confirmed=False)
    return resp, out.getvalue(), err.getvalue()


def exhausted():
    limiter = RateLimiter(per_minute=1)
    limiter.check("203.0.113.7")
    return limiter


def lines(out):
    return [json.loads(x) for x in out.splitlines()]


class RoutingTests(unittest.TestCase):
    def test_health(self):
        resp, out, _ = run("GET", "/health", {}, b"")
        self.assertEqual(resp.status, 200)
        self.assertEqual(resp.body, b'{"status":"ok"}')
        self.assertEqual(lines(out)[0]["rate_limit"], "allow")

    def test_health_not_rate_limited(self):
        limiter = exhausted()
        resp, _, _ = run("GET", "/health", {}, b"", limiter=limiter)
        self.assertEqual(resp.status, 200)

    def test_get_explain_405(self):
        resp, _, _ = run("GET", "/v1/explain", {}, b"")
        self.assertEqual((resp.status, resp.body), (405, b'{"error":"method_not_allowed"}'))

    def test_other_path_404(self):
        resp, _, _ = run("POST", "/other")
        self.assertEqual((resp.status, resp.body), (404, b'{"error":"not_found"}'))

    def test_success(self):
        spy = Spy()
        resp, out, _ = run(provider=spy)
        self.assertEqual(resp.status, 200)
        self.assertEqual(len(spy.calls), 1)
        self.assertEqual(lines(out)[0]["status"], 200)

    def test_utf8_not_escaped(self):
        self.assertEqual(handler._json_body({"a": "å"}), '{"a":"å"}'.encode("utf-8"))


class OrderTests(unittest.TestCase):
    def test_413_before_rate_limit(self):
        resp, out, _ = run(body=b"x" * 49_153, limiter=exhausted())
        self.assertEqual(resp.status, 413)
        self.assertEqual(lines(out)[0]["rate_limit"], "allow")

    def test_rate_limit_before_parse(self):
        resp, out, _ = run(body=b"not json", limiter=exhausted())
        self.assertEqual(resp.status, 429)
        self.assertEqual(resp.headers["Retry-After"], "60")
        self.assertEqual(lines(out)[0]["rate_limit"], "deny")

    def test_parse_400(self):
        resp, _, _ = run(body=b"not json")
        self.assertEqual((resp.status, resp.body), (400, b'{"error":"invalid_request"}'))

    def test_wrong_content_type_400(self):
        resp, _, _ = run(headers={"content-type": "text/plain"})
        self.assertEqual(resp.status, 400)

    def test_429_after_budget(self):
        limiter = RateLimiter(per_minute=2)
        statuses = [run(limiter=limiter)[0].status for _ in range(3)]
        self.assertEqual(statuses, [200, 200, 429])

    def test_missing_or_non_ascii_ip_share_unknown_key(self):
        limiter = RateLimiter(per_minute=2)
        statuses = [run(ip=ip, limiter=limiter)[0].status for ip in ("", "é", "")]
        self.assertEqual(statuses, [200, 200, 429])


class HeaderTests(unittest.TestCase):
    def test_exact_headers_on_every_path(self):
        cases = [run("GET", "/health", {}, b""), run("GET", "/v1/explain", {}, b""),
                 run("POST", "/x"), run(), run(body=b"x" * 49_153), run(body=b"bad")]
        for resp, _, _ in cases:
            self.assertEqual(set(resp.headers), HEADER_NAMES, resp.status)
            self.assertEqual(resp.headers["Content-Type"], "application/json")
            self.assertEqual(resp.headers["Cache-Control"], "no-store")
            self.assertEqual(resp.headers["Pragma"], "no-cache")
            self.assertEqual(resp.headers["Strict-Transport-Security"], "max-age=31536000")

    def test_429_adds_only_retry_after(self):
        resp, _, _ = run(limiter=exhausted())
        self.assertEqual(set(resp.headers), HEADER_NAMES | {"Retry-After"})


class PrivacyTests(unittest.TestCase):
    def test_client_headers_never_reach_provider(self):
        values = ["198.51.100.99", "for=198.51.100.98", "1.1 proxy-via-canary",
                  "198.51.100.97", "session=cookie-canary", "Bearer auth-canary"]
        headers = {"Content-Type": "application/json", "X-Forwarded-For": values[0],
                   "Forwarded": values[1], "Via": values[2], "True-Client-IP": values[3],
                   "Cookie": values[4], "Authorization": values[5]}
        spy = Spy()
        resp, _, _ = run(headers=headers, ip="198.51.100.55", provider=spy)
        self.assertEqual(resp.status, 200)
        self.assertEqual(len(spy.calls), 1)
        system, user, timeout_s = spy.calls[0]
        for v in values + ["198.51.100.55"]:
            self.assertNotIn(v, system)
            self.assertNotIn(v, user)
        self.assertIsInstance(timeout_s, float)

    def test_unexpected_exception_is_500_without_content(self):
        resp, out, err = run(provider=Spy(exc=RuntimeError(CANARY)))
        self.assertEqual(resp.status, 500)
        self.assertEqual(resp.body, b'{"error":"upstream_unavailable"}')
        self.assertNotIn(CANARY, out + err)
        self.assertEqual(len(lines(out)), 1)

    def test_handler_failure_inside_handle_is_500(self):
        class Boom:
            def check(self, ip):
                raise RuntimeError(CANARY)
        resp, out, err = run(limiter=Boom())
        self.assertEqual(resp.status, 500)
        self.assertNotIn(CANARY, out + err)

    def test_logging_is_silenced(self):
        import logging
        self.assertIsNone(logging.lastResort)
        self.assertEqual(logging.getLogger().handlers, [])


class LogTests(unittest.TestCase):
    def test_one_line_per_request_on_every_path(self):
        cases = [run("GET", "/health", {}, b""), run("GET", "/v1/explain", {}, b""),
                 run("POST", "/x"), run(), run(body=b"x" * 49_153), run(body=b"bad"),
                 run(limiter=exhausted()),
                 run(provider=Spy(exc=RuntimeError(CANARY)))]
        for resp, out, err in cases:
            rows = lines(out)
            self.assertEqual(len(rows), 1, resp.status)
            self.assertEqual(list(rows[0]), KEYS)
            self.assertEqual(rows[0]["status"], resp.status)
            self.assertEqual(rows[0]["resp_kb"], len(resp.body) // 1024)
            self.assertEqual(err, "")

    def test_req_kb_and_provider_fields(self):
        _, out, _ = run(body=b"x" * 49_153)
        row = lines(out)[0]
        self.assertEqual((row["req_kb"], row["provider_status"], row["provider_ms"],
                          row["quote_failures"]), (48, None, None, 0))
        _, out, _ = run()
        self.assertEqual(lines(out)[0]["provider_status"], 200)


class LambdaTests(unittest.TestCase):
    def setUp(self):
        self.spy = Spy()
        self.patches = [mock.patch.object(handler, "_provider", self.spy),
                        mock.patch.object(handler, "_limiter", RateLimiter(per_minute=1))]
        for p in self.patches:
            p.start()

    def tearDown(self):
        for p in self.patches:
            p.stop()

    def event(self, body, b64):
        return {"rawPath": "/v1/explain", "headers": {"content-type": "application/json"},
                "body": body, "isBase64Encoded": b64,
                "requestContext": {"http": {"method": "POST", "sourceIp": "203.0.113.9"}}}

    def call(self, event):
        with contextlib.redirect_stdout(io.StringIO()):
            return handler.lambda_handler(event, None)

    def test_plain_and_base64_body_and_source_ip(self):
        res = self.call(self.event(BODY.decode(), False))
        self.assertEqual(res["statusCode"], 200)
        self.assertIs(res["isBase64Encoded"], False)
        self.assertIsInstance(res["body"], str)
        # same sourceIp, limit of 1 per minute: second call (base64) is rate limited
        res = self.call(self.event(base64.b64encode(BODY).decode(), True))
        self.assertEqual(res["statusCode"], 429)

    def test_base64_body_decoded(self):
        res = self.call(self.event(base64.b64encode(BODY).decode(), True))
        self.assertEqual(res["statusCode"], 200)

    def test_bad_base64_is_400(self):
        self.assertEqual(self.call(self.event("!!!", True))["statusCode"], 400)

    def test_missing_body_is_400(self):
        self.assertEqual(self.call(self.event(None, False))["statusCode"], 400)


UNFILLED = {"dpa_accepted_on": None, "dpa_terms_copy": None, "dpia_v1_v11_recorded_on": None,
            "somali_items_supplied_on": None, "somali_lists_confirmed": False}


def bedrock_env():
    base = {k: v for k, v in os.environ.items() if not k.startswith("BREVHJELP_")}
    base.update(BREVHJELP_PROVIDER="bedrock", BREVHJELP_REGION="eu-north-1",
                BREVHJELP_MODEL_ID="eu.anthropic.claude-sonnet-5-5")
    return mock.patch.dict(os.environ, base, clear=True)


def temp_approval(test, data=UNFILLED):
    """A TEMP approval file patched in as config._APPROVAL (never the committed one)."""
    d = tempfile.TemporaryDirectory()
    test.addCleanup(d.cleanup)
    path = pathlib.Path(d.name) / "approval.json"
    path.write_text(json.dumps(data), encoding="utf-8")
    p = mock.patch.object(config, "_APPROVAL", path)
    p.start()
    test.addCleanup(p.stop)
    return path


class LazyProviderTests(unittest.TestCase):
    """I1: /health never builds a provider; an unbuildable provider is 503, fail closed."""

    def setUp(self):
        for p in (mock.patch.object(handler, "_provider", None),
                  mock.patch.object(handler, "_limiter", RateLimiter())):
            p.start()
            self.addCleanup(p.stop)

    def event(self, method, path, body=None):
        return {"rawPath": path, "headers": {"content-type": "application/json"},
                "body": body, "isBase64Encoded": False,
                "requestContext": {"http": {"method": method, "sourceIp": "203.0.113.10"}}}

    def call(self, event):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            res = handler.lambda_handler(event, None)
        return res, lines(out.getvalue()), err.getvalue()

    def test_unapproved_bedrock_health_200_explain_503(self):
        temp_approval(self)
        with bedrock_env():
            res, rows, err = self.call(self.event("GET", "/health"))
            self.assertEqual(res["statusCode"], 200)
            self.assertEqual(len(rows), 1)
            self.assertEqual(list(rows[0]), KEYS)
            self.assertEqual(err, "")
            res, rows, err = self.call(self.event("POST", "/v1/explain", BODY.decode()))
        self.assertEqual((res["statusCode"], res["body"]), (503, '{"error":"upstream_unavailable"}'))
        self.assertEqual(len(rows), 1)
        self.assertEqual(list(rows[0]), KEYS)
        self.assertEqual(rows[0]["status"], 503)
        self.assertEqual((rows[0]["provider_status"], rows[0]["provider_ms"]), (None, None))
        self.assertEqual(err, "")
        self.assertIsNone(handler._provider)  # the failed build is not cached

    def test_invalid_request_is_still_400_without_a_provider(self):
        temp_approval(self)
        with bedrock_env():
            res, rows, err = self.call(self.event("POST", "/v1/explain", "not json"))
        self.assertEqual(res["statusCode"], 400)
        self.assertEqual((len(rows), err), (1, ""))

    def test_unbuildable_provider_variants_are_503(self):
        for exc in (ValueError("x"), NotImplementedError(), ImportError("x"), RuntimeError(CANARY)):
            with self.subTest(exc=type(exc).__name__), \
                    mock.patch.object(config, "provider_from_env", side_effect=exc):
                res, rows, err = self.call(self.event("POST", "/v1/explain", BODY.decode()))
                self.assertEqual(res["statusCode"], 503)
                self.assertNotIn(CANARY, res["body"] + err + json.dumps(rows))
                self.assertEqual((len(rows), err), (1, ""))

    def test_failed_build_is_retried_and_success_is_cached(self):
        spy = Spy()
        factory = mock.Mock(side_effect=[ValueError("not yet"), spy])
        with mock.patch.object(config, "provider_from_env", factory):
            statuses = [self.call(self.event("POST", "/v1/explain", BODY.decode()))[0]["statusCode"]
                        for _ in range(3)]
        self.assertEqual(statuses, [503, 200, 200])
        self.assertEqual(factory.call_count, 2)
        self.assertIs(handler._provider, spy)
        self.assertEqual(len(spy.calls), 2)

    def test_handle_without_any_provider_is_503(self):
        out_, err_ = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out_), contextlib.redirect_stderr(err_):
            resp = handler.handle("POST", "/v1/explain", JSON_CT, BODY, "203.0.113.7",
                                  limiter=RateLimiter(), somali_confirmed=False)
        self.assertEqual(resp.status, 503)
        self.assertEqual((len(lines(out_.getvalue())), err_.getvalue()), (1, ""))


class ConfigTests(unittest.TestCase):
    def env(self, **kw):
        base = {k: v for k, v in os.environ.items() if not k.startswith("BREVHJELP_")}
        base.update(kw)
        return mock.patch.dict(os.environ, base, clear=True)

    def test_unknown_or_missing_provider(self):
        for kw in ({}, {"BREVHJELP_PROVIDER": "mock"}, {"BREVHJELP_PROVIDER": ""}):
            with self.env(**kw), self.assertRaises(ValueError):
                config.provider_from_env()

    def test_fault_only_in_staging(self):
        with self.env(BREVHJELP_PROVIDER="fault"), self.assertRaises(ValueError):
            config.provider_from_env()
        with self.env(BREVHJELP_PROVIDER="fault", BREVHJELP_STAGE="prod"), \
                self.assertRaises(ValueError):
            config.provider_from_env()
        with self.env(BREVHJELP_PROVIDER="fault", BREVHJELP_STAGE="staging"):
            self.assertTrue(hasattr(config.provider_from_env(), "complete"))

    def test_bedrock_refuses_before_approval(self):
        from brevhjelp_proxy.providers.bedrock import NotApproved
        temp_approval(self)  # an unfilled TEMP file, never the committed one (I4)
        with self.env(BREVHJELP_PROVIDER="bedrock"), self.assertRaises(ValueError):
            config.provider_from_env()  # no Region or model ID
        with self.env(BREVHJELP_PROVIDER="bedrock", BREVHJELP_REGION="eu-north-1",
                      BREVHJELP_MODEL_ID="eu.anthropic.claude-sonnet-5-5"), \
                self.assertRaises(NotApproved):
            config.provider_from_env()  # unfilled approval: no DPA

    def test_fixture_default_dir(self):
        with self.env(BREVHJELP_PROVIDER="fixture"):
            self.assertTrue(hasattr(config.provider_from_env(), "complete"))

    def test_somali_confirmed(self):
        temp_approval(self)  # the default path, pointed at an unfilled TEMP file (I4)
        self.assertFalse(config.somali_lists_confirmed())
        with tempfile.TemporaryDirectory() as d:
            p = pathlib.Path(d)
            self.assertFalse(config.somali_lists_confirmed(p / "missing.json"))
            (p / "a.json").write_text("{}")
            self.assertFalse(config.somali_lists_confirmed(p / "a.json"))
            (p / "b.json").write_text('{"somali_lists_confirmed": true}')
            self.assertTrue(config.somali_lists_confirmed(p / "b.json"))
            (p / "c.json").write_text("garbage")
            self.assertFalse(config.somali_lists_confirmed(p / "c.json"))


if __name__ == "__main__":
    unittest.main()
