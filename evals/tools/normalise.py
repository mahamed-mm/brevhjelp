"""Reference quote normaliser (docs/ai-pipeline.md section 7.1).

The app's on-device check and the proxy's check must agree with this file.
The steps run in the order 7.1 gives. Do not reorder them: step 3 runs
after step 2, so a zero-width character between two spaces leaves two
spaces behind (see the vectors file).
"""
import re
import unicodedata

# Step 2: space, tab, NBSP, narrow NBSP, LF, CR, FF, U+2028, U+2029.
_WHITESPACE_RUN = re.compile("[ \t\u00A0\u202F\n\r\f\u2028\u2029]+")

# Step 3: soft hyphen, zero-width space, ZWNJ, ZWJ, BOM.
_INVISIBLE = re.compile("[\u00AD\u200B\u200C\u200D\uFEFF]")

# Step 4: single quotes and prime-like marks -> '; double quotes -> ".
_SINGLE_QUOTES = {ord(c): "'" for c in "\u2018\u2019\u201A\u201B\u2032\u00B4`"}
_DOUBLE_QUOTES = {ord(c): '"' for c in "\u201C\u201D\u201E\u201F\u00AB\u00BB\u2033"}

# Step 5: en dash, em dash, figure dash, minus sign, horizontal bar -> -.
_DASHES = {ord(c): "-" for c in "\u2013\u2014\u2012\u2212\u2015"}


def normalise(s: str) -> str:
    """Return the normalised form of ``s`` per docs/ai-pipeline.md 7.1."""
    # 1. Unicode NFC.
    s = unicodedata.normalize("NFC", s)
    # 2. Whitespace runs -> one space, then trim (spaces only).
    s = _WHITESPACE_RUN.sub(" ", s).strip(" ")
    # 3. Soft hyphens and zero-width characters removed.
    s = _INVISIBLE.sub("", s)
    # 4. Quotation marks unified.
    s = s.translate(_SINGLE_QUOTES).translate(_DOUBLE_QUOTES)
    # 5. Dashes unified.
    s = s.translate(_DASHES)
    # 6. Unicode default case folding.
    return s.casefold()


# Page marker after normalisation: the exact marker "— Page 2 —" becomes "- page 2 -".
_PAGE_MARKER = re.compile(r"- page [0-9]+ -")
MIN_QUOTE_LENGTH = 8


def check_quote(text: str, quote: str) -> bool:
    """Return True when ``quote`` passes the docs/ai-pipeline.md 7.2 check against ``text``.

    Both are normalised first (7.1). The quote passes when it is a substring of the
    normalised text, contains no normalised page marker, and is at least 8 characters
    long. Per-field extra checks (dates, contact digits) are not part of this function.
    """
    nq = normalise(quote)
    nt = normalise(text)
    return nq in nt and _PAGE_MARKER.search(nq) is None and len(nq) >= MIN_QUOTE_LENGTH
