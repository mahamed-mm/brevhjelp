"""Strict parsing of the POST /v1/explain request body (rule P8).

Nothing here ever puts letter content in an exception message or repr.
"""

from __future__ import annotations

import json
from dataclasses import dataclass

MAX_BODY_BYTES = 49_152
MAX_TEXT_CHARS = 40_000
MAX_PAGES = 10
SCHEMA_VERSION = "1.0"
_KEYS = frozenset({"schema_version", "text", "page_count"})


class RequestRejected(Exception):
    """A request refused with an HTTP status and an error code; no content."""

    def __init__(self, status: int, code: str) -> None:
        super().__init__(code)
        self.status = status
        self.code = code


@dataclass(frozen=True, repr=False)
class ExplainRequest:
    schema_version: str
    text: str
    page_count: int

    def __repr__(self) -> str:
        return f"ExplainRequest(chars={len(self.text)}, pages={self.page_count})"

    __str__ = __repr__


def _invalid() -> RequestRejected:
    return RequestRejected(400, "invalid_request")


def _no_duplicates(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError("duplicate key")
        obj[key] = value
    return obj


def _is_json(content_type: str | None) -> bool:
    if content_type is None:
        return False
    return content_type.split(";", 1)[0].strip().lower() == "application/json"


def parse_request(body: bytes, content_type: str | None) -> ExplainRequest:
    if len(body) > MAX_BODY_BYTES:
        raise RequestRejected(413, "too_large")
    if not _is_json(content_type):
        raise _invalid()
    try:
        data = json.loads(body.decode("utf-8"), object_pairs_hook=_no_duplicates)
    except (UnicodeDecodeError, ValueError, RecursionError):
        raise _invalid() from None
    if not isinstance(data, dict) or set(data) != _KEYS:
        raise _invalid()
    version, text, pages = data["schema_version"], data["text"], data["page_count"]
    if version != SCHEMA_VERSION or not isinstance(version, str):
        raise _invalid()
    if not isinstance(text, str) or not 1 <= len(text) <= MAX_TEXT_CHARS:
        raise _invalid()
    try:  # a JSON escape can carry a lone surrogate (T3); such text is not valid UTF-8 text
        text.encode("utf-8")
    except UnicodeEncodeError:
        raise _invalid() from None
    if type(pages) is not int or not 1 <= pages <= MAX_PAGES:
        raise _invalid()
    return ExplainRequest(version, text, pages)
