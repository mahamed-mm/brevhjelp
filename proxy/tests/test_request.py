import json
import pathlib
import unittest

from brevhjelp_proxy.request import (
    MAX_BODY_BYTES,
    ExplainRequest,
    RequestRejected,
    parse_request,
)

JSON_CT = "application/json"


def body(**over):
    obj = {"schema_version": "1.0", "text": "Hei", "page_count": 1}
    obj.update(over)
    return json.dumps(obj, ensure_ascii=False).encode("utf-8")


def letter_texts():
    root = pathlib.Path(__file__).resolve().parents[2] / "evals" / "letters"
    out = []
    for path in sorted(root.glob("L[0-9][0-9]-*.md")):
        lines = path.read_text(encoding="utf-8").splitlines()
        start = lines.index("## Letter text (as recognised)") + 1
        end = lines.index("## Expected output")
        out.append("\n".join(lines[start:end]).strip())
    return out


class ParseRequestTests(unittest.TestCase):
    def assertRejected(self, status, code, raw, ct=JSON_CT):
        with self.assertRaises(RequestRejected) as cm:
            parse_request(raw, ct)
        self.assertEqual(cm.exception.status, status)
        self.assertEqual(cm.exception.code, code)
        return cm.exception

    def test_valid(self):
        req = parse_request(body(text="Hei æøå", page_count=3), JSON_CT)
        self.assertEqual(req, ExplainRequest("1.0", "Hei æøå", 3))

    def test_content_type_variants(self):
        for ct in ("application/json; charset=utf-8", "Application/JSON", "application/json;charset=UTF-8"):
            parse_request(body(), ct)

    def test_bad_content_type(self):
        for ct in (None, "text/plain", "application/jsonp", "application/x-www-form-urlencoded", ""):
            self.assertRejected(400, "invalid_request", body(), ct)

    def test_too_large_before_decode(self):
        self.assertRejected(413, "too_large", b"\xff" * (MAX_BODY_BYTES + 1))
        self.assertRejected(413, "too_large", b"{" + b" " * MAX_BODY_BYTES)

    def test_size_boundary_not_413(self):
        raw = b"\xff" * MAX_BODY_BYTES
        self.assertRejected(400, "invalid_request", raw)

    def test_invalid_input(self):
        self.assertRejected(400, "invalid_request", b"\xff\xfe{}")
        self.assertRejected(400, "invalid_request", b"not json")
        self.assertRejected(400, "invalid_request", b"")
        self.assertRejected(400, "invalid_request", b"[]")
        self.assertRejected(400, "invalid_request", b'"x"')

    def test_keys(self):
        self.assertRejected(400, "invalid_request", b'{"schema_version":"1.0","text":"a"}')
        self.assertRejected(400, "invalid_request", b'{"schema_version":"1.0","text":"a","page_count":1,"x":1}')
        self.assertRejected(400, "invalid_request", b'{"schema_version":"1.0","text":"a","text":"b","page_count":1}')

    def test_schema_version(self):
        self.assertRejected(400, "invalid_request", body(schema_version="1.1"))
        self.assertRejected(400, "invalid_request", body(schema_version=1.0))

    def test_text(self):
        self.assertRejected(400, "invalid_request", body(text=""))
        self.assertRejected(400, "invalid_request", body(text="a" * 40_001))
        self.assertRejected(400, "invalid_request", body(text=5))
        self.assertEqual(len(parse_request(body(text="a" * 40_000), JSON_CT).text), 40_000)

    def test_lone_surrogate_text_is_invalid(self):
        for escaped in ("\\ud800", "a\\udfffb", "\\ud800\\ud800"):
            raw = ('{"schema_version": "1.0", "text": "%s", "page_count": 1}' % escaped).encode()
            with self.subTest(escaped=escaped):
                self.assertRejected(400, "invalid_request", raw)
        paired = b'{"schema_version": "1.0", "text": "\\ud83d\\ude00", "page_count": 1}'
        self.assertEqual(parse_request(paired, JSON_CT).text, "\U0001F600")

    def test_page_count(self):
        for bad in ("0", "11", "true", "false", "2.0", '"2"', "null", "-1"):
            raw = ('{"schema_version":"1.0","text":"a","page_count":%s}' % bad).encode()
            self.assertRejected(400, "invalid_request", raw)
        for good in (1, 10):
            self.assertEqual(parse_request(body(page_count=good), JSON_CT).page_count, good)

    def test_repr_and_error_hold_no_content(self):
        req = parse_request(body(text="Hemmelig brev"), JSON_CT)
        for s in (repr(req), str(req)):
            self.assertEqual(s, "ExplainRequest(chars=13, pages=1)")
            self.assertNotIn("Hemmelig", s)
        err = self.assertRejected(400, "invalid_request", body(text=""))
        self.assertEqual(str(err), "invalid_request")
        self.assertEqual(repr(err), "RequestRejected('invalid_request')")

    def test_frozen(self):
        req = parse_request(body(), JSON_CT)
        with self.assertRaises(Exception):
            req.text = "x"

    def test_fortyThousandCharacterLettersFitTheBodyLimit(self):
        texts = letter_texts()
        self.assertEqual(len(texts), 20)
        worst = 0
        for text in texts:
            seg = []
            n = 0
            while sum(len(s) for s in seg) < 40_000:
                n += 1
                seg.append("— Page %d —\n" % min(n, 10) + text + "\n")
            full = "".join(seg)[:40_000]
            raw = json.dumps(
                {"schema_version": "1.0", "text": full, "page_count": 10}, ensure_ascii=False
            ).encode("utf-8")
            worst = max(worst, len(raw))
            self.assertLessEqual(len(raw), MAX_BODY_BYTES)
            self.assertEqual(len(parse_request(raw, JSON_CT).text), 40_000)
        self.assertLessEqual(worst, MAX_BODY_BYTES)


if __name__ == "__main__":
    unittest.main()
