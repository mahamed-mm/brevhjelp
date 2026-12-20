#!/usr/bin/env python3
"""Local test server for spike V-G (bytes sent). Standard library only.

Modes:
  ok                   read the body, answer 200
  close-after-headers  read the request headers, then close without reading the body or answering
  delay                read the body, wait --delay seconds, then answer 200

Never logs request bodies: only method, path and byte count.
"""
import argparse
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODES = ("ok", "close-after-headers", "delay")


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--mode", choices=MODES, default="ok")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--delay", type=float, default=30.0, help="seconds (delay mode)")
    return parser.parse_args(argv)


def make_handler(mode, delay):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):  # silence the default request-line logging
            pass

        def _log(self, count):
            sys.stdout.write("%s %s bytes=%d\n" % (self.command, self.path, count))
            sys.stdout.flush()

        def do_POST(self):
            length = int(self.headers.get("Content-Length", "0") or 0)
            if mode == "close-after-headers":
                self._log(length)
                self.close_connection = True
                return
            self.rfile.read(length)  # body is discarded, never logged
            self._log(length)
            if mode == "delay":
                time.sleep(delay)
            self.send_response(200)
            self.send_header("Content-Length", "0")
            self.end_headers()

        do_GET = do_POST

    return Handler


def main(argv=None):
    args = parse_args(sys.argv[1:] if argv is None else argv)
    server = ThreadingHTTPServer(("0.0.0.0", args.port), make_handler(args.mode, args.delay))
    sys.stdout.write("spike_server mode=%s port=%d\n" % (args.mode, args.port))
    sys.stdout.flush()
    server.serve_forever()


if __name__ == "__main__":
    main()
