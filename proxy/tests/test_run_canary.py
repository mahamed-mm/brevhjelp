"""The staging canary script, offline: fake HTTP and fake boto3 clients, no network."""
import contextlib
import io
import json
import socket
import unittest
from unittest import mock

from canary import run_canary

GROUPS = "/aws/lambda/s-explain,/aws/lambda/s-canary-fault"
ARGV = ["--url", "https://a.example", "--fault-url", "https://b.example/",
        "--region", "eu-north-1", "--log-groups", GROUPS]


class FakeHttp:
    def __init__(self, override=None):
        self.calls = []
        self.override = override or {}
        self.oks = 0

    def __call__(self, url, body):
        data = json.loads(body) if len(body) <= 49152 else None
        self.calls.append((url, body))
        text = data["text"] if data else ""
        if data is None:
            return self.override.get("oversized", 413)
        if "CANARY-FAULT:ok" in text:
            self.oks += 1
            return self.override.get("rate", 429 if self.oks >= 7 else 200)
        for mode in ("5xx", "timeout", "schema_echo"):
            if "CANARY-FAULT:" + mode in text:
                return self.override.get(mode, {"5xx": 502, "timeout": 504, "schema_echo": 200}[mode])
        return self.override.get("success", 200)


class FakeLogs:
    def __init__(self, leak=None, status="Complete", polls=0, rows=1):
        self.leak, self.status, self.polls, self.queries = leak, status, polls, []
        self.rows = rows

    def start_query(self, **kw):
        self.queries.append(kw)
        return {"queryId": "q"}

    def get_query_results(self, queryId):
        if self.polls > 0:
            self.polls -= 1
            return {"status": "Running"}
        rows = [[{"field": "@message", "value": self.leak or "clean line"}]] * self.rows
        return {"status": self.status, "results": rows}


class FakeTrail:
    def __init__(self, leak=None):
        self.leak, self.calls = leak, 0

    def lookup_events(self, **kw):
        self.calls += 1
        if self.calls == 1:
            return {"Events": [{"CloudTrailEvent": "{}"}], "NextToken": "n"}
        return {"Events": [{"CloudTrailEvent": self.leak or "{}"}]}


class FakeBedrock:
    def __init__(self, config):
        self.config = config

    def get_model_invocation_logging_configuration(self):
        return self.config


class Env:
    def __init__(self, logs=None, trail=None, bedrock=None):
        self.logs = logs or FakeLogs()
        self.trail = trail or FakeTrail()
        self.bedrock = bedrock or FakeBedrock({})
        self.regions = []

    def __call__(self, name, region):
        self.regions.append(region)
        return {"logs": self.logs, "cloudtrail": self.trail, "bedrock": self.bedrock}[name]


def run(http=None, env=None, sleeps=None):
    http, env = http or FakeHttp(), env or Env()
    sleeps = [] if sleeps is None else sleeps
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = run_canary.main(ARGV, http=http, clients=env, sleep=sleeps.append)
    return code, out.getvalue(), http, env


class SocketGuard(unittest.TestCase):
    def setUp(self):
        for name in ("socket", "create_connection", "getaddrinfo"):
            p = mock.patch.object(socket, name, side_effect=AssertionError("network"))
            p.start()
            self.addCleanup(p.stop)


class Paths(SocketGuard):
    def test_all_clean_exits_zero(self):
        code, out, _, _ = run()
        self.assertEqual(code, 0, out)

    def test_sends_exactly_the_planned_requests(self):
        _, _, http, _ = run()
        self.assertEqual(len(http.calls), 12)
        urls = [u for u, _ in http.calls]
        self.assertEqual(urls[0], "https://a.example/v1/explain")
        self.assertTrue(all(u == "https://b.example/v1/explain" for u in urls[1:]))
        texts = [json.loads(b)["text"] for _, b in http.calls if len(b) <= 49152]
        self.assertTrue("CANARY-FAULT" not in texts[0])
        markers = [t.split("CANARY-FAULT:")[1] for t in texts[1:]]
        self.assertEqual(markers, ["5xx", "timeout", "schema_echo"] + ["ok"] * 7)
        self.assertEqual(len(http.calls[4][1]), 49153)

    def test_every_request_carries_canary_and_digit_run(self):
        _, _, http, _ = run()
        for _, body in http.calls:
            text = body.decode()
            self.assertIn("010203 12345", text)
            self.assertIn("CANARY-", text)

    def test_body_shape(self):
        _, _, http, _ = run()
        data = json.loads(http.calls[0][1])
        self.assertEqual(set(data), {"schema_version", "text", "page_count"})

    def test_wrong_status_fails(self):
        for key in ("success", "5xx", "timeout", "schema_echo", "oversized", "rate"):
            code, out, _, _ = run(http=FakeHttp({key: 500}))
            self.assertEqual(code, 1, key)
            self.assertIn("FAIL", out)

    def test_transport_failure_fails(self):
        code, _, _, _ = run(http=FakeHttp({"success": None}))
        self.assertEqual(code, 1)

    def test_waits_90_seconds(self):
        sleeps = []
        run(sleeps=sleeps)
        self.assertEqual(sleeps[0], 90)


class Sinks(SocketGuard):
    def _canary_of(self, http):
        for _, body in http.calls:
            text = json.loads(body)["text"] if len(body) <= 49152 else ""
            if "CANARY-" in text:
                return text.split("Referanse ")[1].split(".")[0]

    def test_log_hit_in_either_group_fails(self):
        for needle in ("010203 12345", "01020312345"):
            leak = "x " + needle + " y"
            code, out, _, _ = run(env=Env(logs=FakeLogs(leak=leak)))
            self.assertEqual(code, 1)
            self.assertIn("hits 1", out)

    def test_canary_in_logs_fails_and_is_not_printed(self):
        captured = {}

        class Leaky(FakeLogs):
            def get_query_results(inner, queryId):
                canary = self._canary_of(captured["http"])
                inner.leak = "line " + canary
                return super().get_query_results(queryId)

        http = FakeHttp()
        captured["http"] = http
        code, out, _, _ = run(http=http, env=Env(logs=Leaky()))
        self.assertEqual(code, 1)
        self.assertNotIn(self._canary_of(http), out)
        self.assertNotIn("01020312345", out)
        self.assertNotIn("010203 12345", out)

    def test_cloudtrail_hit_fails(self):
        code, out, _, env = run(env=Env(trail=FakeTrail(leak="a 01020312345")))
        self.assertEqual(code, 1)
        self.assertEqual(env.trail.calls, 2)

    def test_invocation_logging_configured_fails(self):
        code, _, _, _ = run(env=Env(bedrock=FakeBedrock({"loggingConfig": {"s3Config": {}}})))
        self.assertEqual(code, 1)

    def test_empty_logging_config_ok(self):
        code, _, _, _ = run(env=Env(bedrock=FakeBedrock({"loggingConfig": {}})))
        self.assertEqual(code, 0)

    def test_query_never_carries_canary(self):
        _, _, http, env = run()
        canary = self._canary_of(http)
        self.assertEqual(len(env.logs.queries), 2)
        for q in env.logs.queries:
            self.assertNotIn(canary, json.dumps(q))
            self.assertEqual(q["queryString"], "fields @message | limit 10000")
            self.assertEqual(q["endTime"] - q["startTime"], 3600)

    def test_query_polls_then_completes(self):
        sleeps = []
        code, _, _, _ = run(env=Env(logs=FakeLogs(polls=3)), sleeps=sleeps)
        self.assertEqual(code, 0)
        self.assertEqual(sleeps.count(2), 3)

    def test_query_cap_fails(self):
        sleeps = []
        code, out, _, _ = run(env=Env(logs=FakeLogs(polls=10_000)), sleeps=sleeps)
        self.assertEqual(code, 1)
        self.assertLessEqual(sum(sleeps[1:]), 2 * 120)

    def test_full_result_page_is_truncated_and_fails(self):
        code, out, _, _ = run(env=Env(logs=FakeLogs(rows=10_000)))
        self.assertEqual(code, 1)
        self.assertEqual(out.count("log search truncated"), 2)  # both groups
        self.assertIn("canary FAILED", out)

    def test_one_under_the_limit_is_searched(self):
        code, out, _, _ = run(env=Env(logs=FakeLogs(rows=9_999)))
        self.assertEqual(code, 0)
        self.assertNotIn("truncated", out)

    def test_query_failed_status_fails(self):
        code, _, _, _ = run(env=Env(logs=FakeLogs(status="Failed")))
        self.assertEqual(code, 1)

    def test_region_passed(self):
        _, _, _, env = run()
        self.assertEqual(set(env.regions), {"eu-north-1"})

    def test_canary_differs_per_run(self):
        a, b = FakeHttp(), FakeHttp()
        run(http=a)
        run(http=b)
        self.assertNotEqual(self._canary_of(a), self._canary_of(b))


if __name__ == "__main__":
    unittest.main()
