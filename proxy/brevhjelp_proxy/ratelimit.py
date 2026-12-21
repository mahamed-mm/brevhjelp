"""IP-free rate limiting, docs/ai-pipeline.md 9 rule P5, ruling R22.

The table is keyed by HMAC-SHA256(salt, ip); the salt is random, in memory only, and
replaced (with the table emptied) every `rotation_s`. The IP itself, or any unsalted
form of it, is never kept. Sliding windows of request timestamps; a denied request is
not counted. Standard library only; nothing here logs.
"""
from __future__ import annotations

import hmac
import math
import secrets
import threading
import time
from collections import deque
from typing import Callable, NamedTuple

_MINUTE = 60
_HOUR = 3600
_PRUNE_EVERY_S = 60


class Decision(NamedTuple):
    allowed: bool
    retry_after_s: int


class RateLimiter:
    def __init__(self, per_minute: int = 6, per_hour: int = 40, rotation_s: int = 86_400,
                 clock: Callable[[], float] = time.time) -> None:
        self._per_minute = per_minute
        self._per_hour = per_hour
        self._rotation_s = rotation_s
        self._clock = clock
        self._lock = threading.Lock()
        now = clock()
        self._salt = secrets.token_bytes(32)
        self._rotated_at = now
        self._pruned_at = now
        # key digest -> (minute window, hour window), each a deque of timestamps
        self._table: dict[bytes, tuple[deque, deque]] = {}

    def check(self, ip: str) -> Decision:
        with self._lock:
            now = self._clock()
            if now - self._rotated_at >= self._rotation_s:
                self._salt = secrets.token_bytes(32)
                self._table = {}
                self._rotated_at = now
                self._pruned_at = now
            elif now - self._pruned_at >= _PRUNE_EVERY_S:
                self._prune(now)
            key = hmac.new(self._salt, ip.encode(), "sha256").digest()
            minute, hour = self._table.setdefault(key, (deque(), deque()))
            self._expire(minute, now - _MINUTE)
            self._expire(hour, now - _HOUR)
            wait = 0.0
            if len(minute) >= self._per_minute:
                wait = max(wait, minute[0] + _MINUTE - now)
            if len(hour) >= self._per_hour:
                wait = max(wait, hour[0] + _HOUR - now)
            if wait > 0 or (self._per_minute <= 0 or self._per_hour <= 0):
                return Decision(False, max(1, math.ceil(wait)))
            minute.append(now)
            hour.append(now)
            return Decision(True, 0)

    @staticmethod
    def _expire(window: deque, cutoff: float) -> None:
        while window and window[0] <= cutoff:
            window.popleft()

    def _prune(self, now: float) -> None:
        for key in list(self._table):
            minute, hour = self._table[key]
            self._expire(minute, now - _MINUTE)
            self._expire(hour, now - _HOUR)
            if not minute and not hour:
                del self._table[key]
        self._pruned_at = now
