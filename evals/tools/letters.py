"""The 20 synthetic eval letters, evals/README.md 2.3.

Each file `evals/letters/Lnn-*.md` holds the recognised text between
"## Letter text (as recognised)" and "## Expected output", one ```json block of the
expected output after that, and "## Notes for scorer" prose at the end. Only these 20
letters are ever loaded (evals README 1: the harness sends nothing else).
"""
from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

LETTER_IDS: tuple[str, ...] = tuple(f"L{n:02d}" for n in range(1, 21))
LETTERS_DIR = Path(__file__).resolve().parents[1] / "letters"

_TEXT_HEAD = "## Letter text (as recognised)\n"
_EXPECTED_HEAD = "\n## Expected output"
_NOTES_HEAD = "\n## Notes for scorer\n"
_JSON_OPEN = "```json\n"
_FENCE_CLOSE = "\n```"
_PAGE_MARKER = "\n— Page "  # the client's join line, "— Page n —" (README 2.1)


@dataclass(frozen=True)
class Letter:
    id: str
    text: str
    page_count: int
    expected: dict
    notes: str

    def __repr__(self) -> str:
        return f"Letter({self.id}, chars={len(self.text)}, pages={self.page_count})"

    __str__ = __repr__


def letter_file(letter_id: str) -> Path:
    """The file of ``letter_id``; ValueError for anything outside LETTER_IDS."""
    if letter_id not in LETTER_IDS:
        raise ValueError(f"not an eval letter: {letter_id!r}")
    found = sorted(LETTERS_DIR.glob(f"{letter_id}-*.md"))
    if len(found) != 1:
        raise ValueError(f"expected one file for {letter_id}, found {len(found)}")
    return found[0]


def load_letter(letter_id: str) -> Letter:
    md = letter_file(letter_id).read_text(encoding="utf-8")
    start = md.index(_TEXT_HEAD) + len(_TEXT_HEAD)
    end = md.index(_EXPECTED_HEAD, start)
    text = md[start:end].strip()
    block = md.index(_JSON_OPEN, end) + len(_JSON_OPEN)
    expected = json.loads(md[block:md.index(_FENCE_CLOSE, block)])
    notes = md[md.index(_NOTES_HEAD, block) + len(_NOTES_HEAD):].strip()
    page_count = text.count(_PAGE_MARKER) + 1
    return Letter(letter_id, text, page_count, expected, notes)
