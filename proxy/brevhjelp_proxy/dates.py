"""Norwegian dates and periods for the deadline checks of docs/ai-pipeline.md 7.2.

Mirrors DocumentCore/Sources/LetterSchema/NorwegianDates.swift rule for rule. Quotes
are normalised (7.1) before parsing, so month names match in any case. Nynorsk month
names are spelled the same as bokmål. Standard library only.
"""
from __future__ import annotations

import calendar
import re
import unicodedata
from datetime import date, timedelta

from brevhjelp_proxy.contract.normalise import normalise

_MONTHS = (
    "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
    "oktober", "november", "desember",
)

# Same order as the Swift alternation (leftmost alternative wins).
_NUMBER_WORDS = (
    ("fjorten", 14), ("tretti", 30), ("seks", 6), ("fire", 4), ("åtte", 8), ("ett", 1),
    ("fem", 5), ("sju", 7), ("syv", 7), ("tre", 3), ("en", 1), ("to", 2), ("ni", 9), ("ti", 10),
)
_NUMBER_VALUES = dict(_NUMBER_WORDS)

# Longest alternative first, so that "dager" is not read as "dag".
_UNITS = ("dager", "dagar", "dag", "uker", "uke", "veker", "veke", "måneder", "måned", "månader", "månad")
_DAY_UNITS = frozenset({"dag", "dager", "dagar"})
_WEEK_UNITS = frozenset({"uke", "uker", "veke", "veker"})
_MONTH_UNITS = frozenset({"måned", "måneder", "månad", "månader"})

# ICU's \s (Unicode White_Space). Python's \s also matches U+001C–U+001F, ICU's does not.
_WS = "[\t\n\x0b\x0c\r \x85\xa0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]"

# \d is Unicode Nd in both ICU and Python; groups that are not ASCII are skipped below,
# as Swift's Int() rejects them.
_NUMERIC = re.compile(r"(?<!\d)(\d{1,2})\.(\d{1,2})\.(\d{4}|\d{2})(?!\d)")
_NAMED = re.compile(
    r"(?<!\d)(\d{1,2})\.?" + _WS + "*(" + "|".join(_MONTHS) + ")" + _WS + r"*(\d{4})(?!\d)"
)
# The Swift lookbehind (?<![\p{L}\d]) is applied by hand in parse_period: Python's re
# has no \p{L}.
_PERIOD = re.compile(
    r"(\d+|" + "|".join(w for w, _ in _NUMBER_WORDS) + ")" + _WS + "*(" + "|".join(_UNITS) + ")"
)
_ISO = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")
_INT_MAX = 2**63 - 1  # Swift Int on 64-bit platforms.


def _ascii_int(s: str) -> int | None:
    if not (s.isascii() and s.isdigit()):
        return None
    n = int(s)
    return n if n <= _INT_MAX else None


def _valid(year: int, month: int, day: int) -> date | None:
    try:
        return date(year, month, day)
    except ValueError:
        return None


def parse_dates(s: str) -> list[date]:
    """Every valid date in ``s``, in order of appearance.

    Formats: dd.mm.yyyy, dd.mm.yy (20yy), d. <month name> yyyy (the dot and the
    spaces are optional), any case.
    """
    n = normalise(s)
    found: list[tuple[int, date]] = []
    for m in _NUMERIC.finditer(n):
        d, mo, y = (_ascii_int(g) for g in m.groups())
        if d is None or mo is None or y is None:
            continue
        year = 2000 + y if len(m.group(3)) == 2 else y
        parsed = _valid(year, mo, d)
        if parsed is not None:
            found.append((m.start(), parsed))
    for m in _NAMED.finditer(n):
        d, y = _ascii_int(m.group(1)), _ascii_int(m.group(3))
        if d is None or y is None:
            continue
        parsed = _valid(y, _MONTHS.index(m.group(2)) + 1, d)
        if parsed is not None:
            found.append((m.start(), parsed))
    found.sort(key=lambda pair: pair[0])
    return [d for _, d in found]


def _letter_or_digit(c: str) -> bool:
    category = unicodedata.category(c)
    return category[0] == "L" or category == "Nd"


def parse_period(s: str) -> tuple[int, str] | None:
    """The first period in ``s`` as (count, unit word), e.g. (6, "uker"); None if none.

    A number directly after a letter or digit does not count ("en" in "innen").
    """
    found = find_period(normalise(s))
    return None if found is None else found[:2]


def find_period(n: str) -> tuple[int, str, int, int] | None:
    """The first period in the normalised string ``n``: (count, unit word, start, end)."""
    pos = 0
    while pos < len(n):
        if pos > 0 and _letter_or_digit(n[pos - 1]):
            pos += 1
            continue
        m = _PERIOD.match(n, pos)
        if m is None:
            pos += 1
            continue
        word, unit = m.group(1), m.group(2)
        count = _NUMBER_VALUES.get(word)
        if count is None:
            count = _ascii_int(word)
        if count is not None:
            return count, unit, m.start(), m.end()
        # Like NSRegularExpression's match list: the next match starts after this one.
        pos = m.end()
    return None


def period_length(n: int, unit: str) -> tuple[str, int]:
    """The length of a period, so that "14 dager" equals "to uker"; months stay months."""
    if unit in _MONTH_UNITS:
        return "months", n
    return "days", n if unit in _DAY_UNITS else 7 * n


def add_period(d: date, n: int, unit: str) -> date:
    """``d`` plus ``n`` units. Weeks are 7 days; months are calendar months, clamped to
    the last day of the month. Raises ValueError for an unknown unit and OverflowError
    or ValueError when the result is out of range."""
    if unit in _DAY_UNITS:
        return d + timedelta(days=n)
    if unit in _WEEK_UNITS:
        return d + timedelta(days=7 * n)
    if unit in _MONTH_UNITS:
        year, month0 = divmod(d.month - 1 + n, 12)
        year += d.year
        if not 1 <= year <= 9999:
            raise OverflowError("date out of range")
        last = calendar.monthrange(year, month0 + 1)[1]
        return date(year, month0 + 1, min(d.day, last))
    raise ValueError("unknown period unit")


def parse_iso(s: str | None) -> date | None:
    """``YYYY-MM-DD`` as a date; None if absent or not a real date."""
    if s is None or _ISO.fullmatch(s) is None:
        return None
    return _valid(int(s[0:4]), int(s[5:7]), int(s[8:10]))
