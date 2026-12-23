"""Where a counted deadline starts, docs/ai-pipeline.md 7.2.

Mirrors DocumentCore/Sources/LetterSchema/DeadlineAnchor.swift rule for rule; both run
evals/deadline-anchor-vectors.json. A wording that is not listed here gives no date: a
missing date sends the reader to the letter, a wrong one can cost them a right.
Standard library only; nothing here logs or raises with letter content.
"""
from __future__ import annotations

import re

from brevhjelp_proxy.contract.normalise import normalise
from brevhjelp_proxy.dates import find_period, period_length

_WORD_START = r"(?<![^\W_])"
_WORD_END = r"(?![^\W_])"

# The letter's own date. "brevet" without "dette", and "dato" alone, count only where the
# clause ends: "datoen på brevet du fikk", "dato for mottak".
_OWN_DATE = (
    r"(?:fra|frå|etter) "
    r"(?:(?:dato(?:en)? (?:på|i|for) dette brevet|(?:dette )?brevets dato|brevdatoen|brevdato"
    r"|dagens dato|dags dato|i dag)" + _WORD_END
    + r"(?! (?:du|dere|de|dei|som|der|vi|da|for|på|eller)" + _WORD_END + r")"
    r"|(?:datoen (?:på|i|for) brevet|dato)(?=[.,;)!?]|(?![\s\S])))"
)
_AT_OWN_DATE = re.compile(_OWN_DATE)
_PERIOD_FROM_OWN_DATE = re.compile(r",? \(?(?:regnet |rekna )?" + _OWN_DATE)

# Before the period, in the same sentence: the reader received something. "Vi må ha mottatt
# svaret" is about the sender.
_READER_RECEIVED = re.compile(
    _WORD_START + r"(?:(?:du|dere|de) (?:har |hadde )?(?:mottok|mottatt|fikk|fekk|fått)"
    r"|mottak(?:et)?|underret[^\W_]*|forkyn[^\W_]*)" + _WORD_END
)
# After the letter's date, in the same sentence: a second start. "Etter ...loven" is a law.
_SECOND_START = re.compile(
    _WORD_START + r"(?:mott[^\W_]*|underret[^\W_]*|forkyn[^\W_]*|kunngj[^\W_]*|fikk|fekk|fått"
    r"|(?<!ut )fra|frå|når|før|eller|men|dvs|etter(?! [^\W_]*lov(?:en|a)))" + _WORD_END
)
# In a sentence beside it: a limit, then a start.
_LIMIT = re.compile(r"frist(?:en)?" + _WORD_END)
_START = re.compile(_WORD_START + r"(?:(?<!ut )fra|frå|etter|når|før)" + _WORD_END)

# A dated earlier letter: then "brevets dato" and "i dag" may be that letter's.
_DAY = (
    r"[0-9]{1,2}\. ?(?:[0-9]{1,2}\.|januar|februar|mars|april|mai|juni|juli|august|september"
    r"|oktober|november|desember)"
)
_LETTER = r"(?:brev|varsel|vedtak|purring|påminnelse|faktura)"
_EARLIER_LETTER = re.compile(
    _LETTER + r"[^\W_]*(?:(?: (?:av|datert|sendt|fra|frå|den|vi|sendte|deg|dere|vårt|vår|ditt|din))*"
    r"|(?: [^\W_]+){0,6} (?:av|datert|sendt|den)) " + _DAY
    + "|" + _DAY + r"(?: ?[0-9]{2,4})? sendte vi (?:[^\W_]+ ){0,3}[^\W_]*" + _LETTER
)

# What may stand before a number that is only a part: "1,5", "2-3", "2 - 3", "6 til 8",
# "1 000", "tjue en", "hundre og ti". The page marker "- page 2 -" is not a range.
_PART_OF_NUMBER = re.compile(
    r"(?:[^\W_][,./-]?|[0-9] |(?<!page )(?<!page [0-9])[0-9] - "
    r"|(?:[0-9]|" + _WORD_START
    + r"(?:en|ett|to|tre|fire|fem|seks|sju|syv|åtte|ni|ti|fjorten)) (?:til|og|eller|-) "
    r"|(?:tjue|tretti|førti|femti|seksti|sytti|åtti|nitti|hundre|tusen) (?:og )?)(?![\s\S])"
)
# A full stop after an abbreviation or a day number ("3. november") ends no sentence.
_SENTENCE_END = re.compile(
    r"(?<![ (]jf)(?<![ (]jfr)(?<![ (]fvl)(?<![ (]iht)(?<![ (]nr)(?<![ (]ca)(?<![ (]pkt)"
    r"(?<![ (]kl)(?<![ (]dvs)(?<![ (]mv)(?<![ (]osv)(?<![ (]ev)(?<![ (]evt)(?<![ (]pga)"
    r"(?<![ (]mht)(?<![ (]ift)(?<![ (]hhv)(?<![ (]inkl)(?<![ (]tlf)(?<![ (]bl\.a)"
    r"(?<![ (]f\.eks)(?<![ (][0-9])(?<![ (][0-9][0-9])(?<!^[0-9])(?<!^[0-9][0-9])[.!?](?= )"
)


def starts_at_letter_date(quote: str, text: str) -> bool:
    """True when the letter says the first period in ``quote`` runs from its own date.

    Every place where the quote occurs in ``text`` must say so directly after the period,
    and neither that sentence nor a limit sentence beside it may name another start.
    """
    nq, nt = normalise(quote), normalise(text)
    found = find_period(nq)
    if found is None:
        return False
    start, end = found[2:]
    sentences = _sentences(nt)
    at = nt.find(nq)
    if at < 0:
        return False
    while at >= 0:
        if not _starts_here(nt, sentences, at + start, at + end):
            return False
        at = nt.find(nq, at + 1)
    return True


def _starts_here(nt: str, sentences: list[tuple[int, int]], start: int, end: int) -> bool:
    """The same question for the one period at ``start``–``end`` in the letter."""
    if _PART_OF_NUMBER.search(nt[max(0, start - 40):start]):
        return False
    own_date = _PERIOD_FROM_OWN_DATE.match(nt, end)
    if own_date is None:
        return False
    own = next(i for i, (_, stop) in enumerate(sentences) if end <= stop)
    first, last = sentences[own]
    before = nt[first:start]
    if _READER_RECEIVED.search(before) or _SECOND_START.search(nt[own_date.end():last]):
        return False
    previous = nt[slice(*sentences[own - 1])] if own > 0 else ""
    following = nt[slice(*sentences[own + 1])] if own + 1 < len(sentences) else ""
    if " dette " not in own_date.group() and (
        _EARLIER_LETTER.search(before) or _EARLIER_LETTER.search(previous)
    ):
        return False
    period = find_period(nt[start:end])
    return not (_other_limit_start(previous, period) or _other_limit_start(following, period))


def _other_limit_start(sentence: str, period: tuple[int, str, int, int] | None) -> bool:
    """True when ``sentence`` starts this limit elsewhere. A limit with a period of its own
    that differs from ``period`` is another limit."""
    limit = _LIMIT.search(sentence)
    if limit is None:
        return False
    found = find_period(sentence)
    if found is not None and period is not None and (
        period_length(*found[:2]) != period_length(*period[:2])
    ):
        return False
    return any(_AT_OWN_DATE.match(sentence, m.start()) is None
               for m in _START.finditer(sentence, limit.end()))


def _sentences(nt: str) -> list[tuple[int, int]]:
    """(start, stop) of each sentence."""
    out, start = [], 0
    for m in _SENTENCE_END.finditer(nt):
        out.append((start, m.end()))
        start = m.end()
    out.append((start, len(nt)))
    return out
