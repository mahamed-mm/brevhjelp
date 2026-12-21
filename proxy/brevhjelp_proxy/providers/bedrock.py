"""Claude on Amazon Bedrock, EU geographic inference profile (P9, P14; rulings R29–R33).

Nothing here can reach a model until ``proxy/config/approval.json`` records the DPA (date and
terms copy), the DPIA V1–V11 written answers and the Somali items, and the system prompt holds
no ``[SO:`` placeholder: ``load_approval`` and ``BedrockProvider.__init__`` refuse otherwise.

No exception text, request or reply is ever kept, logged or printed. Errors become a bare
status (R31); timeouts become a bare ``ProviderTimeout``.
"""
from __future__ import annotations

import json
import math
import os
from dataclasses import dataclass, fields
from pathlib import Path

import boto3
from botocore.config import Config
from botocore.exceptions import (BotoCoreError, ClientError, ConnectTimeoutError,
                                 ReadTimeoutError)

from .. import contract
from .base import ProviderReply, ProviderTimeout

REGIONS = frozenset({"eu-north-1", "eu-central-1"})  # R32: the only Regions the template allows
CALL_TIMEOUT_S = 45
CONNECT_TIMEOUT_S = 5
TEMPERATURE = 0
MAX_TOKENS = 2500
# Converse takes the schema as a JSON string (botocore 1.45.5 JsonSchemaDefinition.schema).
SCHEMA_JSON = json.dumps(contract.SCHEMA, ensure_ascii=False, separators=(",", ":"))

_TIMEOUT_CODES = frozenset({"ModelTimeoutException"})
_THROTTLE_CODES = frozenset({"ThrottlingException", "ServiceQuotaExceededException"})
_UNAVAILABLE_CODES = frozenset({"ServiceUnavailableException", "InternalServerException",
                                "ModelNotReadyException"})


class NotApproved(Exception):
    """Real model calls are not approved yet. The message is the reason code only."""

    def __init__(self, reason: str) -> None:
        super().__init__(reason)
        self.reason = reason


def _recorded(value: object) -> bool:
    return isinstance(value, str) and value.strip() != ""


@dataclass(frozen=True)
class Approval:
    """The founder's written record. Cannot exist with a gap (checked in order dpa, dpia, somali)."""
    dpa_accepted_on: str
    dpa_terms_copy: str
    dpia_v1_v11_recorded_on: str
    somali_items_supplied_on: str
    somali_lists_confirmed: bool = False

    def __post_init__(self) -> None:
        if not (_recorded(self.dpa_accepted_on) and _recorded(self.dpa_terms_copy)):
            raise NotApproved("dpa")
        if not _recorded(self.dpia_v1_v11_recorded_on):
            raise NotApproved("dpia")
        if not _recorded(self.somali_items_supplied_on):
            raise NotApproved("somali")


def load_approval(path: Path) -> Approval:
    """Read approval.json; a missing or unreadable file fails closed as ``dpa``."""
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        raise NotApproved("dpa") from None
    if not isinstance(data, dict):
        raise NotApproved("dpa")
    names = [f.name for f in fields(Approval)]
    values = {name: data.get(name) for name in names}
    values["somali_lists_confirmed"] = values["somali_lists_confirmed"] is True
    return Approval(**values)


@dataclass(frozen=True)
class BedrockConfig:
    region: str
    model_id: str

    def __post_init__(self) -> None:
        if self.region not in REGIONS:
            raise ValueError("BREVHJELP_REGION must be eu-north-1 or eu-central-1")
        if not isinstance(self.model_id, str) or not self.model_id.startswith("eu."):
            raise ValueError("BREVHJELP_MODEL_ID must be an eu. inference-profile ID")
        if "fable" in self.model_id.lower():
            raise ValueError("BREVHJELP_MODEL_ID must not name a Fable model")

    @classmethod
    def from_env(cls) -> BedrockConfig:
        return cls(os.environ.get("BREVHJELP_REGION"), os.environ.get("BREVHJELP_MODEL_ID"))


def timeouts_for(timeout_s: float) -> tuple[int, int]:
    """Whole-second (read, connect) for one call of at most ``timeout_s`` (review M1).

    The worst case of a call is connect + read, so the connect time comes out of the budget:
    connect = min(5, t) rounded down, read = max(1, ceil(t - connect)), t capped at 45 s.
    For t above 5 s the sum is ceil(t); below that the 1 s minimums can add up to 1 s, which
    the explain flow's 2 s safety margin absorbs.
    """
    t = min(float(CALL_TIMEOUT_S), float(timeout_s))
    connect = max(1, min(CONNECT_TIMEOUT_S, math.floor(t)))
    read = max(1, math.ceil(t - connect))
    return read, connect


class BedrockProvider:
    """``Provider`` over the Converse API. ``client`` (tests: a Stubber-wrapped client) is used
    as is; otherwise one bedrock-runtime client per whole-second (read, connect) pair (R29)."""

    def __init__(self, config: BedrockConfig, approval: Approval, client=None, *,
                 structured_output: bool = False) -> None:
        if not isinstance(approval, Approval):
            raise NotApproved("dpa")
        if "[SO:" in contract.SYSTEM_PROMPT:
            raise NotApproved("somali")
        if not isinstance(config, BedrockConfig):
            raise ValueError("config must be a BedrockConfig")
        self.config = config
        self.structured_output = bool(structured_output)
        self._injected = client
        self._clients: dict[tuple[int, int], object] = {}

    def _client_for(self, timeout_s: float):
        if self._injected is not None:
            return self._injected
        read, connect = timeouts_for(timeout_s)
        client = self._clients.get((read, connect))
        if client is None:
            client = boto3.client(
                "bedrock-runtime",
                region_name=self.config.region,
                config=Config(region_name=self.config.region,
                              read_timeout=read,
                              connect_timeout=connect,
                              retries={"total_max_attempts": 1}))
            client = self._clients.setdefault((read, connect), client)
        return client

    def _request(self, system: str, user: str) -> dict:
        request = {"modelId": self.config.model_id,
                   "system": [{"text": system}],
                   "messages": [{"role": "user", "content": [{"text": user}]}],
                   "inferenceConfig": {"temperature": TEMPERATURE, "maxTokens": MAX_TOKENS}}
        if self.structured_output:
            request["outputConfig"] = {"textFormat": {
                "type": "json_schema",
                "structure": {"jsonSchema": {"schema": SCHEMA_JSON}}}}
        return request

    def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply:
        reply = self._call(system, user, timeout_s)
        if reply is None:  # raised here, outside any except block: no boto exception attached
            raise ProviderTimeout()
        return reply

    def _call(self, system: str, user: str, timeout_s: float) -> ProviderReply | None:
        """The reply, or None when the call timed out (R31)."""
        try:
            response = self._client_for(timeout_s).converse(**self._request(system, user))
            return ProviderReply(200, _text_of(response))
        except (ReadTimeoutError, ConnectTimeoutError):
            return None
        except ClientError as exc:
            code = (exc.response.get("Error") or {}).get("Code")
            if code in _TIMEOUT_CODES:
                return None
            if code in _THROTTLE_CODES:
                return ProviderReply(429, None)
            if code in _UNAVAILABLE_CODES:
                return ProviderReply(503, None)
            status = (exc.response.get("ResponseMetadata") or {}).get("HTTPStatusCode")
            return ProviderReply(status if type(status) is int else 502, None)
        except BotoCoreError:  # EndpointConnectionError, ConnectionClosedError and the rest
            return ProviderReply(503, None)
        except Exception:
            return ProviderReply(502, None)


def _text_of(response: dict) -> str | None:
    """The concatenated text blocks of output.message.content; None when there are none."""
    content = response["output"]["message"]["content"]
    if not isinstance(content, list):
        raise TypeError("content is not a list")
    texts = [block["text"] for block in content
             if isinstance(block, dict) and isinstance(block.get("text"), str)]
    return "".join(texts) if texts else None
