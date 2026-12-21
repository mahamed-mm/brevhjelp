"""The explain flow (docs/ai-pipeline.md P6, P9, P10; plan rulings R1, R4, R16-R19).

Call the provider, validate, regenerate at most once per reason, keep inside the time
budget and always end with a schema-valid object or an error outcome. The 429/5xx retry of the
first call is a transport retry outside the three-attempt cap (R16a); the budget bounds it. Never logs, prints
or raises for provider behaviour; no letter text is placed in any exception or message.
"""
from __future__ import annotations

import json
import time
from dataclasses import dataclass
from typing import Callable

from .contract import SYSTEM_PROMPT, USER_TEMPLATE
from .postprocess import apply_advice_fallback, finish
from .providers.base import Provider, ProviderReply, ProviderTimeout
from .request import ExplainRequest
from .schema_check import minimal_low_confidence, validate

MAX_REPLY_BYTES = 65_536
CALL_TIMEOUT_S = 45.0
MIN_REGEN_REMAINING_S = 15.0
MIN_RETRY_REMAINING_S = 5.0
SAFETY_MARGIN_S = 2.0
_JSON_WS = " \t\n\r"


@dataclass(frozen=True)
class Outcome:
    status: int
    body: dict | None
    provider_status: int | None
    provider_ms: int | None
    quote_failures: int


def build_user_message(req: ExplainRequest) -> str:
    """USER_TEMPLATE filled by plain replacement (letters contain braces) with the R4 escape."""
    text = (req.text.replace("<<<LETTER_TEXT>>>", "<< <LETTER_TEXT>>>")
            .replace("<<<END_LETTER_TEXT>>>", "<< <END_LETTER_TEXT>>>"))
    return USER_TEMPLATE.replace("{page_count}", str(req.page_count)).replace("{text}", text)


def _parse(reply: ProviderReply) -> tuple[dict | None, list[str]]:
    """The reply as one JSON object, or content-free reasons it is not."""
    if reply.text is None:
        return None, ["reply has no content"]
    if len(reply.text.encode("utf-8", "surrogatepass")) > MAX_REPLY_BYTES:
        return None, ["reply is too large"]
    try:  # deep nesting raises RecursionError on some Pythons (3.12): invalid, never raised
        obj = json.loads(reply.text.strip(_JSON_WS))
    except (ValueError, RecursionError):
        return None, ["reply is not a single JSON object"]
    if not isinstance(obj, dict):
        return None, ["reply is not a single JSON object"]
    try:  # lone surrogates inside strings cannot be encoded; treat as invalid
        json.dumps(obj, ensure_ascii=False).encode("utf-8")
    except UnicodeEncodeError:
        return None, ["reply holds invalid characters"]
    except RecursionError:
        return None, ["reply is not a single JSON object"]
    errors = validate(obj)
    return (obj, []) if not errors else (None, errors)


class _Flow:
    def __init__(self, req, provider, budget_s, clock, sleep, somali_confirmed) -> None:
        self.req, self.provider = req, provider
        self.budget_s, self.clock, self.sleep = budget_s, clock, sleep
        self.somali_confirmed = somali_confirmed
        self.start = clock()
        self.provider_status: int | None = None
        self.provider_ms: int | None = None
        self.raw: list[str | None] = []

    def remaining(self) -> float:
        return self.budget_s - (self.clock() - self.start)

    def call(self, user: str) -> ProviderReply | None:
        """One provider call; None when the provider timed out."""
        timeout_s = min(CALL_TIMEOUT_S, self.remaining() - SAFETY_MARGIN_S)
        began = self.clock()
        try:
            reply = self.provider.complete(SYSTEM_PROMPT, user, timeout_s=timeout_s)
        except ProviderTimeout:
            reply = None
        spent = int(round((self.clock() - began) * 1000))
        self.provider_ms = (self.provider_ms or 0) + spent
        if reply is not None:
            self.provider_status = reply.status
        self.raw.append(reply.text if reply is not None else None)
        return reply

    def outcome(self, status: int, body: dict | None, failures: int = 0) -> Outcome:
        return Outcome(status, body, self.provider_status, self.provider_ms, failures)

    def error(self, status: int, code: str) -> Outcome:
        return self.outcome(status, {"error": code})

    def minimal(self) -> Outcome:
        return self.outcome(200, minimal_low_confidence())

    def first_call(self, user: str) -> ProviderReply | Outcome:
        reply = self.call(user)
        if reply is None:
            return self.error(504, "upstream_timeout")
        if reply.status == 429 or 500 <= reply.status <= 599:
            if self.remaining() < MIN_RETRY_REMAINING_S:
                return self.error(502, "upstream_unavailable")
            self.sleep(1.0)
            reply = self.call(user)
            if reply is None:
                return self.error(504, "upstream_timeout")
        if reply.status != 200:
            return self.error(502, "upstream_unavailable")
        return reply

    def run(self) -> Outcome:
        base = build_user_message(self.req)
        got = self.first_call(base)
        if isinstance(got, Outcome):
            return got
        reply: ProviderReply = got
        schema_used = advice_used = False
        # Once an advice regeneration is triggered, ``held`` is that verified object; every
        # later failure ends with its advice fallback. Minimal only if nothing ever validated.
        held = None
        while True:
            obj, errors = _parse(reply)
            if obj is None:
                if schema_used or self.remaining() < MIN_REGEN_REMAINING_S:
                    if held is not None:  # R16b: keep the verified object, blank the hits
                        return self.outcome(200, apply_advice_fallback(
                            held.explanation, held.advice_paths), held.quote_failures)
                    return self.minimal()
                schema_used = True
                note = "Your previous output was invalid: " + "; ".join(errors)
            else:
                done = finish(obj, self.req.text, somali_confirmed=self.somali_confirmed)
                if not done.advice_paths:
                    return self.outcome(200, done.explanation, done.quote_failures)
                if advice_used or self.remaining() < MIN_REGEN_REMAINING_S:
                    return self.outcome(200, apply_advice_fallback(
                        done.explanation, done.advice_paths), done.quote_failures)
                advice_used = True
                note = "Rewrite without advising: " + ", ".join(done.advice_paths)
                held = done
            again = self.call(base + "\n\n" + note)
            if again is None or again.status != 200:  # R17
                if held is not None:
                    return self.outcome(200, apply_advice_fallback(
                        held.explanation, held.advice_paths), held.quote_failures)
                return self.minimal()
            reply = again


def explain_traced(req: ExplainRequest, provider: Provider, *, budget_s: float = 50.0,
                   clock: Callable[[], float] = time.monotonic,
                   sleep: Callable[[float], None] = time.sleep,
                   somali_confirmed: bool = False) -> tuple[Outcome, list[str | None]]:
    flow = _Flow(req, provider, budget_s, clock, sleep, somali_confirmed)
    return flow.run(), flow.raw


def explain(req: ExplainRequest, provider: Provider, *, budget_s: float = 50.0,
            clock: Callable[[], float] = time.monotonic,
            sleep: Callable[[float], None] = time.sleep,
            somali_confirmed: bool = False) -> Outcome:
    return explain_traced(req, provider, budget_s=budget_s, clock=clock, sleep=sleep,
                          somali_confirmed=somali_confirmed)[0]
