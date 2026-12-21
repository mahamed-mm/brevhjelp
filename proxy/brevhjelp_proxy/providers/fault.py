"""Provider for the canary and fault-injection tests; picks its mode from the prompt."""
from __future__ import annotations

import json
import re

from ..schema_check import minimal_low_confidence
from .base import ProviderReply, ProviderTimeout

_MARKER = re.compile(r"CANARY-FAULT:([A-Za-z0-9_]+)")


class FaultProvider:
    """``CANARY-FAULT:<mode>`` in the user message: ok, 5xx, timeout, schema_echo."""

    def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply:
        found = _MARKER.search(user)
        mode = found.group(1) if found else "ok"
        if mode == "5xx":
            return ProviderReply(503, None)
        if mode == "timeout":
            raise ProviderTimeout()
        if mode == "schema_echo":
            return ProviderReply(200, "not json: " + system + user)
        return ProviderReply(200, json.dumps(minimal_low_confidence()))
