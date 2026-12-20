import os
import sys
import unittest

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


if __name__ == "__main__":
    unittest.main()
