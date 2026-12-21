"""The client variant of an explanation, docs/ai-pipeline.md section 8.

Rows are evaluated in order and the first match wins. Input is the verified output.
"""
from __future__ import annotations

from brevhjelp_proxy.schema_check import validate

_DATE_BEARING = frozenset({"vedtak", "varsel", "krav", "innkalling"})


def variant(expl: dict | None) -> str:
    """Return "Result", "LowA" (Low Confidence A) or "LowB" (Low Confidence B, partial)."""
    if expl is None or validate(expl):                                    # row 1
        return "LowA"
    if expl["confidence"] == "low" or expl["needs_human_help"] is True:   # row 2
        return "LowA"
    if expl["letter_type"] in _DATE_BEARING and expl["deadline"] is None:  # row 3
        return "LowB"
    return "Result"                                                       # rows 4, 5
