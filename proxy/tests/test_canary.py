"""Canary test: no letter text reaches any log, stream, warning, hook or header, on any path.

Rule P2, DPIA R-2, architecture 9.6. Ruling: error responses never hold the canary or the
digit run; a 200 may hold them only inside ``*_source_quote`` fields. The canary is random per
run and is never printed: failure messages name the path and the sink only.
"""
import contextlib
import copy
import io
import json
import logging
import secrets
import sys
import unittest
import warnings

from brevhjelp_proxy import handler
from brevhjelp_proxy.providers.base import ProviderReply
from brevhjelp_proxy.providers.fault import FaultProvider
from brevhjelp_proxy.providers.mock import MockProvider
from brevhjelp_proxy.ratelimit import RateLimiter
from brevhjelp_proxy.request import MAX_BODY_BYTES

from tests.test_verify import letters

CANARY = "CANARY-" + secrets.token_hex(8)
DIGITS = "010203 12345"  # never-valid prefix
NEEDLES = (CANARY, DIGITS, DIGITS.replace(" ", ""))
IP = "203.0.113.9"
_, L01_TEXT, L01_EXPECTED = letters()[0]
LETTER = L01_TEXT + "\n\n" + CANARY + " " + DIGITS
ADVICE = copy.deepcopy(L01_EXPECTED)
ADVICE["summary_en"] = "We recommend that you wait."


class _Collect(logging.Handler):
    def __init__(self):
        super().__init__(logging.DEBUG)
        self.seen = []

    def emit(self, record):
        self.seen.append(self.format(record) + repr(record.args) + repr(record.exc_info))


@contextlib.contextmanager
def capture():
    """Yield {sink name: text}, filled in as the block runs."""
    out, err = io.StringIO(), io.StringIO()
    handlers, hooked = _Collect(), []
    root, own = logging.getLogger(), logging.getLogger("brevhjelp_proxy")
    old_levels = (root.level, own.level)
    old_hook = sys.excepthook
    sys.excepthook = lambda *args: hooked.append(repr(args))
    root.addHandler(handlers)
    own.addHandler(handlers)
    root.setLevel(logging.DEBUG)
    own.setLevel(logging.DEBUG)
    sinks = {}
    try:
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                yield sinks
        sinks["warnings"] = "\n".join(str(w.message) for w in caught)
    finally:
        root.removeHandler(handlers)
        own.removeHandler(handlers)
        root.setLevel(old_levels[0])
        own.setLevel(old_levels[1])
        sys.excepthook = old_hook
        sinks["stdout"], sinks["stderr"] = out.getvalue(), err.getvalue()
        sinks["logging"] = "\n".join(handlers.seen)
        sinks["excepthook"] = "\n".join(hooked)


def body_for(text: str) -> bytes:
    return json.dumps({"schema_version": "1.0", "text": text, "page_count": 1}).encode()


def without_quotes(node):
    """The JSON value with every ``*_source_quote`` and bare ``source_quote`` field dropped
    (contact and what_to_do items carry the bare one)."""
    if isinstance(node, dict):
        return {k: without_quotes(v) for k, v in node.items()
                if not (k == "source_quote" or k.endswith("_source_quote"))}
    if isinstance(node, list):
        return [without_quotes(v) for v in node]
    return node


class Boom:
    def complete(self, system, user, *, timeout_s):
        raise RuntimeError("provider failed on " + CANARY + " " + DIGITS)


class CanaryTests(unittest.TestCase):
    def send(self, body, provider, limiter=None):
        return handler.handle("POST", "/v1/explain", {"content-type": "application/json"}, body,
                              IP, provider=provider, limiter=limiter or RateLimiter(),
                              somali_confirmed=False)

    def check(self, path, responses, sinks, expect_status):
        for name, text in sinks.items():
            for needle in NEEDLES:
                self.assertNotIn(needle, text, f"{path}: letter text found in {name}")
        for resp in responses:
            for key, value in resp.headers.items():
                for needle in NEEDLES:
                    self.assertNotIn(needle, f"{key}: {value}", f"{path}: letter text in a header")
            shown = resp.body.decode("utf-8")
            if resp.status != 200:
                for needle in NEEDLES:
                    self.assertNotIn(needle, shown, f"{path}: letter text in an error body")
            else:
                stripped = json.dumps(without_quotes(json.loads(shown)), ensure_ascii=False)
                for needle in NEEDLES:
                    self.assertNotIn(needle, stripped, f"{path}: letter text outside quotes")
        self.assertEqual([r.status for r in responses], expect_status, f"{path}: status")

    def test_no_canary_on_any_path(self):
        fault = lambda mode: body_for(f"CANARY-FAULT:{mode}\n{CANARY} {DIGITS}")  # noqa: E731
        paths = {
            "success": (lambda: [self.send(body_for(LETTER),
                                           MockProvider([ProviderReply(200, json.dumps(L01_EXPECTED))]))],
                        [200]),
            "provider 5xx": (lambda: [self.send(fault("5xx"), FaultProvider())], [502]),
            "provider timeout": (lambda: [self.send(fault("timeout"), FaultProvider())], [504]),
            "schema failure, echoing provider": (
                lambda: [self.send(fault("schema_echo"), FaultProvider())], [200]),
            "advice fallback": (
                lambda: [self.send(body_for(LETTER), MockProvider(
                    [ProviderReply(200, json.dumps(ADVICE))] * 2))], [200]),
            "oversized": (lambda: [self.send(
                body_for(CANARY + " " + DIGITS + " " + "x" * MAX_BODY_BYTES), FaultProvider())],
                [413]),
            "unexpected exception": (lambda: [self.send(body_for(LETTER), Boom())], [500]),
        }

        def rate_limited():
            limiter = RateLimiter(per_minute=6, per_hour=40)
            return [self.send(fault("ok"), FaultProvider(), limiter) for _ in range(7)]

        paths["rate-limited (7th request)"] = (rate_limited, [200] * 6 + [429])
        for path, (action, statuses) in paths.items():
            with self.subTest(path=path):
                with capture() as sinks:
                    responses = action()
                self.check(path, responses, sinks, statuses)

    def test_capture_detects_each_sink(self):
        """The harness itself sees a canary written to every sink."""
        with capture() as sinks:
            print(CANARY)
            print(CANARY, file=sys.stderr)
            logging.getLogger("brevhjelp_proxy").warning("x %s", CANARY)
            warnings.warn(CANARY)
            sys.excepthook(RuntimeError, RuntimeError(CANARY), None)
        for name in ("stdout", "stderr", "logging", "warnings", "excepthook"):
            self.assertIn(CANARY, sinks[name], f"capture misses {name}")


if __name__ == "__main__":
    unittest.main()
