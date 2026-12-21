"""Rate limiter, docs/ai-pipeline.md 9 rule P5, rulings R22. Injected clock, no sleeps."""
import unittest

from brevhjelp_proxy.ratelimit import Decision, RateLimiter

IP = "203.0.113.77"
OTHER = "203.0.113.78"


class Clock:
    def __init__(self, t=1_000_000.0):
        self.t = t

    def __call__(self):
        return self.t


def walk(obj, seen=None):
    """Yield every str/bytes reachable from obj (dicts keys and values, lists, deques, tuples, sets)."""
    seen = set() if seen is None else seen
    if id(obj) in seen:
        return
    seen.add(id(obj))
    if isinstance(obj, (str, bytes, bytearray)):
        yield obj
    elif isinstance(obj, dict):
        for k, v in obj.items():
            yield from walk(k, seen)
            yield from walk(v, seen)
    elif isinstance(obj, (list, tuple, set, frozenset)) or hasattr(obj, "maxlen"):
        for v in obj:
            yield from walk(v, seen)
    elif hasattr(obj, "__dict__"):
        yield from walk(vars(obj), seen)


class RateLimiterTest(unittest.TestCase):
    def setUp(self):
        self.clock = Clock()
        self.rl = RateLimiter(clock=self.clock)

    def test_seventh_in_a_minute_denied(self):
        for _ in range(6):
            self.assertTrue(self.rl.check(IP).allowed)
            self.clock.t += 1
        d = self.rl.check(IP)
        self.assertFalse(d.allowed)
        self.assertGreaterEqual(d.retry_after_s, 1)

    def test_retry_after_is_time_until_oldest_leaves(self):
        for _ in range(6):
            self.rl.check(IP)
        self.clock.t += 10.5
        d = self.rl.check(IP)
        self.assertEqual(d.retry_after_s, 50)  # ceil(49.5)

    def test_allowed_again_after_minute_and_denied_not_counted(self):
        for _ in range(6):
            self.rl.check(IP)
        for _ in range(5):
            self.assertFalse(self.rl.check(IP).allowed)
        self.clock.t += 60
        self.assertTrue(self.rl.check(IP).allowed)

    def test_forty_first_in_an_hour_denied(self):
        for i in range(40):
            self.assertTrue(self.rl.check(IP).allowed, i)
            self.clock.t += 10  # 6 per minute never exceeded
        d = self.rl.check(IP)  # hourly window full
        self.assertFalse(d.allowed)
        self.assertGreaterEqual(d.retry_after_s, 1)
        self.assertEqual(d.retry_after_s, 3200)  # oldest at t0, now t0+400

    def test_other_ip_unaffected(self):
        for _ in range(7):
            self.rl.check(IP)
        self.assertTrue(self.rl.check(OTHER).allowed)

    def test_rotation_empties_table_and_changes_salt(self):
        self.rl.check(IP)
        old_salt = self.rl._salt
        self.assertEqual(len(self.rl._table), 1)
        self.clock.t += 86_400
        self.rl.check(OTHER)
        self.assertNotEqual(self.rl._salt, old_salt)
        self.assertEqual(len(self.rl._table), 1)  # only the new request
        for _ in range(5):
            self.assertTrue(self.rl.check(IP).allowed)  # IP counter restarted

    def test_idle_keys_pruned(self):
        for i in range(50):
            self.rl.check(f"198.51.100.{i}")
        self.clock.t += 3601
        self.rl.check(IP)
        self.assertEqual(len(self.rl._table), 1)

    def test_rawIpNeverStored(self):
        for _ in range(9):
            self.rl.check(IP)
            self.clock.t += 1
        self.rl.check(OTHER)
        needles = [IP.encode(), IP]
        for item in walk(vars(self.rl)):
            for n in needles:
                if isinstance(item, str):
                    self.assertNotIn(n if isinstance(n, str) else n.decode(), item)
                else:
                    self.assertNotIn(n if isinstance(n, bytes) else n.encode(), bytes(item))
        # keys are 32-byte digests
        self.assertTrue(all(isinstance(k, bytes) and len(k) == 32 for k in self.rl._table))

    def test_decision_shape(self):
        self.assertEqual(self.rl.check(IP), Decision(True, 0))


if __name__ == "__main__":
    unittest.main()
