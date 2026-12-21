"""The provider seam: everything the explain flow needs from a model backend."""
from __future__ import annotations

from dataclasses import dataclass
from typing import Protocol


@dataclass(frozen=True, repr=False)
class ProviderReply:
    """A provider's answer. ``text`` is None when the provider returned no content."""
    status: int
    text: str | None

    def __repr__(self) -> str:  # never show letter-derived text
        return f"ProviderReply(status={self.status}, chars={len(self.text or '')})"

    __str__ = __repr__


class ProviderTimeout(Exception):
    """The provider did not answer within ``timeout_s``."""


class Provider(Protocol):
    def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply: ...
