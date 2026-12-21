"""Advice, frame-phrase, URL and digit scans, docs/ai-pipeline.md 9 rule P10 (e, f, f2).

The forbidden phrases are read from the generated system prompt at import (ruling R2),
so the scan and the prompt cannot drift apart. Scans report JSON-pointer field paths,
never field values. Standard library only; nothing here logs.
"""
from __future__ import annotations

import copy
import re

from brevhjelp_proxy.contract import SCHEMA, SYSTEM_PROMPT
from brevhjelp_proxy.contract.normalise import normalise
from brevhjelp_proxy.verify import add_reason

LANGS = ("so", "nb_easy", "en")  # field suffixes: summary_<lang>, what_to_do[].text_<lang>

# --- Forbidden phrases (ruling R2) -------------------------------------------------

_HEADERS = {
    "nb": re.compile(r"Norwegian \(bokmål\), forbidden:"),
    "en": re.compile(r"English, forbidden:"),
    "so": re.compile(r"Somali, forbidden(?: \[SO: [^\]]*\])?:"),
}
_QUOTED = re.compile(r'"([^"]*)"')
_EXCLUDING = ("as an instruction", "(as your voice)")  # these need a reader (R2)


def _blocks(prompt: str) -> dict[str, str]:
    """Each list's text: from its header line to the next blank line or next header.

    In the prompt the three lists follow one another with no blank line between them,
    so a block also ends at the next list's header.
    """
    found: dict[str, list[str]] = {}
    current: list[str] | None = None
    for line in prompt.split("\n"):
        stripped = line.strip()
        lang = next((k for k, rx in _HEADERS.items() if rx.fullmatch(stripped)), None)
        if lang is not None:
            current = found.setdefault(lang, [])
        elif not stripped:
            current = None
        elif current is not None:
            current.append(stripped)
    return {lang: " ".join(lines) for lang, lines in found.items()}


def _phrases(block: str) -> tuple[str, ...]:
    """The quoted phrases of one block, minus those qualified by an _EXCLUDING marker.

    Phrases joined by "/" share the qualifier after the last of them, as in
    '"appeal" / "pay" / "apply" as an instruction'.
    """
    kept: list[str] = []
    group: list[str] = []
    matches = list(_QUOTED.finditer(block))
    for i, m in enumerate(matches):
        group.append(" ".join(m.group(1).split()))
        tail = block[m.end(): matches[i + 1].start() if i + 1 < len(matches) else len(block)]
        if tail.strip() == "/":
            continue
        if not any(marker in tail for marker in _EXCLUDING):
            kept.extend(group)
        group = []
    return tuple(kept)


def _extract_lists(prompt: str) -> dict[str, tuple[str, ...]]:
    blocks = _blocks(prompt)
    lists = {lang: _phrases(blocks.get(lang, "")) for lang in _HEADERS}
    empty = sorted(lang for lang, phrases in lists.items() if not phrases)
    if empty:
        # A prompt edit must not silently switch the advice scan off.
        raise RuntimeError(f"no forbidden phrases found in the system prompt for {empty}")
    return lists


_LISTS = _extract_lists(SYSTEM_PROMPT)
_NORMALISED = {lang: tuple(normalise(p) for p in phrases) for lang, phrases in _LISTS.items()}


def forbidden_phrases(lang: str) -> tuple[str, ...]:
    """The scanned phrases for ``lang`` ("nb", "en" or "so"), as the prompt writes them."""
    if lang not in _LISTS:
        raise ValueError(f"unknown language {lang!r}")
    return _LISTS[lang]


# --- Advice scan (P10 e) -----------------------------------------------------------

_FRAMES = {
    "nb_easy": ("Brevet sier at", "Brevet ber deg om å"),
    "en": ("The letter says", "The letter asks you to"),
    # "so": not checked until the founder sets the Somali frame phrase.
}
_NORMALISED_FRAMES = {k: tuple(normalise(p) for p in v) for k, v in _FRAMES.items()}


def _whole(text: str, phrase: str, start: int = 0) -> int:
    """Index of ``phrase`` in ``text`` with no letter or digit on either side, or -1."""
    i = text.find(phrase, start)
    while i != -1:
        end = i + len(phrase)
        if (i == 0 or not text[i - 1].isalnum()) and (end == len(text) or not text[end].isalnum()):
            return i
        i = text.find(phrase, i + 1)
    return -1


def _scanned_text(expl: dict) -> list[tuple[str, str, str]]:
    """(path, language suffix, value) for each summary and what_to_do text."""
    out = [(f"/summary_{lang}", lang, expl[f"summary_{lang}"]) for lang in LANGS]
    for i, entry in enumerate(expl["what_to_do"]):
        out += [(f"/what_to_do/{i}/text_{lang}", lang, entry[f"text_{lang}"]) for lang in LANGS]
    return out


def advice_hits(expl: dict, *, somali_confirmed: bool) -> list[str]:
    """Paths of summary and what_to_do texts that hold a forbidden phrase, or of item
    texts that do not begin with their frame phrase.

    Every active list is applied to every field (advice in the wrong language is still
    advice); the Somali list is active only when ``somali_confirmed``. Matching is on
    normalised text, whole phrases only (ruling R11).
    """
    active = [p for lang in ("nb", "en") for p in _NORMALISED[lang]]
    if somali_confirmed:
        active += _NORMALISED["so"]
    hits = []
    for path, lang, value in _scanned_text(expl):
        text = normalise(value)
        bad = any(_whole(text, p) != -1 for p in active)
        if not bad and path.startswith("/what_to_do/") and lang in _NORMALISED_FRAMES:
            bad = not any(_whole(text, f) == 0 for f in _NORMALISED_FRAMES[lang])
        if bad:
            hits.append(path)
    return hits


# --- URL scan (P10 f, ruling R9) ---------------------------------------------------

_URL = re.compile(r"https?://|www\.|[a-z0-9-]+\.(no|com|org|net|eu|se|dk)\b", re.IGNORECASE)


def url_hits(expl: dict) -> list[str]:
    """Paths of ``sender``, summaries and what_to_do texts that hold a URL or domain.

    Quotes, contact, official_link and enum fields are not scanned (R9). The text is
    normalised first, so an invisible character cannot split a domain.
    """
    fields = [("/sender", expl["sender"])] + [(p, v) for p, _, v in _scanned_text(expl)]
    return [path for path, value in fields if value is not None and _URL.search(normalise(value))]


# --- Digit scan (P10 f2, ruling R10) -----------------------------------------------

# Between two ASCII digits (R10): at most one separator, plus any number of invisible
# characters, which never count as the separator and never break the run (review I1:
# NBSP, narrow NBSP and Unicode dashes are how typeset numbers are grouped). Written so
# that each gap splits only one way, which keeps a failed match linear.
_INVISIBLE = "[\u00ad\u200b\u200c\u200d\ufeff]"
_SEPARATOR = "[ \t\u00a0\u202f./\\-\u2010-\u2015\u2212]"
_DIGIT_RUN = re.compile(f"[0-9](?:{_INVISIBLE}*(?:{_SEPARATOR}{_INVISIBLE}*)?[0-9]){{9,}}")
NUMBER_REMOVED = "[number removed]"
_TOKEN = re.compile(re.escape(NUMBER_REMOVED))


def _max_length(ref: str) -> int:
    return SCHEMA["$defs"][ref]["maxLength"]


_SUMMARY_MAX = _max_length("plainText")
_ITEM_MAX = _max_length("shortText")


def _blank(value: str, limit: int) -> str:
    out = _DIGIT_RUN.sub(NUMBER_REMOVED, value)
    if len(out) <= limit:
        return out
    # The token is longer than a 10-digit run, so a text near its limit is cut back
    # to stay schema-valid, never through a token.
    cut = limit - 1
    for m in _TOKEN.finditer(out):
        if m.start() < cut < m.end():
            cut = m.start()
    return out[:cut] + "…"


def blank_digits(expl: dict) -> tuple[dict, bool]:
    """Return (a copy of ``expl`` with every run of 10 or more digits in the summaries
    and what_to_do texts replaced by ``[number removed]``, whether anything changed).

    A change adds ``digits_blanked``; confidence is not changed. Quotes are never
    touched: they must stay verbatim.
    """
    out = copy.deepcopy(expl)
    changed = False
    targets = [(out, f"summary_{lang}", _SUMMARY_MAX) for lang in LANGS]
    targets += [(entry, f"text_{lang}", _ITEM_MAX) for entry in out["what_to_do"] for lang in LANGS]
    for container, key, limit in targets:
        if _DIGIT_RUN.search(container[key]):
            container[key] = _blank(container[key], limit)
            changed = True
    if changed:
        add_reason(out, "digits_blanked")
    return out, changed
