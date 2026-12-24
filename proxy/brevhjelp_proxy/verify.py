"""Per-field quote verification, docs/ai-pipeline.md 7.2.

Mirrors DocumentCore/Sources/LetterSchema/QuoteGuard.swift rule for rule; where the two
differ, section 7 wins. The input is a schema-valid explanation and the request's
``text``; the result is a new object with every failure action applied, which stays
schema-valid. Standard library only; nothing here logs or raises with letter content.
"""
from __future__ import annotations

import copy
import re
from bisect import bisect_right
from datetime import date

from brevhjelp_proxy.anchor import starts_at_letter_date
from brevhjelp_proxy.contract.normalise import check_quote, normalise
from brevhjelp_proxy.dates import add_period, parse_dates, parse_iso, parse_period

_QUOTE_NOT_FOUND = "quote_not_found"
_NO_CONTACT = "no_contact"

# Reasons the proxy itself adds. They are never removed to make room (ruling R7).
PROXY_REASONS = frozenset({
    "quote_not_found", "no_contact", "link_dropped", "digits_blanked",
    "advice_pattern_detected", "schema_invalid",
})
MAX_REASONS = 8  # schema 4.1: confidence_reasons maxItems


# The sender's name and the phone number must stand whole in the letter, inside their quote.
# Each place is looked up in the letter, so a quote that stops inside a word or a number does
# not hide the rest. QuoteGuard.swift has the same patterns; both run
# evals/sender-phone-vectors.json.
_WORD = r"(?:[^\W_]|[\u0300-\u036f])"
# A hyphen joins ("NAV-kontoret", "NAV- kontoret" over two lines), and so do these signs with a
# word directly on their other side ("nav.no").
_NAME_START = "(?<!" + _WORD + ")(?<!-)(?<!" + _WORD + r"[.@_/&'])"
_NAME_END = "(?!" + _WORD + "|-|[.@_/&']" + _WORD + ")"

# A written number is the longest run of digits with nothing but spaces, parentheses and
# hyphens between them. All of it must have one of the forms of a Norwegian number, or it is
# not clear where the number ends.
_DIGIT_RUN = re.compile(r"\+?[0-9](?:[ ()-]*[0-9])*")
_PHONE = re.compile(
    r"""(?<![^ (.,:;"'])(?<![0-9][.,:;"'])"""
    r"(?:\+47\)?[ -]?|0047[ -]?)?"
    r"(?:[0-9]{8}|[0-9]{2}(?:[ -][0-9]{2}){3}|[0-9]{3}[ -][0-9]{2}[ -][0-9]{3}|0[0-9]{4})"
    r"""(?![^ ).,:;!?"'])(?![.,:;!?"'][0-9-])"""
)
_PAGE_MARKER = re.compile(r"- page [0-9]+ -")


def add_reason(expl: dict, reason: str) -> None:
    """Add ``reason`` to ``expl["confidence_reasons"]`` in place, at most once.

    The list never grows past the schema's 8: when it would, model-supplied reasons
    (any not in PROXY_REASONS) are removed, last first, until it fits (ruling R7).
    """
    reasons: list = expl["confidence_reasons"]
    if reason in reasons:
        return
    reasons.append(reason)
    while len(reasons) > MAX_REASONS:
        for i in range(len(reasons) - 1, -1, -1):
            if reasons[i] not in PROXY_REASONS:
                del reasons[i]
                break
        else:
            break  # only proxy reasons left; there are fewer than 8 of them


def verify(expl: dict, text: str) -> tuple[dict, int]:
    """Return (a deep copy of ``expl`` with the 7.2 failure actions applied, failure count).

    The count is the number of failed checks: one per failed field (letter date, sender,
    letter type, deadline, contact) and one per removed ``what_to_do`` item. ``expl`` is
    never changed.
    """
    out = copy.deepcopy(expl)
    uncertain: list = out["uncertain_fields"]
    failures = 0

    def add(value: str, to: list) -> None:
        if value not in to:
            to.append(value)

    def fail(*, cap: bool) -> None:
        nonlocal failures
        failures += 1
        add_reason(out, _QUOTE_NOT_FOUND)
        if cap and out["confidence"] == "high":
            out["confidence"] = "medium"

    def states(quote: str, day: date | None) -> bool:
        return day is not None and day in parse_dates(quote)

    # 1. Letter date first: the anchored deadline depends on it. A failure here only
    # marks the field (ruling R25): no quote_not_found, no cap.
    quote = out["letter_date_source_quote"]
    if quote is not None:
        if not (check_quote(text, quote) and states(quote, parse_iso(out["letter_date"]))):
            out["letter_date"] = None
            out["letter_date_source_quote"] = None
            add("letter_date", uncertain)
            failures += 1

    # 2. Sender. A quote that does not hold the name proves nothing about it. The evals also
    # pass answers that failed the schema, with no ``sender`` at all.
    quote, sender = out["sender_source_quote"], out.get("sender")
    if quote is not None and not (
        check_quote(text, quote) and (sender is None or _names(sender, quote, text))
    ):
        out["sender_source_quote"] = None
        add("sender", uncertain)
        fail(cap=True)

    # 3. Letter type.
    quote = out["letter_type_source_quote"]
    if quote is not None and not check_quote(text, quote):
        out["letter_type_source_quote"] = None
        add("letter_type", uncertain)
        fail(cap=True)

    # 4. Deadline.
    quote = out["deadline_source_quote"]
    if quote is not None:
        verified = check_quote(text, quote)
        basis = out["deadline_basis"]
        target = parse_iso(out["deadline"])
        if basis == "absolute":
            ok, cap = verified and states(quote, target), True
        elif basis == "relative_anchored":
            ok, cap = verified and _anchored_ok(out, quote, target, text), True
        elif basis == "relative_unanchored":
            ok, cap = verified and out["deadline"] is None, False
        else:
            # Schema-invalid (a quote without a basis); kept from the Swift for parity.
            ok, cap = verified, True
        if not ok:
            out["deadline"] = None
            out["deadline_source_quote"] = None
            out["deadline_basis"] = None
            fail(cap=cap)

    # 5. Contact.
    contact = out["contact"]
    if any(contact[k] is not None for k in ("phone", "email", "source_quote")):
        if not _contact_ok(contact, text):
            out["contact"] = {"phone": None, "email": None, "source_quote": None}
            add_reason(out, _NO_CONTACT)
            fail(cap=True)

    # 6. What to do: a failed item is removed; no cap (ruling R25).
    kept = [item for item in out["what_to_do"] if check_quote(text, item["source_quote"])]
    removed = len(out["what_to_do"]) - len(kept)
    if removed:
        out["what_to_do"] = kept
        add_reason(out, _QUOTE_NOT_FOUND)
        failures += removed

    return out, failures


def _anchored_ok(out: dict, quote: str, target: date | None, text: str) -> bool:
    """deadline == letter_date + the period in the deadline quote, with the letter date
    stated by its own (already verified) quote and named by the letter as the start."""
    anchor_quote = out["letter_date_source_quote"]
    anchor = parse_iso(out["letter_date"])
    if target is None or anchor_quote is None or anchor is None:
        return False
    if anchor not in parse_dates(anchor_quote):
        return False
    period = parse_period(quote)
    if period is None or not starts_at_letter_date(quote, text, anchor):
        return False
    try:
        return add_period(anchor, *period) == target
    except (OverflowError, ValueError):
        return False


def _names(sender: str, quote: str, text: str) -> bool:
    """True when ``sender`` stands in ``quote`` as whole words. A full stop or a comma at
    either end is no part of a name, and a name has a letter."""
    name = normalise(sender).strip(" .,")
    if not any(c.isalpha() for c in name):
        return False
    whole = re.compile(_NAME_START + re.escape(name) + _NAME_END)
    return any(whole.match(page, start) for page, start, _ in _printed(re.escape(name), quote, text))


def _contact_ok(contact: dict, text: str) -> bool:
    quote = contact["source_quote"]
    if quote is None or not check_quote(text, quote):
        return False
    phone = contact["phone"]
    if phone is not None:
        digits = _phone_digits(normalise(phone))
        if digits is None or digits not in _phones(quote, text):
            return False
    email = contact["email"]
    if email is not None and normalise(email) not in normalise(quote):
        return False
    return True


def _phones(quote: str, text: str) -> set:
    """The digits of every whole phone number inside ``quote``."""
    out = set()
    for page, start, end in _printed(_DIGIT_RUN, quote, text):
        number = _PHONE.match(page, start)
        if number and number.end() == end:
            out.add(_phone_digits(number.group()))
    return out


def _printed(pattern: str | re.Pattern, quote: str, text: str) -> list[tuple[str, int, int]]:
    """(page, start, end) of every match of ``pattern`` in the letter that lies inside
    ``quote``. A page marker is no part of the letter, and its number none of a phone number."""
    nq = normalise(quote)
    out = []
    for page in _PAGE_MARKER.split(normalise(text)):
        places = []
        at = page.find(nq)
        while at >= 0:
            places.append(at)
            at = page.find(nq, at + 1)
        for m in re.finditer(pattern, page) if places else ():
            # The last place that begins no later than the match reaches furthest.
            i = bisect_right(places, m.start())
            if i and m.end() <= places[i - 1] + len(nq):
                out.append((page, *m.span()))
    return out


def _phone_digits(phone: str) -> str | None:
    """The digits of a normalised phone number without spaces, parentheses, hyphens and a
    leading +47 (7.2); None when anything else is left. A leading 0047 is kept, in the answer
    and in the letter alike: 7.2 names +47 only."""
    s = re.sub(r"[ ()-]", "", phone).removeprefix("+47")
    return s if re.fullmatch(r"[0-9]+", s) else None
