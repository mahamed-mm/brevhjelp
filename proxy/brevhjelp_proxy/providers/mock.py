"""Scripted and fixture-backed providers for tests, evals and the offline canary."""
from __future__ import annotations

import json
from pathlib import Path
from typing import Callable

from .base import ProviderReply

OPEN = "<<<LETTER_TEXT>>>"
CLOSE = "<<<END_LETTER_TEXT>>>"
ESCAPED_OPEN = "<< <LETTER_TEXT>>>"
ESCAPED_CLOSE = "<< <END_LETTER_TEXT>>>"


class MockProvider:
    """Replays ``replies`` in order; an Exception in the list is raised.

    ``delays_s[i]`` is passed to ``advance`` (a fake clock) before call i answers.
    ``calls`` records (system, user, timeout_s) for every call.
    """

    def __init__(self, replies: list[ProviderReply | Exception],
                 delays_s: list[float] | None = None, *,
                 advance: Callable[[float], None] | None = None) -> None:
        self._replies = list(replies)
        self._delays = list(delays_s or [])
        self._advance = advance
        self.calls: list[tuple[str, str, float]] = []

    def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply:
        index = len(self.calls)
        self.calls.append((system, user, timeout_s))
        if self._advance is not None and index < len(self._delays):
            self._advance(self._delays[index])
        reply = self._replies[index]
        if isinstance(reply, Exception):
            raise reply
        return reply


def letter_block(user: str) -> str:
    """The letter text between the delimiters, with the R4 escaping undone."""
    start = user.index(OPEN + "\n") + len(OPEN) + 1
    end = user.index("\n" + CLOSE, start)
    return user[start:end].replace(ESCAPED_OPEN, OPEN).replace(ESCAPED_CLOSE, CLOSE)


class FixtureProvider:
    """Replies with the expected output of the letter file whose text matches."""

    def __init__(self, letters_dir: Path) -> None:
        self._by_text: dict[str, str] = {}
        head = "## Letter text (as recognised)\n"
        for path in sorted(Path(letters_dir).glob("L[0-9][0-9]-*.md")):
            md = path.read_text(encoding="utf-8")
            start = md.index(head) + len(head)
            end = md.index("\n## Expected output", start)
            block = md.index("```json\n", end) + len("```json\n")
            expected = json.loads(md[block:md.index("\n```", block)])
            self._by_text[md[start:end].strip()] = json.dumps(expected, ensure_ascii=False)

    def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply:
        expected = self._by_text.get(letter_block(user).strip())
        return ProviderReply(200, expected if expected is not None else "{}")
