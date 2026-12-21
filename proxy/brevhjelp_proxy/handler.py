"""HTTP layer: routing, headers, rate limit, one log line (rules P3, P4, P10 i, P11, P12, P16).

`handle` is transport-neutral; `lambda_handler` adapts a Function URL payload 2.0 event.
The provider is built lazily, only for POST /v1/explain (I1): /health never needs one, and a
provider that cannot be built (not approved, bad configuration) answers 503 with the log line.
Only (system, user, timeout_s) ever reaches the provider. Client headers and the source IP are
used for the content type and the rate-limit key and nowhere else. No cookies, no extra headers.
"""
from __future__ import annotations

import base64
import binascii
import json
import logging
import time
from typing import Callable, NamedTuple

from . import config, logline
from .explain import explain
from .providers.base import Provider
from .ratelimit import RateLimiter
from .request import MAX_BODY_BYTES, RequestRejected, parse_request

# Nothing may write through `logging`: no last-resort stderr handler, no root handlers.
logging.lastResort = None
for _h in list(logging.getLogger().handlers):
    logging.getLogger().removeHandler(_h)

_BASE_HEADERS = {
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
    "Pragma": "no-cache",
    "Strict-Transport-Security": "max-age=31536000",
}


def _resolve(provider: Provider | None,
             factory: Callable[[], Provider] | None) -> Provider | None:
    """The provider to call, or None when it cannot be built (NotApproved, ValueError,
    NotImplementedError, a missing module ...). The exception is dropped unread."""
    if provider is not None:
        return provider
    if factory is None:
        return None
    try:
        return factory()
    except Exception:
        return None


class Response(NamedTuple):
    status: int
    headers: dict
    body: bytes


def _json_body(obj: dict) -> bytes:
    return json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def _respond(status: int, obj: dict, retry_after: int | None = None) -> Response:
    headers = dict(_BASE_HEADERS)
    if retry_after is not None:
        headers["Retry-After"] = str(retry_after)
    return Response(status, headers, _json_body(obj))


def _error(status: int, code: str, retry_after: int | None = None) -> Response:
    return _respond(status, {"error": code}, retry_after)


def _rate_key(source_ip: str | None) -> str:
    if isinstance(source_ip, str) and source_ip and source_ip.isascii():
        return source_ip
    return "unknown"


def handle(method: str, path: str, headers: dict[str, str], body: bytes, source_ip: str, *,
           provider: Provider | None = None,
           provider_factory: Callable[[], Provider] | None = None,
           limiter: RateLimiter, somali_confirmed: bool | None = None) -> Response:
    """One request. Give ``provider``, or ``provider_factory`` to build it only when needed."""
    started = time.monotonic()
    ts = logline.utc_ts()
    rid = logline.new_rid()
    provider_status = provider_ms = None
    quote_failures = 0
    rate_limit = "allow"
    try:
        lowered = {str(k).lower(): v for k, v in (headers or {}).items()}
        if path == "/health":
            response = (_respond(200, {"status": "ok"}) if method == "GET"
                        else _error(405, "method_not_allowed"))
        elif path == "/v1/explain":
            if method != "POST":
                response = _error(405, "method_not_allowed")
            elif len(body) > MAX_BODY_BYTES:
                response = _error(413, "too_large")
            else:
                decision = limiter.check(_rate_key(source_ip))
                if not decision.allowed:
                    rate_limit = "deny"
                    response = _error(429, "rate_limited", decision.retry_after_s)
                else:
                    try:
                        req = parse_request(body, lowered.get("content-type"))
                    except RequestRejected as rejected:
                        response = _error(rejected.status, rejected.code)
                    else:
                        active = _resolve(provider, provider_factory)
                        if active is None:  # fail closed: no provider, no call
                            response = _error(503, "upstream_unavailable")
                        else:
                            confirmed = (config.somali_lists_confirmed()
                                         if somali_confirmed is None else somali_confirmed)
                            outcome = explain(req, active, somali_confirmed=confirmed)
                            provider_status = outcome.provider_status
                            provider_ms = outcome.provider_ms
                            quote_failures = outcome.quote_failures
                            if outcome.body is None:
                                response = _error(500, "upstream_unavailable")
                            else:
                                response = _respond(outcome.status, outcome.body)
        else:
            response = _error(404, "not_found")
    except BaseException:  # never let content reach any output; the line below is all we write
        response = _error(500, "upstream_unavailable")
    latency_ms = int((time.monotonic() - started) * 1000)
    logline.emit(logline.LogFields(
        ts=ts, status=response.status, latency_ms=latency_ms, req_kb=logline.kb(len(body)),
        resp_kb=logline.kb(len(response.body)), provider_status=provider_status,
        provider_ms=provider_ms, rate_limit=rate_limit, quote_failures=quote_failures, rid=rid))
    return response


_provider: Provider | None = None
_limiter: RateLimiter | None = None


def _lambda_provider() -> Provider:
    """The cached provider; a failed build raises and is retried on the next request."""
    global _provider
    if _provider is None:
        _provider = config.provider_from_env()
    return _provider


def _lambda_limiter() -> RateLimiter:
    global _limiter
    if _limiter is None:
        _limiter = RateLimiter()
    return _limiter


def lambda_handler(event: dict, context: object) -> dict:
    limiter = _lambda_limiter()
    http = (event.get("requestContext") or {}).get("http") or {}
    raw = event.get("body") or ""
    try:
        body = base64.b64decode(raw, validate=True) if event.get("isBase64Encoded") \
            else raw.encode("utf-8")
    except (binascii.Error, ValueError, AttributeError, UnicodeError):
        body = b""
    response = handle(str(http.get("method") or ""), str(event.get("rawPath") or ""),
                      event.get("headers") or {}, body, http.get("sourceIp") or "",
                      provider_factory=_lambda_provider, limiter=limiter)
    return {"statusCode": response.status, "headers": response.headers,
            "body": response.body.decode("utf-8"), "isBase64Encoded": False}
