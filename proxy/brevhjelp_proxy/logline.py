"""The single fixed-field log line, docs/ai-pipeline.md 9 rule P3, ruling R21.

Exactly ten keys, one JSON line per request. Validation errors name the field, never
the value. Nothing else in the proxy writes to stdout, stderr or logging. Standard library only.
"""
from __future__ import annotations

import json
import re
import secrets
import sys
import time
from dataclasses import dataclass, fields

_TS = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z")
_RID = re.compile(r"[0-9a-f]{16}")
_INTS = ("status", "latency_ms", "req_kb", "resp_kb", "quote_failures")
_OPT_INTS = ("provider_status", "provider_ms")


def kb(n_bytes: int) -> int:
    """Floor of bytes / 1024."""
    return n_bytes // 1024


def new_rid() -> str:
    return secrets.token_hex(8)


def utc_ts(epoch: float | None = None) -> str:
    """UTC `YYYY-MM-DDTHH:MM:SS.mmmZ`, milliseconds truncated."""
    t = time.time() if epoch is None else epoch
    whole = int(t // 1)
    ms = int((t - whole) * 1000 + 1e-6)
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(whole)) + f".{min(ms, 999):03d}Z"


def _is_int(v: object) -> bool:
    return isinstance(v, int) and not isinstance(v, bool)


@dataclass(frozen=True)
class LogFields:
    ts: str
    status: int
    latency_ms: int
    req_kb: int
    resp_kb: int
    provider_status: int | None
    provider_ms: int | None
    rate_limit: str
    quote_failures: int
    rid: str

    def __post_init__(self) -> None:
        if not isinstance(self.ts, str):
            raise TypeError("ts must be a string")
        if not _TS.fullmatch(self.ts):
            raise ValueError("ts has the wrong format")
        for name in _INTS:
            if not _is_int(getattr(self, name)):
                raise TypeError(f"{name} must be an int")
        for name in _OPT_INTS:
            v = getattr(self, name)
            if v is not None and not _is_int(v):
                raise TypeError(f"{name} must be an int or None")
        if not isinstance(self.rate_limit, str):
            raise TypeError("rate_limit must be a string")
        if self.rate_limit not in ("allow", "deny"):
            raise ValueError("rate_limit must be allow or deny")
        if not isinstance(self.rid, str):
            raise TypeError("rid must be a string")
        if not _RID.fullmatch(self.rid):
            raise ValueError("rid must be 16 lowercase hex characters")


def emit(fields_: LogFields, stream=None) -> None:
    """Write the one line, then flush. `stream` defaults to the current sys.stdout."""
    out = sys.stdout if stream is None else stream
    record = {f.name: getattr(fields_, f.name) for f in fields(fields_)}
    out.write(json.dumps(record, separators=(",", ":"), ensure_ascii=True) + "\n")
    out.flush()
