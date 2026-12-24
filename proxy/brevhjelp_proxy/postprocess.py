"""Post-processing of a schema-valid model reply, docs/ai-pipeline.md 9 rule P10.

``finish`` runs steps (c) strip, (d) quote verification, (f2) digit scan, (g) allowlist
pairing and (h) ``low => needs_human_help``, and reports the (e) advice and (f) URL hits
without acting on them: the caller regenerates once, then applies
``apply_advice_fallback`` to any hit that remains. Every function returns a new object
and never changes its input. Standard library only; nothing here logs.
"""
from __future__ import annotations

import copy
import re
from dataclasses import dataclass

from brevhjelp_proxy.contract import ALLOWLIST, SCHEMA
from brevhjelp_proxy.scans import advice_hits, blank_digits, url_hits
from brevhjelp_proxy.verify import add_reason, holds_name, verify

# Ruling R3. summary_so and text_so get the English sentence until the founder
# supplies the Somali one.
NEUTRAL_EN = "This part could not be shown."
NEUTRAL_NB = "Denne delen kan ikke vises."
_NEUTRAL = {"so": NEUTRAL_EN, "nb_easy": NEUTRAL_NB, "en": NEUTRAL_EN}


# The names that prove a ``sender_key`` with a link (section 6, rule 6): the offices' own
# names and their forms. The same as `Allowlist.names(for:)`;
# tools/tests/test_sender_names_parity.py compares them.
SENDER_NAMES: dict[str, tuple[str, ...]] = {
    "nav": ("NAV", "NAVs", "NAV-kontoret", "Arbeids- og velferdsetaten"),
    "skatteetaten": (
        "Skatteetaten", "Skattekontoret", "Skatteoppkreveren", "Skatteoppkrevaren",
        "Skatteklagenemnda", "Statens innkrevingssentral", "Statens innkrevjingssentral"
    ),
    "udi": ("Utlendingsdirektoratet", "UDI", "Norwegian Directorate of Immigration"),
    "helfo": ("Helfo", "Helseøkonomiforvaltningen"),
    "politiet": (
        "Politiet", "Politidirektoratet", "politidistrikt", "politistasjon",
        "Politiets utlendingsenhet", "Utlendingsenheten"
    ),
    "lanekassen": ("Lånekassen", "Lånekassa", "Statens lånekasse for utdanning"),
    "husbanken": ("Husbanken",),
}


@dataclass(frozen=True)
class Finished:
    explanation: dict
    quote_failures: int
    advice_paths: list[str]  # advice and URL hits, both handled as P10 (e)


def _strip(value: object, schema: dict) -> object:
    if "$ref" in schema:
        schema = SCHEMA["$defs"][schema["$ref"].removeprefix("#/$defs/")]
    if isinstance(value, dict) and "properties" in schema:
        props = schema["properties"]
        return {k: _strip(v, props[k]) for k, v in value.items() if k in props}
    if isinstance(value, list) and "items" in schema:
        return [_strip(v, schema["items"]) for v in value]
    return copy.deepcopy(value)


def strip_unknown(expl: dict) -> dict:
    """(c) A copy of ``expl`` without any property the schema does not name, at every
    level. With ``additionalProperties: false`` a valid object has none, so on valid
    input this returns an equal copy; it is a defence in depth."""
    return _strip(expl, SCHEMA)


def pair_link(expl: dict) -> tuple[dict, bool]:
    """(g) Return (a copy with ``official_link.url`` filled from the allowlist, whether
    the link was dropped).

    A domain that is not an allowlist key, has no canonical URL, is not permitted for
    ``sender_key``, or belongs to an office the letter does not prove (section 6) becomes
    ``{"domain": null, "url": null}`` and adds ``link_dropped``. A null domain keeps a null
    URL; the model's own URL is never kept. ``expl`` must be verified: a sender with a quote
    is then a proven one.
    """
    out = copy.deepcopy(expl)
    domain = out["official_link"]["domain"]
    if domain is None:
        out["official_link"] = {"domain": None, "url": None}
        return out, False
    entry = ALLOWLIST.get(domain)
    if (entry is None or entry.url is None or out["sender_key"] not in entry.senders
            or not _is_key_proven(out)):
        out["official_link"] = {"domain": None, "url": None}
        add_reason(out, "link_dropped")
        return out, True
    out["official_link"] = {"domain": domain, "url": entry.url}
    return out, False


def _is_key_proven(expl: dict) -> bool:
    """True when the proven name of the sender holds a name of ``sender_key``."""
    sender = expl["sender"]
    return (sender is not None and expl["sender_source_quote"] is not None
            and holds_name(sender, SENDER_NAMES.get(expl["sender_key"], ())))


_SUMMARY_PATH = re.compile(r"/summary_(so|nb_easy|en)")
_ITEM_PATH = re.compile(r"/what_to_do/(0|[1-9][0-9]*)/text_(so|nb_easy|en)")


def apply_advice_fallback(expl: dict, paths: list[str]) -> dict:
    """(e) Return a copy with each path in ``paths`` blanked, then ``confidence`` low,
    ``needs_human_help`` true and ``advice_pattern_detected`` added.

    Summaries and item texts get the fixed neutral sentence of their language (R3);
    ``/sender`` (a URL-scan hit) becomes null, and the link goes with it. Any other path
    raises ValueError.
    """
    out = copy.deepcopy(expl)
    for path in paths:
        if path == "/sender":
            out["sender"] = None
        elif m := _SUMMARY_PATH.fullmatch(path):
            out[f"summary_{m.group(1)}"] = _NEUTRAL[m.group(1)]
        elif (m := _ITEM_PATH.fullmatch(path)) and int(m.group(1)) < len(out["what_to_do"]):
            out["what_to_do"][int(m.group(1))][f"text_{m.group(2)}"] = _NEUTRAL[m.group(2)]
        else:
            raise ValueError(f"not a blankable field path: {path}")
    out["confidence"] = "low"
    out["needs_human_help"] = True
    add_reason(out, "advice_pattern_detected")
    return pair_link(out)[0] if "/sender" in paths else out


def finish(expl: dict, text: str, *, somali_confirmed: bool) -> Finished:
    """Steps (c), (d), (f2), (g) and (h) on ``expl``; (e) and (f) hits reported only.

    Precondition: ``expl`` already passed ``schema_check.validate`` (``verify`` relies
    on it). ``text`` is the request's text. The reported paths index the returned
    explanation, after verification has removed any failed what_to_do item.
    """
    out = strip_unknown(expl)
    out, failures = verify(out, text)
    out, _ = blank_digits(out)
    out, _ = pair_link(out)
    if out["confidence"] == "low":
        out["needs_human_help"] = True
    paths = advice_hits(out, somali_confirmed=somali_confirmed)
    paths += [p for p in url_hits(out) if p not in paths]
    return Finished(explanation=out, quote_failures=failures, advice_paths=paths)
