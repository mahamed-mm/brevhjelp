"""The proxy's contract with the app and the model, loaded from the generated files
next to this module. Regenerate them with tools/sync_contract.py; never edit them."""
import json
from dataclasses import dataclass
from pathlib import Path

_DIR = Path(__file__).resolve().parent


@dataclass(frozen=True)
class AllowEntry:
    url: str | None
    senders: frozenset[str]


def _text(name: str) -> str:
    """File text without the single trailing newline the generator adds."""
    text = (_DIR / name).read_text(encoding="utf-8")
    return text[:-1] if text.endswith("\n") else text


SCHEMA: dict = json.loads(_text("schema-1.0.json"))
SYSTEM_PROMPT: str = _text("system-prompt.txt")
USER_TEMPLATE: str = _text("user-template.txt")
ALLOWLIST: dict[str, AllowEntry] = {
    key: AllowEntry(url=entry["url"], senders=frozenset(entry["senders"]))
    for key, entry in json.loads(_text("allowlist.json")).items()
}
