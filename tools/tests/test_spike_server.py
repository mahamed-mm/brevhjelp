import http.client
import io
import os
import sys
import threading
import unittest
from http.server import ThreadingHTTPServer

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import spike_server  # noqa: E402


class ParseArgsTests(unittest.TestCase):
    def test_defaults(self):
        args = spike_server.parse_args([])
        self.assertEqual((args.mode, args.port), ("ok", 8765))

    def test_modes(self):
        for mode in spike_server.MODES:
            self.assertEqual(spike_server.parse_args(["--mode", mode]).mode, mode)

    def test_bad_mode_exits(self):
        with self.assertRaises(SystemExit):
            spike_server.parse_args(["--mode", "nope"])


class SlowReadTests(unittest.TestCase):
    def test_slow_read_stops_at_time_limit(self):
        slept = []
        rfile = io.BytesIO(b"x" * 10_000)
        read = spike_server.slow_read(rfile, 10_000, 1.0, 3.0, sleep=slept.append)
        self.assertEqual(read, 3 * spike_server.CHUNK)
        self.assertEqual(slept, [1.0, 1.0, 1.0])

    def test_slow_read_stops_at_end_of_body(self):
        rfile = io.BytesIO(b"x" * 1500)
        read = spike_server.slow_read(rfile, 1500, 0.0, 10.0, sleep=lambda _s: None)
        self.assertEqual(read, 1500)

    def test_socket_slow_read_closes_without_answering(self):
        handler = spike_server.make_handler("slow-read", 0, slow_interval=0.0, slow_seconds=0.0)
        server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        conn = http.client.HTTPConnection("127.0.0.1", server.server_address[1], timeout=5)
        self.addCleanup(conn.close)
        with self.assertRaises((http.client.RemoteDisconnected, ConnectionError)):
            conn.request("POST", "/", body=b"x" * 2048)
            conn.getresponse()


if __name__ == "__main__":
    unittest.main()
