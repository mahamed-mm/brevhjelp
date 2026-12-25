#!/usr/bin/env python3
"""Keep raw colours, sizes, fonts and sentences, and a few banned calls, out of App/.

Also keep letter text in the app: the package sources are searched for the ways out, and
project.yml must leave App/Debug out of Release.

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
# Of the rules here, only the ways out of the app (`way_out_hits`) hold in the package too.
PACKAGE = "DocumentCore/Sources"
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
# The only files that write to a settings store through a `.defaults` that they were handed.
DEFAULTS_WRITE_FILES = USER_DEFAULTS_FILES | {"App/Model/AppModel.swift", "App/Debug/DebugLaunch.swift"}
# The only files that open an address: a phone number from the letter, the app's own page in the
# phone's settings, and the one that throws every link in letter text away.
OPENING_FILES = {
    "App/DesignSystem/Components/ContactBlock.swift",
    "App/Screens/Onboarding/CameraDeniedView.swift",
    "DocumentCore/Sources/PrivacyUI/SensitiveText.swift"}
HISTORY = "App/History/"
# The only file that reads the phone's languages: the name of Apple's permission button
# follows the phone, not the app.
SYSTEM_WORDS = "App/Localization/SystemWords.swift"
# The only file with an alert that deletes: its red button must not come under the finger that
# asked for it.
DELETION_QUESTION = "App/Screens/History/DeletionQuestion.swift"
# The only screens that delete something saved. Each call is the work of a `Deletion`, so that
# nothing goes without a question. A new one belongs here only if that is true of it too.
DELETING_SCREENS = {
    "App/Screens/History/HistoryView.swift", "App/Screens/History/SavedLetterView.swift",
    "App/Screens/Result/DeletesResult.swift", "App/Screens/Settings/SettingsView.swift"}
# Called on something, also on the line before. `.delete(...)` on its own is a case of an enum.
DELETING_CALL_RE = re.compile(
    r"(?<=[\w)\]}?!])(?<!\bcase)(?:\s*\n\s*)?"
    r"\.(?:delete|deleteAll|turnOffAndDelete|deleteEverything)\b")
PHONE_LANGUAGES_RE = re.compile(r"Locale\s*\.\s*preferredLanguages\b")

# The design system's own files, which name the values everything else refers to.
TOKEN_FILES = {TOKENS} | {f"App/DesignSystem/{name}.swift"
                          for name in ("Metrics", "TypeStyle", "Symbol")}


def names(words):
    return tuple(words.split())


def either(words):
    return "|".join(words)


# Calls and modifiers that show their string arguments, or are read out by VoiceOver.
SHOWING_CALLS = names(
    "Text Button Label Link Toggle TextField SecureField Picker DatePicker Stepper Slider "
    "Section NavigationLink Menu DisclosureGroup LabeledContent ProgressView Gauge "
    "ContentUnavailableView GroupBox ControlGroup Tab Image LocalizedStringKey "
    "LocalizedStringResource NSLocalizedString AttributedString")
SHOWING_MODIFIERS = names(
    "navigationTitle navigationSubtitle alert confirmationDialog help badge searchable "
    "accessibility accessibilityLabel accessibilityHint accessibilityValue "
    "accessibilityIdentifier accessibilityInputLabels accessibilityCustomContent "
    "accessibilityAction accessibilityRotor")
SHOWING_PROPERTIES = names(
    "accessibilityLabel accessibilityHint accessibilityValue accessibilityIdentifier text "
    "title placeholder")
SHOWING_CALL_RE = re.compile(
    rf"(?:(?<![\w])(?:{either(SHOWING_CALLS)}|String(?=\s*\(\s*localized\b))"
    rf"|\.(?:{either(SHOWING_MODIFIERS)}))\s*\(")
SHOWING_ASSIGNMENT_RE = re.compile(rf"\.(?:{either(SHOWING_PROPERTIES)})\s*=\s*(?=\")")
# A literal wrapped in one of these, or in plain parentheses, is still a direct argument.
# (Text and the other wrapping types are showing calls themselves.)
WRAPPERS = ("", "String")

# Colour. Only our own is allowed, so what is matched is any other source of one.
NAMED_COLOURS = names(
    "red orange yellow green mint teal cyan blue indigo purple pink brown white gray black "
    "accentColor")
# `.red` on its own is a colour wherever it stands.
IMPLICIT_COLOUR_RE = re.compile(rf"(?<![\w)\]?!])\.(?:{either(NAMED_COLOURS)})\b")
# In these, an argument with no label (or `color:`) that starts with `.name` is a style.
STYLE_CALLS = names(
    "foregroundStyle foregroundColor tint fill stroke strokeBorder background border shadow "
    "overlay accentColor listRowBackground listRowSeparatorTint toolbarBackground "
    "containerBackground presentationBackground")
STYLE_CALL_RE = re.compile(rf"\.(?:{either(STYLE_CALLS)})\s*\(")
# `.clear` paints nothing; the others are toolbarBackground's visibility.
NOT_STYLES = ("clear", "visible", "hidden", "automatic")
COLOUR_TYPES = ("Color", "UIColor", "AnyShapeStyle")
TYPED_CONSTANT_RE = re.compile(
    rf":\s*(?:{either(COLOUR_TYPES)})\s*[?!]?\s*=\s*(?=\.(?!clear\b)\w)")
TYPED_BODY_RE = re.compile(rf"(?::|->)\s*(?:{either(COLOUR_TYPES)})\s*\??\s*\{{")
# What stands before an implicit member that is the value of something.
VALUE_BEFORE_RE = re.compile(r"(?:\{|:|\?|(?<![=!<>])=|\breturn)\s*$")
# A member compared or matched against is not a colour being chosen.
COMPARED_RE = re.compile(r"(?:==|!=|\bcase(?:\s+\.\w+\s*,)*)\s*$")

# Size. In these, every number but 0 is a violation.
SIZE_CALLS = names(
    "padding frame cornerRadius safeAreaPadding contentMargins listRowInsets lineSpacing "
    "offset shadow")
SIZE_LABELS = names("spacing cornerRadius cornerSize minLength lineWidth")
SIZE_CALL_RE = re.compile(rf"(?:\.(?:{either(SIZE_CALLS)})|(?<![\w])EdgeInsets)\s*\(")
SIZE_LABEL_RE = re.compile(rf"\b(?:{either(SIZE_LABELS)})\s*[:=](?!=)")
# In the view folders every number but 0 and 1 is a violation, unless it is handed to one
# of these, which take no size: element counts, ordering, durations and an OS version.
NOT_SIZE_CALLS = names(
    "prefix suffix dropFirst dropLast zIndex layoutPriority accessibilitySortPriority "
    "seconds milliseconds available")
NOT_SIZE_CALL_RE = re.compile(rf"(?<![\w])(?:{either(NOT_SIZE_CALLS)})\s*\(")
NUMBER_RE = re.compile(r"(?<![\w.$])(?:0x[0-9A-Fa-f_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)")

FONT_MODIFIERS = ("font", "fontWeight", "bold", "dynamicTypeSize")
FONT_KEYS = ("font", "dynamicTypeSize")
LINE_KEYS = ("lineLimit", "minimumScaleFactor")
ENVIRONMENT = r"\.(?:environment|transformEnvironment)\s*\(\s*\\\s*(?:EnvironmentValues\s*)?\."
LOG_CALLS = ("print", "debugPrint", "NSLog", "os_log")
LOG_TYPES = ("Logger", "OSLog")
SAFETY_TYPES = ("RedactionEngine", "QuoteGuard", "DateGuard", "AllowlistGuard", "ResultRouting")
PHONE_LOCALE = ("current", "autoupdatingCurrent", "preferredLanguages")
SIDE_TYPES = ("TextAlignment", "NSTextAlignment", "UIRectEdge")

COLOUR_DETAIL = "a colour only through Color(.token)"
FONT_DETAIL = "text only through TypeStyle"
LINE_DETAIL = "no line limit and no text scaling"
SIZE_DETAIL = "sizes only through Space, Radius and Size"

# (rule, detail, pattern)
BANNED = [
    ("raw-colour", COLOUR_DETAIL, r"\bColor\s*\.\s*(?!(?:clear|init|self)\b)\w+"),
    ("raw-colour", COLOUR_DETAIL, r"\bUIColor\s*\.\s*(?!(?:init|self)\b)\w+"),
    # The one way to a UIColor is from one of our own colours.
    ("raw-colour", COLOUR_DETAIL, r"\bUIColor(?:\s*\.\s*init)?\s*\((?!\s*Color\s*\()"),
    ("raw-colour", "no colour literals", r"#colorLiteral\b"),
    ("raw-font", FONT_DETAIL,
     rf"\.(?:{either(FONT_MODIFIERS)})\s*\(|\bFont\s*\.\s*(?!self\b)\w+|\bUIFont\b"),
    ("raw-font", FONT_DETAIL, rf"{ENVIRONMENT}(?:{either(FONT_KEYS)})\b"),
    ("line-limit", LINE_DETAIL, rf"\b(?:{either(LINE_KEYS)})\s*\(|\bnumberOfLines\b"),
    ("line-limit", LINE_DETAIL, rf"{ENVIRONMENT}(?:{either(LINE_KEYS)})\b"),
    ("web-view", "links open in SFSafariViewController only",
     r"\bWKWebView\b|\bimport\s+(?:\w+\s+)?WebKit\b"),
    ("letter-storage", "letter data lives in ScanSession only",
     r"\b(?:AppStorage|SceneStorage)\b"),
    ("user-defaults",
     "the type UserDefaults is named only in AppSettings, UsageCounters and Dependencies",
     r"\bUserDefaults\b"),
    # Also as a value (`forEach(print)`); `print:` is an argument label.
    ("logging", "log only through DiagnosticLog",
     rf"(?<![\w])(?:{either(LOG_CALLS)})\b(?!\s*:)|\b(?:{either(LOG_TYPES)})\b"),
    ("dump", "reflection would write letter text out",
     r"\bdump\s*\(|\bMirror\s*\(\s*reflecting\s*:"),
    ("safety-internals", "LetterPipeline owns the safety steps",
     rf"\b(?:{either(SAFETY_TYPES)})\b|\bExplainRequest\s*\.\s*make\b"),
    ("letter-result", "a LetterResult is built only under App/History/",
     r"\bLetterResult(?:\s*\.\s*init)?\s*\(|\balreadyGuarded\s*:"),
    ("left-right", "leading and trailing, never left or right",
     r"(?<![\w)\]?!])\.(?:left|right)\b"
     rf"|\b(?:{either(SIDE_TYPES)})\s*\.\s*(?:left|right)\b"),
    ("phone-locale", "the language is the app's, not the phone's",
     rf"\bLocale\s*\.\s*(?:{either(PHONE_LOCALE)})\b"),
    ("network", "requests go through ExplainClient", r"\bURLSession\b"),
]
# The ways by which letter text could leave the app, or a picture come in past the scanner.
# Banned in the app and in the package.
WAYS_OUT = [
    ("pasteboard", "letter text is never copied",
     r"\b(?:UIPasteboard|NSPasteboard|PasteButton|UIPasteControl|copyable|cuttable|onCopyCommand"
     r"|onCutCommand)\b|\btextSelection\s*\(\s*(?:TextSelectability\s*)?\.enabled\b"),
    ("spotlight", "nothing is given to Spotlight or Siri",
     r"\b(?:CoreSpotlight|CSSearchable\w*|AppIntents|AppIntent)\b|\bimport\s+Intents\b"),
    ("sharing", "nothing is shared, exported, printed or dragged out",
     r"\b(?:ShareLink|UIActivityViewController|UIDocumentInteractionController"
     r"|UIDocumentPickerViewController|UIPrintInteractionController|MFMailComposeViewController"
     r"|MFMessageComposeViewController|fileExporter|fileMover|draggable|onDrag)\b"),
    ("user-activity", "no user activity is made or taken",
     r"\b(?:NSUserActivity|userActivity|onContinueUserActivity)\b"),
    ("photo-library", "the photo library is never read or written",
     r"\b(?:PhotosUI|PhotosPicker|PHPhotoLibrary|PHPickerViewController|PHAsset\w*"
     r"|UIImagePickerController|UIImageWriteToSavedPhotosAlbum"
     r"|UISaveVideoAtPathToSavedPhotosAlbum)\b|\bimport\s+Photos\b"),
]
# SwiftUI's `Link` always has a `destination:`, after a title with brackets of its own or none.
OPENING_RE = re.compile(
    r"\bopenURL\b|\bshared\s*\.\s*open\b|\.link\s*=(?!=)"
    r"|\bLink\s*\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*?\bdestination\s*:")
# In the screens history is turned on through `AppModel.turnOnHistory()` only (P181).
TURN_ON_RE = re.compile(
    r"\bhistory\s*[?!]?\s*\.\s*turnOn\b|\bhistoryEnabled\s*(?:=(?!=)|\.\s*toggle\b)")
DEFAULTS_WRITE_RE = re.compile(
    r"\.defaults\s*[?!]?\s*\.\s*(?:set|setValue|removeObject|removePersistentDomain"
    r"|setPersistentDomain|register|addSuite|removeSuite)\b")
# Where project.yml has to leave the debug code out of the app that ships.
RELEASE_EXCLUDES = (
    "targets", "Brevhjelp", "settings", "configs", "Release", "EXCLUDED_SOURCE_FILE_NAMES")
APP_TARGET = ("targets", "Brevhjelp")
TEST_CODE_RE = re.compile(r"^[^#]*(?:\w*Tests\b|TestMaterial|TestSupport)")
DEBUG_EXCLUDED = f'"$(SRCROOT)/{DEBUG}*"'
# `orientation: .right` is how an image lies, not a side of the screen.
ORIENTATION_RE = re.compile(r"orientation\s*:\s*$")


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


def before(code, index):
    """The code just ahead of `index`, enough to tell what the thing there is."""
    return code[max(0, index - 200):index]


def token_colour_hits(code, tokens):
    """Color(...) takes `.token` cases or a value; never a label, a string or another member."""
    for call in re.finditer(r"(?<![\w])Color(?:\s*\.\s*init)?\s*\(", code):
        inside = "".join(code[i] for i, _ in arguments(code, call.end() - 1))
        members = [m[1] for m in re.finditer(r"(?<![\w)\]?!])\.(\w+)", inside)
                   if not COMPARED_RE.search(inside[:m.start()])]
        if re.match(r"\s*\w+\s*:", inside) or any(m not in tokens for m in members):
            yield call.start()


def implicit_members(code, opening):
    """Indices of `.name` directly inside the bracket at `opening`, or inside blocks and
    grouping parentheses within it, but not inside another call."""
    for i, stack in arguments(code, opening):
        if code[i] == "." and re.compile(r"\.[A-Za-z]").match(code, i) and all(
                b == "{" or (b == "(" and not called) for b, called in stack):
            yield i


def style_argument_hits(code):
    for call in STYLE_CALL_RE.finditer(code):
        start = call.end()
        commas = [i for i, stack in arguments(code, start - 1) if code[i] == "," and not stack]
        for i, stack in arguments(code, start - 1):
            member = re.compile(r"\.([A-Za-z]\w*)").match(code, i)
            if not member or member[1] in NOT_STYLES:
                continue
            if not all(b == "(" and not called for b, called in stack):
                continue
            argument = code[max([start - 1] + [c for c in commas if c < i]) + 1:i]
            label = re.match(r"\s*(\w+)\s*:", argument)
            if label:
                if label[1] != "color":
                    continue
                argument = argument[label.end():]
            if not argument.strip() or re.search(r"(?:\?|:)\s*$", argument):
                yield i


def colour_hits(code, tokens):
    yield from token_colour_hits(code, tokens)
    yield from (m.start() for m in IMPLICIT_COLOUR_RE.finditer(code))
    yield from style_argument_hits(code)
    yield from (m.end() for m in TYPED_CONSTANT_RE.finditer(code))
    for body in TYPED_BODY_RE.finditer(code):
        for i in implicit_members(code, body.end() - 1):
            if VALUE_BEFORE_RE.search(before(code, i)) and not code.startswith(".clear", i):
                yield i


def numbers(code, start=0, stop=None, allowed=(0,)):
    for m in NUMBER_RE.finditer(code, start, len(code) if stop is None else stop):
        text = m[0].replace("_", "")
        value = int(text, 16) if text.startswith("0x") else float(text)
        if value not in allowed:
            yield m.start()


def size_hits(code):
    for call in SIZE_CALL_RE.finditer(code):
        stop = call.end()
        for i, _ in arguments(code, call.end() - 1):
            stop = i + 1
        yield from numbers(code, call.end(), stop)
    for label in SIZE_LABEL_RE.finditer(code):
        yield from numbers(code, label.end(), value_end(code, label.end()))


def loose_number_hits(code):
    """Any number but 0 and 1, wherever it stands: a size must not hide in a constant."""
    not_sizes = set()
    for call in NOT_SIZE_CALL_RE.finditer(code):
        not_sizes.update(i for i, stack in arguments(code, call.end() - 1) if direct(stack))
    return [i for i in numbers(code, allowed=(0, 1)) if i not in not_sizes]


def bracket_end(code, opening):
    """The index after the bracket that closes the one at `opening`."""
    stop = opening + 1
    for i, _ in arguments(code, opening):
        stop = i + 1
    return stop + 1


def deleting_alert_hits(code):
    """`.alert(...)` with a destructive button in it or in the closures after it."""
    for call in re.finditer(r"\.alert\s*\(", code):
        stop = bracket_end(code, call.end() - 1)
        while closure := re.compile(r"\s*(?:\w+\s*:\s*)?\{").match(code, stop):
            stop = bracket_end(code, closure.end() - 1)
        if re.search(r"\.destructive\b", code[call.start():stop]):
            yield call.start()


def way_out_hits(rel, code):
    hits = [(m.start(), rule, detail)
            for rule, detail, pattern in WAYS_OUT for m in re.finditer(pattern, code)]
    if rel not in OPENING_FILES:
        hits += [(m.start(), "open-url", "an address is opened only in the files named in this tool")
                 for m in OPENING_RE.finditer(code)]
    return hits


def check_package_source(rel, source):
    code, _ = scan(source)
    found = {}
    for index, rule, detail in sorted(way_out_hits(rel, code)):
        line = source.count("\n", 0, index) + 1
        found.setdefault((line, rule), Violation(rel, line, rule, detail))
    return list(found.values())


def check_project(root):
    """XcodeGen's file is read by indentation: there is no YAML library here."""
    violations = []
    keys = []  # (indent, key) of the mappings the line stands in
    try:
        text = (Path(root) / "project.yml").read_text(encoding="utf-8")
    except OSError:
        text = ""
    is_debug_left_out = False
    for number, line in enumerate(text.splitlines(), 1):
        if tuple(k for _, k in keys[:2]) == APP_TARGET and TEST_CODE_RE.search(line) and (
                len(line) - len(line.lstrip()) > keys[1][0]):
            violations.append(Violation("project.yml", number, "test-code-in-app",
                                        "the app gets no letters and no maker of ID numbers"))
        entry = re.match(r"( *)([^\s#-][^:]*):(.*)$", line)
        if not entry:
            continue
        indent = len(entry[1])
        while keys and keys[-1][0] >= indent:
            keys.pop()
        keys.append((indent, entry[2]))
        if tuple(k for _, k in keys) == RELEASE_EXCLUDES and entry[3].strip() == DEBUG_EXCLUDED:
            is_debug_left_out = True
    if not is_debug_left_out:
        violations.append(
            Violation("project.yml", 1, "debug-in-release", f"Release must leave {DEBUG} out"))
    return violations


def check_source(rel, source, tokens):
    code, literals = scan(source)
    hits = [(i, "literal-string", "show text through L10nKey")
            for i in literal_string_hits(rel, code, literals)]
    if rel not in TOKEN_FILES:
        hits += [(i, "raw-colour", COLOUR_DETAIL) for i in colour_hits(code, tokens)]
    hits += [(i, "raw-size", SIZE_DETAIL) for i in size_hits(code)]
    hits += [(i, "deleting-alert", "ask through DeletionQuestion before something is deleted")
             for i in deleting_alert_hits(code)]
    if rel.startswith("App/Screens/") and rel not in DELETING_SCREENS:
        hits += [(code.index(".", m.start()), "deleting-call",
                  "delete only as the work of a Deletion, in the files named in this tool")
                 for m in DELETING_CALL_RE.finditer(code)]
    for rule, detail, pattern in BANNED:
        hits += [(m.start(), rule, detail) for m in re.finditer(pattern, code)]
    hits += way_out_hits(rel, code)
    if rel.startswith("App/Screens/"):
        hits += [(m.start(), "history-turn-on", "turn history on through AppModel.turnOnHistory()")
                 for m in TURN_ON_RE.finditer(code)]
    if rel not in DEFAULTS_WRITE_FILES:
        hits += [(m.start(), "defaults-write",
                  "write to the settings store only in the files named in this tool")
                 for m in DEFAULTS_WRITE_RE.finditer(code)]

    def line_of(index):
        return source.count("\n", 0, index) + 1

    if rel.startswith(VIEW_PATHS):
        # A line already rejected is not reported a second time for the number on it.
        rejected = {line_of(i) for i, _, _ in hits}
        hits += [(i, "raw-size", SIZE_DETAIL) for i in loose_number_hits(code)
                 if line_of(i) not in rejected]
    found = {}
    for index, rule, detail in sorted(hits):
        allowed = (
            (rel.startswith(DEBUG) and rule in LITERAL_RULES)
            or (rule == "raw-colour" and rel in TOKEN_FILES)
            or (rule == "raw-font" and rel == TYPE_STYLE)
            or (rule == "user-defaults" and rel in USER_DEFAULTS_FILES)
            or (rule == "deleting-alert" and rel == DELETION_QUESTION)
            or (rule == "letter-result" and rel.startswith(HISTORY))
            or (rule == "phone-locale" and rel == SYSTEM_WORDS
                and PHONE_LANGUAGES_RE.match(code, index))
            or (rule == "left-right" and ORIENTATION_RE.search(before(code, index))))
        line = line_of(index)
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
    for path in sorted((root / PACKAGE).rglob("*.swift")):
        rel = path.relative_to(root).as_posix()
        violations += check_package_source(rel, path.read_text(encoding="utf-8"))
    return violations + check_plists(root) + check_project(root)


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
