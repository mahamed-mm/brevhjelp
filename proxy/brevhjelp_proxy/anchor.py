"""Where a counted deadline starts, docs/ai-pipeline.md 7.2.

Mirrors DocumentCore/Sources/LetterSchema/DeadlineAnchor.swift pattern for pattern
(tools/tests/test_anchor_parity.py compares them); both run
evals/deadline-anchor-vectors.json. Only the listed sentence shapes give a date: a missing
date sends the reader to the letter, a wrong one can cost them a right.
Standard library only; nothing here logs or raises with letter content.
"""
from __future__ import annotations

import re

from brevhjelp_proxy.contract.normalise import normalise
from brevhjelp_proxy.dates import find_period, period_length

_WORD_START = r"(?<![^\W_])"
_WORD_END = r"(?![^\W_])"
_TEXT_END = r"(?![\s\S])"

# The accepted shape: LEAD, the period, "fra", the letter's own date, TAIL.
_LEAD = re.compile(_WORD_START + r"(?:innen|innan|senest|seinast|er|på|har) " + _TEXT_END)
_OWN_DATE = (
    r"(?:fra|frå|etter) (?:dato(?:en)? (?:på|i|for) (?:dette )?brevet|(?:dette )?brevets dato"
    r"|brevdatoen|brevdato|dagens dato|dags dato|i dag|dato)" + _WORD_END
)
_AT_OWN_DATE = re.compile(_OWN_DATE)
_PERIOD_FROM_OWN_DATE = re.compile(r",? \(?(?:regnet |rekna )?" + _OWN_DATE)
_NUMBER = r"(?:[0-9][0-9 .]{0,30}|\[id number removed\])"
_TAIL = re.compile(
    r"\)?(?: til konto(?:nummer|nr\.?)? " + _NUMBER + r"(?: ?med kid(?:-nummer)? " + _NUMBER
    + r")?)?(?:[.!](?= |" + _TEXT_END + r")|" + _TEXT_END + r"|, (?:ellers|elles) )"
)
# "Etter ...loven" is a law and "ut fra" is no start.
_START_WORD = (
    r"(?:(?<!ut )fra|frå|etter(?! [^\W_]{0,30}lov(?:en|a))|når|før|den dagen|fr[ae]m til deg)"
)
_RECEIPT = (
    r"(?:(?:du|dere|de) (?:har |hadde )?(?:mottok|mottatt|mottar|fikk|fekk|fått)|mottak(?:et)?"
    r"|underret[^\W_]{0,30}|forkyn[^\W_]{0,30}|kunngj[^\W_]{0,30}|kom(?:met|me)? fr[ae]m)"
)

# What the accepted sentence may not hold before its period (a denial, receipt, or the past
# tense of a retold letter), and after "ellers".
_BEFORE = re.compile(
    _WORD_START + "(?:ikke|ikkje|ga|gav|gitt|gjeve|fikk|fekk|fått|hadde|ble|blei|vart|kunne|krevde"
    "|satte|saksbehandlingstid(?:en|a)?|" + _RECEIPT + ")" + _WORD_END
)
_AFTER = re.compile(
    _WORD_START + "(?:" + _START_WORD + "|" + _RECEIPT + "|eller|men|mott[^\\W_]{0,30})" + _WORD_END
)

# "Brevets dato" and "i dag" may belong to an earlier letter that is retold or named with a
# date. "Dette brevet" is always this one.
_RETOLD = re.compile(
    _WORD_START + r"(?:viser til|viste til|kopi av|vedtaksdato|fakturadato|forrige|førre|tidligere|tidlegare|sendte|sendt|skrev"
    r"|skreiv|ba|bad|bedt|sto|stod|var|skulle|måtte|purr[^\W_]{0,30}|påminn[^\W_]{0,30})" + _WORD_END
)
_DATED_LETTER = re.compile(
    r"(?:brev|varsel|vedtak|krav|faktura)[^\W_]{0,30}(?: [^\W_]{1,30}){0,6}"
    r" (?:av|datert|den) [0-9]"
)

# A sentence nearby that starts the same limit elsewhere.
_LIMIT = re.compile(
    _WORD_START + r"(?:[^\W_]{0,30}frist[^\W_]{0,5}|klagetid[^\W_]{0,5}|begynner|starter|startar|byrjar|løper"
    r"|regnes|reknast)" + _WORD_END
)
_STARTS = re.compile(_WORD_START + "(?:" + _START_WORD + "|" + _RECEIPT + ")" + _WORD_END)

# A full stop after an abbreviation or a day number ("3. november") ends no sentence.
_SENTENCE_END = re.compile(
    r"(?<![ (]jf)(?<![ (]jfr)(?<![ (]fvl)(?<![ (]forvl)(?<![ (]kap)(?<![ (]nr)(?<![ (]ca)"
    r"(?<![ (]pkt)(?<![ (]kl)(?<![ (]evt)(?<![ (]evtl)(?<![ (]jan)(?<![ (]feb)(?<![ (]mar)"
    r"(?<![ (]apr)(?<![ (]jun)(?<![ (]jul)(?<![ (]aug)(?<![ (]sep)(?<![ (]sept)(?<![ (]okt)"
    r"(?<![ (]nov)(?<![ (]des)(?<![ (][0-9])(?<![ (][0-9][0-9])"
    r"(?<!^[0-9])(?<!^[0-9][0-9])[.!?](?= )"
)
# Longer than any sentence of a letter; it also bounds the work on hostile text.
_MAX_SENTENCE = 1500


def starts_at_letter_date(quote: str, text: str) -> bool:
    """True when the letter says the first period in ``quote`` runs from its own date.

    Every place where the quote occurs in ``text`` must have an accepted shape, and nothing
    beside it may name another start or another letter.
    """
    nq, nt = normalise(quote), normalise(text)
    found = find_period(nq)
    at = nt.find(nq)
    if found is None or at < 0:
        return False
    start, end = found[2:]
    sentences = _sentences(nt)
    while at >= 0:
        if not _starts_here(nt, sentences, at + start, at + end):
            return False
        at = nt.find(nq, at + 1)
    return True


def _starts_here(nt: str, sentences: list[tuple[int, int]], start: int, end: int) -> bool:
    """The same question for the one period at ``start``–``end`` in the letter."""
    own = next(i for i, (_, stop) in enumerate(sentences) if end <= stop)
    near = [nt[slice(*s)] for s in sentences[max(0, own - 2):own + 3]]
    if any(len(s) > _MAX_SENTENCE for s in near):
        return False
    first, last = sentences[own]
    before = nt[first:start]
    if not _LEAD.search(before) or _BEFORE.search(before):
        return False
    own_date = _PERIOD_FROM_OWN_DATE.match(nt, end)
    tail = _TAIL.match(nt, own_date.end()) if own_date else None
    if own_date is None or tail is None or _AFTER.search(nt[tail.end():last]):
        return False
    if " dette " not in own_date.group():
        previous = nt[slice(*sentences[own - 1])] if own > 0 else ""
        if any(p.search(s) for p in (_RETOLD, _DATED_LETTER) for s in (previous, before)):
            return False
    period = find_period(nt[start:end])
    return not any(
        _starts_elsewhere(nt[slice(*sentences[i])], period)
        for i in range(max(0, own - 2), min(len(sentences), own + 3)) if i != own
    )


def _starts_elsewhere(sentence: str, period: tuple[int, str, int, int] | None) -> bool:
    """True when ``sentence`` starts this limit elsewhere. "Klagefristen er 3 uker fra ..."
    with a period of another length is another limit."""
    if not _LIMIT.search(sentence):
        return False
    found = find_period(sentence)
    if found and period and _LEAD.search(sentence[:found[2]]) and (
        period_length(*found[:2]) != period_length(*period[:2])
    ):
        return False
    return any(_AT_OWN_DATE.match(sentence, m.start()) is None for m in _STARTS.finditer(sentence))


def _sentences(nt: str) -> list[tuple[int, int]]:
    """(start, stop) of each sentence."""
    out, start = [], 0
    for m in _SENTENCE_END.finditer(nt):
        out.append((start, m.end()))
        start = m.end()
    out.append((start, len(nt)))
    return out
