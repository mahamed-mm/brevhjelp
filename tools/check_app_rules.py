#!/usr/bin/env python3
"""Keep raw colours, sizes, fonts and sentences, and a few banned calls, out of App/.

Usage: python3 tools/check_app_rules.py [--check] [--root PATH]
Exits 0 printing `app rules OK`, or 1 listing `<path>:<line>: <rule>: <detail>`.
`--check` is accepted for symmetry with the generators; this tool never writes.

Sources are read as whole files with comments removed, so a call split over several lines
is caught and a word in a comment or a string is not.
"""
import argparse
import plistlib
import re
import sys
import urllib.parse
from pathlib import Path
from typing import NamedTuple

APP = "App"
TOKENS = "App/DesignSystem/ColorToken.swift"
GENERATED = {TOKENS, "App/Localization/L10nKey.swift"}
# Exempt from the literal rules (strings, colours, sizes) only.
DEBUG = "App/Debug/"
LITERAL_RULES = {"literal-string", "raw-colour", "raw-size"}
# Where every string literal with words is a violation, so that a component of our own
# cannot be handed a sentence.
VIEW_PATHS = ("App/Screens/", "App/DesignSystem/Components/", "App/RootView.swift")
LANGUAGE_TAGS = {"so", "nb", "en", "en_GB", "en-GB"}
TYPE_STYLE = "App/DesignSystem/TypeStyle.swift"
USER_DEFAULTS_FILES = {
    "App/Model/AppSettings.swift", "App/Model/UsageCounters.swift", "App/Model/Dependencies.swift"}
HISTORY = "App/History/"

# Calls that show their string arguments, or are read out by VoiceOver.
SHOWING_CALL_RE = re.compile(
    r"(?:(?<![\w])(?:Text|Button|Label|Link|Toggle|TextField|SecureField|Picker|DatePicker"
    r"|Stepper|Slider|Section|NavigationLink|Menu|DisclosureGroup|LabeledContent|ProgressView"
    r"|Gauge|ContentUnavailableView|GroupBox|ControlGroup|Tab|Image|LocalizedStringKey"
    r"|LocalizedStringResource|NSLocalizedString|AttributedString|String(?=\s*\(\s*localized\b))"
    r"|\.(?:navigationTitle|navigationSubtitle|alert|confirmationDialog|help|badge|searchable"
    r"|accessibility|accessibilityLabel|accessibilityHint|accessibilityValue"
    r"|accessibilityIdentifier|accessibilityInputLabels|accessibilityCustomContent"
    r"|accessibilityAction|accessibilityRotor))\s*\(")
SHOWING_ASSIGNMENT_RE = re.compile(
    r"\.(?:accessibilityLabel|accessibilityHint|accessibilityValue|accessibilityIdentifier"
    r"|text|title|placeholder)\s*=\s*(?=\")")
# A literal wrapped in one of these is still a direct argument.
WRAPPERS = {"", "String", "Text", "LocalizedStringKey", "LocalizedStringResource",
            "AttributedString"}

COLOUR_NAMES = (r"red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white"
                r"|gray|black|accentColor")
# `.red` on its own is a colour. `.primary` is also an ordinary case name, so it counts
# only inside a call that takes a colour.
IMPLICIT_COLOUR_RE = re.compile(rf"(?<![\w)\]?!])\.(?:{COLOUR_NAMES})\b")
STYLE_NAME_RE = re.compile(
    r"(?<![\w)\]?!])(?<!== )(?<!!= )\.(?:primary|secondary|tertiary|quaternary)\b")
COLOUR_CALL_RE = re.compile(
    r"\.(?:foregroundStyle|foregroundColor|tint|fill|stroke|strokeBorder|background|border"
    r"|shadow|accentColor|listRowBackground|listRowSeparatorTint|toolbarBackground"
    r"|containerBackground|presentationBackground)\s*\(")

SIZE_CALL_RE = re.compile(r"(?:\.padding|\.frame|\.cornerRadius|(?<![\w])EdgeInsets)\s*\(")
SIZE_LABEL_RE = re.compile(r"\b(?:spacing|cornerRadius|cornerSize|minLength)\s*[:=](?!=)")
NUMBER_RE = re.compile(r"(?<![\w.$])(?:0x[0-9A-Fa-f_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)")

# (rule, detail, pattern)
BANNED = [
    ("raw-colour", "a colour only through Color(.token)",
     rf"\bColor\s*\.\s*(?:{COLOUR_NAMES}|primary|secondary)\b"),
    ("raw-colour", "a colour only through Color(.token)",
     rf"\bUIColor\s*\.\s*(?:system\w+|{COLOUR_NAMES}|label|secondaryLabel|tintColor|clear)\b"),
    ("raw-colour", "a colour only through Color(.token)",
     r"\bUIColor(?:\s*\.\s*init)?\s*\(\s*(?:red|white|hue|named|displayP3Red|cgColor|ciColor)\s*:"),
    ("raw-colour", "no colour literals", r"#colorLiteral\b"),
    ("raw-font", "text only through TypeStyle",
     r"\.font\s*\(|\bFont\s*\.\s*(?:system|custom)\b|\bUIFont\b"),
    ("line-limit", "no line limit and no text scaling",
     r"\b(?:lineLimit|minimumScaleFactor)\s*\("),
    ("web-view", "links open in SFSafariViewController only", r"\bWKWebView\b"),
    ("letter-storage", "letter data lives in ScanSession only",
     r"\b(?:AppStorage|SceneStorage)\b"),
    ("user-defaults", "UserDefaults only in AppSettings, UsageCounters and Dependencies",
     r"\bUserDefaults\b"),
    ("logging", "log only through DiagnosticLog",
     r"\b(?:print|debugPrint|NSLog|os_log)\s*\(|\bLogger(?:\s*\.\s*init)?\s*\("),
    ("dump", "reflection would write letter text out",
     r"\bdump\s*\(|\bMirror\s*\(\s*reflecting\s*:"),
    ("safety-internals", "LetterPipeline owns the safety steps",
     r"\bRedactionEngine(?:\s*\.\s*init)?\s*\(|\bExplainRequest\s*\.\s*make\b"
     r"|\b(?:QuoteGuard|AllowlistGuard|ResultRouting)\s*\."),
    ("letter-result", "a LetterResult is built only under App/History/",
     r"\bLetterResult(?:\s*\.\s*init)?\s*\(|\balreadyGuarded\s*:"),
    ("left-right", "leading and trailing, never left or right",
     r"(?<![\w)\]?!])\.(?:left|right)\b"
     r"|\b(?:TextAlignment|NSTextAlignment|UIRectEdge)\s*\.\s*(?:left|right)\b"),
    ("phone-locale", "the language is the app's, not the phone's",
     r"\bLocale\s*\.\s*(?:current|autoupdatingCurrent)\b"),
    ("network", "requests go through ExplainClient", r"\bURLSession\b"),
]


class Violation(NamedTuple):
    path: str
    line: int
    rule: str
    detail: str


class Literal(NamedTuple):
    start: int  # index of the opening quote (or its first #)
    text: str  # the characters written in it, without escapes and interpolations
    interpolated: bool


def scan(source):
    """Return (code, literals). `code` is `source` with comments blanked and the text of
    string literals masked, character for character, so positions and lines still match.
    Interpolated expressions stay as code."""
    code = list(source)
    literals = []
    end = len(source)

    def blank(start, stop, char=" "):
        for i in range(start, min(stop, end)):
            if code[i] != "\n":
                code[i] = char

    def read_code(i, in_interpolation):
        depth = 0
        while i < end:
            c = source[i]
            if source.startswith("//", i):
                stop = source.find("\n", i)
                stop = end if stop < 0 else stop
                blank(i, stop)
                i = stop
            elif source.startswith("/*", i):
                level, j = 1, i + 2
                while j < end and level:
                    if source.startswith("/*", j):
                        level, j = level + 1, j + 2
                    elif source.startswith("*/", j):
                        level, j = level - 1, j + 2
                    else:
                        j += 1
                blank(i, j)
                i = j
            elif c == '"' or (c == "#" and re.compile(r'#+"').match(source, i)):
                i = read_string(i)
            else:
                if c == "(":
                    depth += 1
                elif c == ")":
                    if in_interpolation and depth == 0:
                        return i
                    depth -= 1
                i += 1
        return i

    def read_string(start):
        i = start
        while source[i] == "#":
            i += 1
        hashes = "#" * (i - start)
        multiline = source.startswith('"""', i)
        quote = '"""' if multiline else '"'
        i += len(quote)
        closing, escape = quote + hashes, "\\" + hashes
        text, interpolated = [], False
        while i < end and not source.startswith(closing, i):
            if not multiline and source[i] == "\n":
                break
            if source.startswith(escape, i):
                after = i + len(escape)
                if source.startswith("(", after):
                    interpolated = True
                    blank(i, after, "_")
                    i = read_code(after + 1, True) + 1
                    continue
                unicode = re.compile(r"u\{[0-9A-Fa-f]*\}").match(source, after)
                stop = unicode.end() if unicode else after + 1
                blank(i, stop, "_")
                i = stop
                continue
            text.append(source[i])
            blank(i, i + 1, "_")
            i += 1
        literals.append(Literal(start, "".join(text), interpolated))
        return i + len(closing) if source.startswith(closing, i) else i

    read_code(0, False)
    return "".join(code), literals


def arguments(code, opening):
    """Yield (index, stack) for each character inside the bracket at `opening`. `stack`
    holds the brackets open between it and that one, as (bracket, name called)."""
    stack = []
    for i in range(opening + 1, len(code)):
        c = code[i]
        if c in ")]}":
            if not stack:
                return
            stack.pop()
        yield i, stack
        if c in "([{":
            called = re.search(r"(\w*)\s*$", code[max(0, i - 80):i])[1] if c == "(" else ""
            stack.append((c, called))


def direct(stack):
    return all(b == "[" or (b == "(" and called in WRAPPERS) for b, called in stack)


def value_end(code, start):
    """Where the expression that starts at `start` ends."""
    depth = 0
    seen = False
    for i in range(start, len(code)):
        c = code[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                return i
            depth -= 1
        elif depth == 0 and (c == "," or (c == "\n" and seen)):
            return i
        seen = seen or not c.isspace()
    return len(code)


def literal_string_hits(rel, code, literals):
    by_start = {lit.start: lit for lit in literals}
    shown = set()
    for call in SHOWING_CALL_RE.finditer(code):
        shown.update(i for i, stack in arguments(code, call.end() - 1)
                     if i in by_start and direct(stack))
    shown.update(m.end() for m in SHOWING_ASSIGNMENT_RE.finditer(code) if m.end() in by_start)
    for lit in literals:
        words = lit.interpolated or any(c.isalpha() for c in lit.text)
        in_view = rel.startswith(VIEW_PATHS) and words and lit.text not in LANGUAGE_TAGS
        if in_view or (lit.start in shown and (lit.text or lit.interpolated)):
            yield lit.start


def token_colour_hits(code, tokens):
    """Color(...) takes `.token` cases or a value; never a label, a string or another member."""
    for call in re.finditer(r"(?<![\w])Color(?:\s*\.\s*init)?\s*\(", code):
        inside = []
        for i, _ in arguments(code, call.end() - 1):
            inside.append(code[i])
        args = "".join(inside)
        members = re.findall(r"(?<![\w)\]?!])\.(\w+)", args)
        if re.match(r"\s*\w+\s*:", args) or any(m not in tokens for m in members):
            yield call.start()


def colour_hits(code, tokens):
    yield from token_colour_hits(code, tokens)
    yield from (m.start() for m in IMPLICIT_COLOUR_RE.finditer(code))
    for call in COLOUR_CALL_RE.finditer(code):
        for i, stack in arguments(code, call.end() - 1):
            if direct(stack) and STYLE_NAME_RE.match(code, i):
                yield i


def size_hits(code):
    def numbers(start, stop):
        for m in NUMBER_RE.finditer(code, start, stop):
            text = m[0].replace("_", "")
            value = int(text, 16) if text.startswith("0x") else float(text)
            if value != 0:
                yield m.start()

    for call in SIZE_CALL_RE.finditer(code):
        stop = call.end()
        for i, _ in arguments(code, call.end() - 1):
            stop = i + 1
        yield from numbers(call.end(), stop)
    for label in SIZE_LABEL_RE.finditer(code):
        yield from numbers(label.end(), value_end(code, label.end()))


def check_source(rel, source, tokens):
    code, literals = scan(source)
    hits = [(i, "literal-string", "show text through L10nKey")
            for i in literal_string_hits(rel, code, literals)]
    hits += [(i, "raw-colour", "a colour only through Color(.token)")
             for i in colour_hits(code, tokens)]
    hits += [(i, "raw-size", "sizes only through Space, Radius and Size")
             for i in size_hits(code)]
    for rule, detail, pattern in BANNED:
        hits += [(m.start(), rule, detail) for m in re.finditer(pattern, code)]
    found = {}
    for index, rule, detail in sorted(hits):
        allowed = (
            (rel.startswith(DEBUG) and rule in LITERAL_RULES)
            or (rule == "raw-font" and rel == TYPE_STYLE)
            or (rule == "user-defaults" and rel in USER_DEFAULTS_FILES)
            or (rule == "letter-result" and rel.startswith(HISTORY)))
        line = source.count("\n", 0, index) + 1
        if not allowed:
            found.setdefault((line, rule), Violation(rel, line, rule, detail))
    return list(found.values())


def token_cases(root):
    path = Path(root) / TOKENS
    if not path.is_file():
        return set()
    return set(re.findall(r"^\s*case (\w+)", path.read_text(encoding="utf-8"), re.M))


def is_loopback(endpoint):
    if not isinstance(endpoint, str):
        return False
    url = urllib.parse.urlsplit(endpoint)
    return url.scheme == "http" and bool(
        re.fullmatch(r"(?:127\.0\.0\.1|localhost|\[::1\])(?::\d+)?", url.netloc))


def check_plists(root):
    violations = []
    for configuration in ("Debug", "Release"):
        rel = f"Config/App-{configuration}.plist"
        try:
            info = plistlib.loads((Path(root) / rel).read_bytes())
        except (OSError, plistlib.InvalidFileException, ValueError):
            violations.append(Violation(rel, 1, "plist", "missing or unreadable"))
            continue
        problems = []
        endpoint = info.get("BHExplainEndpoint")
        if configuration == "Debug":
            if not is_loopback(endpoint):
                problems.append("the Debug endpoint host must be 127.0.0.1, localhost or ::1")
        else:
            if endpoint != "":
                problems.append("the Release endpoint must be empty")
            if "NSAppTransportSecurity" in info:
                problems.append("Release has no NSAppTransportSecurity")
        violations += [Violation(rel, 1, "plist", p) for p in problems]
    return violations


def check(root):
    root = Path(root)
    tokens = token_cases(root)
    violations = []
    for path in sorted((root / APP).rglob("*.swift")):
        rel = path.relative_to(root).as_posix()
        if rel not in GENERATED:
            violations += check_source(rel, path.read_text(encoding="utf-8"), tokens)
    return violations + check_plists(root)


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    args = parser.parse_args(argv)
    violations = check(args.root)
    if violations:
        for v in violations:
            print(f"{v.path}:{v.line}: {v.rule}: {v.detail}")
        return 1
    print("app rules OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
