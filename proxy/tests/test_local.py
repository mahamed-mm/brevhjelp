"""The localhost dev server's Phase 10 switches: --no-rate-limit and --delay-s."""
import contextlib
import io
import json
import os
import threading
import unittest
import urllib.error
import urllib.request
from unittest import mock

from brevhjelp_proxy import local

BODY = json.dumps({"schema_version": "1.0", "text": "Hei, dette er et brev.",
                   "page_count": 1}).encode()


class LocalServerTests(unittest.TestCase):
    def setUp(self):
        env = mock.patch.dict(os.environ)  # make_server sets BREVHJELP_PROVIDER
        env.start()
        self.addCleanup(env.stop)
        out = contextlib.redirect_stdout(io.StringIO())  # the handler's log lines
        out.__enter__()
        self.addCleanup(out.__exit__, None, None, None)
        self.opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

    def serve(self, *flags, **kwargs):
        server = local.make_server(["--port", "0", *flags], **kwargs)
        thread = threading.Thread(target=server.serve_forever, args=(0.01,))
        thread.start()

        def stop():
            server.shutdown()
            thread.join()
            server.server_close()

        self.addCleanup(stop)
        return f"http://127.0.0.1:{server.server_address[1]}/v1/explain"

    def post(self, url):
        request = urllib.request.Request(url, BODY, {"Content-Type": "application/json"})
        try:
            with self.opener.open(request, timeout=5) as response:
                return response.status
        except urllib.error.HTTPError as error:
            error.close()
            return error.code

    def test_no_rate_limit_allows_20_posts_in_a_minute(self):
        url = self.serve("--no-rate-limit")
        self.assertEqual([self.post(url) for _ in range(20)], [200] * 20)

    def test_default_still_limits(self):
        url = self.serve()
        self.assertEqual([self.post(url) for _ in range(7)], [200] * 6 + [429])

    def test_flags_refused_for_bedrock_and_fault(self):
        for provider in ("bedrock", "fault"):
            for flags in (["--no-rate-limit"], ["--delay-s", "6"]):
                with self.subTest(provider=provider, flags=flags):
                    err = io.StringIO()
                    with contextlib.redirect_stderr(err), self.assertRaises(SystemExit):
                        local.make_server(["--port", "0", "--provider", provider, *flags])
                    self.assertIn("need --provider fixture", err.getvalue())

    def test_delay_waits(self):
        slept = []
        url = self.serve("--delay-s", "6", sleep=slept.append)
        self.assertEqual(self.post(url), 200)
        self.assertEqual(slept, [6])


if __name__ == "__main__":
    unittest.main()
