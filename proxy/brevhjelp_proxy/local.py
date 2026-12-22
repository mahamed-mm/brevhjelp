"""Localhost-only dev server for the app's Phase 10 work (rule R27).

`python3 -m brevhjelp_proxy.local --provider fixture --port 8787`. Binds 127.0.0.1 only.
http.server's own request and error logging is switched off: it would write to stderr.

For the app's UI tests only, and only with the fixture provider: `--no-rate-limit`, and
`--delay-s N`, which waits N seconds once before answering each POST (/health is not delayed).
"""
from __future__ import annotations

import argparse
import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Callable

from . import config
from .handler import handle
from .ratelimit import Decision, RateLimiter
from .request import MAX_BODY_BYTES


class _Server(ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client_address) -> None:  # default prints a traceback
        pass


class _NoLimit:
    def check(self, ip: str) -> Decision:
        return Decision(True, 0)


def _make_handler(provider, limiter, delay_s, sleep):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.0"

        def log_message(self, format, *args) -> None:
            pass

        def log_error(self, format, *args) -> None:
            pass

        def _serve(self) -> None:
            try:
                length = max(0, int(self.headers.get("Content-Length") or 0))
            except ValueError:
                length = 0
            body = self.rfile.read(min(length, MAX_BODY_BYTES + 1)) if length else b""
            if delay_s and self.command == "POST":
                sleep(delay_s)
            response = handle(self.command, self.path.split("?", 1)[0],
                              {k.lower(): v for k, v in self.headers.items()}, body,
                              self.client_address[0], provider=provider, limiter=limiter)
            self.send_response_only(response.status)
            for name, value in response.headers.items():
                self.send_header(name, value)
            self.send_header("Content-Length", str(len(response.body)))
            self.send_header("Connection", "close")
            self.end_headers()
            self.wfile.write(response.body)

        do_GET = do_POST = do_PUT = do_DELETE = do_PATCH = do_HEAD = do_OPTIONS = _serve

    return Handler


def make_server(argv: list[str] | None = None,
                *, sleep: Callable[[float], None] = time.sleep) -> ThreadingHTTPServer:
    parser = argparse.ArgumentParser(prog="brevhjelp_proxy.local")
    parser.add_argument("--provider", choices=("fixture", "fault", "bedrock"), default="fixture")
    parser.add_argument("--port", type=int, default=8787)
    parser.add_argument("--no-rate-limit", action="store_true")
    parser.add_argument("--delay-s", type=float, default=0, metavar="N")
    args = parser.parse_args(argv)
    if args.provider != "fixture" and (args.no_rate_limit or args.delay_s):
        parser.error("--no-rate-limit and --delay-s need --provider fixture")
    if args.delay_s < 0:
        parser.error("--delay-s must not be negative")
    os.environ["BREVHJELP_PROVIDER"] = args.provider
    limiter = _NoLimit() if args.no_rate_limit else RateLimiter()
    handler = _make_handler(config.provider_from_env(), limiter, args.delay_s, sleep)
    return _Server(("127.0.0.1", args.port), handler)


def main(argv: list[str] | None = None) -> None:
    server = make_server(argv)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
