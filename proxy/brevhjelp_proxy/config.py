"""Environment and approval configuration (rules P4, P9, P14, P16; rulings R23, R26, R30).

Reads only `BREVHJELP_*` variables and `config/approval.json`. Nothing here logs or prints.
"""
from __future__ import annotations

import json
import os
from pathlib import Path

from .providers.base import Provider

_PACKAGE_DIR = Path(__file__).resolve().parent
_APPROVAL = _PACKAGE_DIR.parent / "config" / "approval.json"
_DEFAULT_LETTERS = _PACKAGE_DIR.parents[1] / "evals" / "letters"


def somali_lists_confirmed(path: Path | None = None) -> bool:
    """True only when approval.json says `somali_lists_confirmed: true`; anything else is False."""
    try:
        data = json.loads((path or _APPROVAL).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    return isinstance(data, dict) and data.get("somali_lists_confirmed") is True


def structured_output_from_env() -> bool:
    """`BREVHJELP_STRUCTURED_OUTPUT`: `on` or `off`; missing means off (R30)."""
    value = os.environ.get("BREVHJELP_STRUCTURED_OUTPUT", "off")
    if value not in ("on", "off"):
        raise ValueError("BREVHJELP_STRUCTURED_OUTPUT must be on or off")
    return value == "on"


def provider_from_env() -> Provider:
    name = os.environ.get("BREVHJELP_PROVIDER")
    if name == "fixture":
        from .providers.mock import FixtureProvider
        return FixtureProvider(Path(os.environ.get("BREVHJELP_LETTERS_DIR") or _DEFAULT_LETTERS))
    if name == "fault":
        if os.environ.get("BREVHJELP_STAGE") != "staging":
            raise ValueError("the fault provider is only allowed when BREVHJELP_STAGE is staging")
        from .providers.fault import FaultProvider
        return FaultProvider()
    if name == "bedrock":
        # Refuses (NotApproved) until approval.json records the DPA, DPIA and Somali items.
        from .providers.bedrock import BedrockConfig, BedrockProvider, load_approval
        return BedrockProvider(BedrockConfig.from_env(), load_approval(_APPROVAL),
                               structured_output=structured_output_from_env())
    raise ValueError("BREVHJELP_PROVIDER must be fixture, fault or bedrock")
