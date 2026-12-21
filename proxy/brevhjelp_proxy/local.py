"""Localhost-only dev server for the app's Phase 10 work (rule R27).

`python3 -m brevhjelp_proxy.local --provider fixture --port 8787`. Binds 127.0.0.1 only.
http.server's own request and error logging is switched off: it would write to stderr.
"""
from __future__ import annotations

import argparse
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from . import config
from .handler import handle
from .ratelimit import RateLimiter
from .request import MAX_BODY_BYTES


class _Server(ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client_address) -> None:  # default prints a traceback
        pass


def _make_handler(provider, limiter):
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


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="brevhjelp_proxy.local")
    parser.add_argument("--provider", choices=("fixture", "fault", "bedrock"), default="fixture")
    parser.add_argument("--port", type=int, default=8787)
    args = parser.parse_args(argv)
    os.environ["BREVHJELP_PROVIDER"] = args.provider
    server = _Server(("127.0.0.1", args.port),
                     _make_handler(config.provider_from_env(), RateLimiter()))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
