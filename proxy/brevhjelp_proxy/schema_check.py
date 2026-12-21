"""Schema 1.0 check without runtime dependencies.

Validates a decoded model reply against the generated contract schema (JSON Schema
draft 2020-12, the keyword subset the schema uses). Errors are content-free: a JSON
pointer plus the failing keyword, never a value. Also builds the minimal low-confidence
object the proxy returns when the model's output cannot be made valid.
"""
import re

from brevhjelp_proxy.contract import SCHEMA

SUPPORTED_KEYWORDS = frozenset({
    "$comment", "$defs", "$id", "$ref", "$schema", "additionalProperties", "allOf",
    "anyOf", "const", "contains", "description", "enum", "format", "if", "items",
    "maxItems", "maxLength", "minLength", "not", "oneOf", "pattern", "properties",
    "required", "then", "title", "type", "uniqueItems",
})

_REF_PREFIX = "#/$defs/"
_TRAILING_DOLLAR = re.compile(r"(?<!\\)((?:\\\\)*)\$\Z")
_pattern_cache: dict[str, re.Pattern] = {}


def _pattern(source: str) -> re.Pattern:
    compiled = _pattern_cache.get(source)
    if compiled is None:
        # JSON Schema patterns are unanchored (search). An unescaped trailing `$` must
        # match only at the very end, as ECMA-262 does without the m flag.
        compiled = re.compile(_TRAILING_DOLLAR.sub(r"\1\\Z", source))
        _pattern_cache[source] = compiled
    return compiled


def _is_number(value: object) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def _equal(a: object, b: object) -> bool:
    """JSON equality: booleans are not numbers; 1 equals 1.0."""
    if isinstance(a, bool) or isinstance(b, bool):
        return isinstance(a, bool) and isinstance(b, bool) and a == b
    if _is_number(a) and _is_number(b):
        return a == b
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(_equal(x, y) for x, y in zip(a, b))
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(_equal(a[k], b[k]) for k in a)
    if isinstance(a, (list, dict)) or isinstance(b, (list, dict)):
        return False
    return type(a) is type(b) and a == b


def _type_ok(name: str, value: object) -> bool:
    if name == "null":
        return value is None
    if name == "boolean":
        return isinstance(value, bool)
    if name == "string":
        return isinstance(value, str)
    if name == "array":
        return isinstance(value, list)
    if name == "object":
        return isinstance(value, dict)
    if name == "number":
        return _is_number(value)
    if name == "integer":
        return isinstance(value, int) and not isinstance(value, bool) or (
            isinstance(value, float) and value.is_integer())
    raise ValueError(f"unsupported type: {name}")


def _resolve(ref: str) -> dict:
    if not ref.startswith(_REF_PREFIX):
        raise ValueError("unsupported $ref")
    return SCHEMA["$defs"][ref[len(_REF_PREFIX):]]


def _escape(token: str) -> str:
    return token.replace("~", "~0").replace("/", "~1")


def _check(schema: dict, value: object, ptr: str, errors: list[str]) -> None:
    def fail(keyword: str) -> None:
        errors.append(f"{ptr or '/'}: {keyword}")

    def valid(sub: dict, instance: object = value) -> bool:
        found: list[str] = []
        _check(sub, instance, ptr, found)
        return not found

    for keyword in schema:
        if keyword not in SUPPORTED_KEYWORDS:
            raise ValueError(f"unsupported keyword: {keyword}")

    if "$ref" in schema:
        _check(_resolve(schema["$ref"]), value, ptr, errors)
    if "type" in schema:
        names = schema["type"] if isinstance(schema["type"], list) else [schema["type"]]
        if not any(_type_ok(n, value) for n in names):
            fail("type")
    if "const" in schema and not _equal(value, schema["const"]):
        fail("const")
    if "enum" in schema and not any(_equal(value, v) for v in schema["enum"]):
        fail("enum")
    if isinstance(value, str):
        if "minLength" in schema and len(value) < schema["minLength"]:
            fail("minLength")
        if "maxLength" in schema and len(value) > schema["maxLength"]:
            fail("maxLength")
        if "pattern" in schema and not _pattern(schema["pattern"]).search(value):
            fail("pattern")
    if isinstance(value, list):
        if "maxItems" in schema and len(value) > schema["maxItems"]:
            fail("maxItems")
        if schema.get("uniqueItems") and any(
                _equal(value[i], value[j])
                for i in range(len(value)) for j in range(i + 1, len(value))):
            fail("uniqueItems")
        if "items" in schema:
            for index, item in enumerate(value):
                _check(schema["items"], item, f"{ptr}/{index}", errors)
        if "contains" in schema and not any(valid(schema["contains"], v) for v in value):
            fail("contains")
    if isinstance(value, dict):
        for key in schema.get("required", []):
            if key not in value:
                errors.append(f"{ptr}/{_escape(key)}: required")
        properties = schema.get("properties", {})
        for key, sub in properties.items():
            if key in value:
                _check(sub, value[key], f"{ptr}/{_escape(key)}", errors)
        if "additionalProperties" in schema:
            extra = schema["additionalProperties"]
            for key in value:
                if key not in properties:
                    if extra is False:
                        # Reported at the object: the extra key's name is model output.
                        fail("additionalProperties")
                    elif extra is not True:
                        _check(extra, value[key], f"{ptr}/{_escape(key)}", errors)
    if "allOf" in schema:
        for sub in schema["allOf"]:
            _check(sub, value, ptr, errors)
    if "anyOf" in schema and not any(valid(s) for s in schema["anyOf"]):
        fail("anyOf")
    if "oneOf" in schema and sum(valid(s) for s in schema["oneOf"]) != 1:
        fail("oneOf")
    if "not" in schema and valid(schema["not"]):
        fail("not")
    if "if" in schema and "then" in schema and valid(schema["if"]):
        _check(schema["then"], value, ptr, errors)


def validate(obj: object) -> list[str]:
    """Errors for obj against schema 1.0; empty when valid. Never contains a value."""
    errors: list[str] = []
    _check(SCHEMA, obj, "", errors)
    return errors


def minimal_low_confidence() -> dict:
    """The object returned when the model's output cannot be made valid. Fresh each call."""
    return {
        "schema_version": "1.0",
        "sender": None,
        "sender_key": "annet",
        "sender_source_quote": None,
        "letter_type": "annet",
        "letter_type_source_quote": None,
        "letter_date": None,
        "letter_date_source_quote": None,
        "summary_so": "This part could not be shown.",
        "summary_nb_easy": "Denne delen kan ikke vises.",
        "summary_en": "This part could not be shown.",
        "deadline": None,
        "deadline_source_quote": None,
        "deadline_basis": None,
        "what_to_do": [],
        "contact": {"phone": None, "email": None, "source_quote": None},
        "official_link": {"domain": None, "url": None},
        "confidence": "low",
        "confidence_reasons": ["schema_invalid"],
        "uncertain_fields": [],
        "needs_human_help": True,
        "original_language_detected": "unknown",
    }
