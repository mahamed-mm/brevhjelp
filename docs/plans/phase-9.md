# Phase 9 — Proxy, Provider and Eval Harness Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a stateless EU proxy, `POST /v1/explain`, that keeps every rule P1–P17; a canary test that proves no letter text reaches any log; and an eval harness that runs and scores the 20 synthetic letters. First, the R45 page-cut fix lands, before any proxy traffic exists.

**Architecture:** the proxy is a small Python package, `proxy/brevhjelp_proxy`. It runs as an AWS Lambda behind a Function URL in the same EU Region as the Bedrock EU inference profile. The pipeline (parse → validate → verify → scan → pair → respond) is plain functions behind a `Provider` interface. Part A builds and tests all of it against mock providers, with no AWS account and no model call. Part B starts only after the founder's prerequisites (Task 14): it deploys staging, runs the canary against it, and runs the first eval on Claude via Bedrock EU. The eval harness imports the same pipeline in process, so it can score the raw model output as well as the verified output.

**Tech Stack:**

- **Proxy:** Python 3.12, standard library plus `boto3` (pinned, pure Python) for Bedrock. The JSON Schema check is hand-written for exactly the keywords schema 4.1 uses. `jsonschema` is a test-only cross-check.
- **Host:** AWS Lambda, python3.12, arm64, Function URL (HTTPS only), defined in an AWS SAM template written as JSON.
- **Tests:** `unittest` (the repo's convention). `botocore.stub.Stubber` for Bedrock, never the network.
- **Swift (Task 1 only):** DocumentCore, Swift 6, Swift Testing.

**Spec:**

- `docs/implementation-plan.md` Phase 9, plus sections 4, 5 and 8
- `docs/ai-pipeline.md` 3.2, 4.1, 5, 6, 7, 8, 9 (P1–P17)
- `docs/architecture.md` 3.5, 5 (L23, L24, L32), 8, 9.6
- `evals/README.md` 1, 3, 4, 5
- `docs/provider-comparison.md` 2 and 8 (route 2), `docs/dpia-draft.md` V1–V11
- Phase 8 ledger ruling R45; `docs/decisions.md`, founder answers of 2026-12-21

## Global Constraints

- **Founder decisions, 2026-12-21:**
  - Provider route 2: Claude on Amazon Bedrock, EU geographic inference profile.
  - Before the DPA: build against mocks. No call to any real provider, not even with synthetic letters, until the DPA is in force and DPIA V1–V11 are answered in writing.
  - Data controller: the founder, as an individual.
  - Proxy host: AWS, the same cloud and Region as the provider.
- **No real provider call before approval.** `BedrockProvider` refuses to construct unless `proxy/config/approval.json` records the DPA date and the V1–V11 record, and the system prompt contains no `[SO:` placeholder. The committed file has every field `null`.
- **Claude never pushes and never deploys.** Claude writes the commands. The founder runs `git push`, `sam deploy` and anything that changes an AWS account.
- **Python:** 3.12. Runtime dependencies are `boto3` only, pinned with hashes in `proxy/requirements.txt`. Test-only dependencies (`jsonschema`) go in `proxy/requirements-dev.txt`. `evals/tools` uses the standard library and the proxy package only.
- **Data:** synthetic letters L01–L20 only. Committed ID-like strings use only the never-valid prefixes `010203 123`, `450607 101`, `311299 124`. Valid numbers are generated at test time, kept in memory, never printed, logged or written. Mutation checks use only a canary such as `CANARY-7Q4Z-NOT-LETTER` or a constant.
- **Request (pipeline 3.2):** body exactly `{"schema_version": "1.0", "text": <1–40 000 chars>, "page_count": <1–10>}`, no other key. Body over 48 KB (49 152 bytes) → 413 before parsing. Any other violation → 400.
- **Response:** `Content-Type: application/json`, `Cache-Control: no-store`, `Pragma: no-cache`, `Strict-Transport-Security: max-age=31536000`. No `Set-Cookie`, no `ETag`, no server or version header. Error bodies are exactly `{"error": "<code>"}`, with codes `too_large`, `invalid_request`, `rate_limited`, `upstream_unavailable`, `upstream_timeout`, `not_found`, `method_not_allowed`.
- **Log line (P3), exactly these keys:** `ts` (UTC ISO-8601), `status`, `latency_ms`, `req_kb`, `resp_kb` (floor of bytes / 1024), `provider_status` (int or null), `provider_ms` (int or null), `rate_limit` (`allow` or `deny`), `quote_failures` (int), `rid` (16 random hex characters from `secrets`). One JSON line per request. Nothing else is ever written to stdout, stderr or `logging` by proxy code.
- **Limits and timing (P5, P6), with the ruling below:**
  - Rate limit: 6 per minute and 40 per hour per `HMAC(salt, ip)`; the salt is from `secrets.token_bytes(32)` and rotates every 86 400 s.
  - Provider timeout 45 s, one attempt on timeout; one retry 1 s after a provider 429 or 5xx.
  - Total proxy budget 50 s from receipt. A regeneration starts only if at least 15 s remain.
  - Lambda timeout 55 s.
- **Bedrock:** model `eu.` inference-profile IDs only. Any ID containing `fable` is rejected (AWS human review). Temperature 0, max output tokens 2 500, botocore retries off (`total_max_attempts: 1`), read timeout 45 s, client Region pinned.
- **Contract files are generated, never hand-edited:** `proxy/brevhjelp_proxy/contract/` holds the schema, system prompt, user template, allowlist and normaliser. `tools/sync_contract.py --check` must report them equal to their sources.

## Rulings made while writing this plan (founder may overturn)

- **R1, time budget.** P6 allows up to three provider calls of 45 s each (first call, schema regeneration, advice regeneration), which can exceed the client's 60 s. A 50 s total budget wins: a step that cannot start in time takes its fallback (minimal object, or blank and low).
- **R2, mechanical advice list.** The proxy scans the quoted phrases of pipeline section 5 except those marked "as an instruction" or "(as your voice)". Those need a reader, so the eval scorer reads them in full. The Somali list is scanned only once `approval.json` records `somali_lists_confirmed: true`.
- **R3, neutral sentence (P10 e).** en "This part could not be shown." / nb "Denne delen kan ikke vises." Until the founder supplies the Somali one, `summary_so` gets the English sentence. Any blanking also sets `confidence = low`, and decision-table row 2 never renders a summary at low confidence, so the user never sees it.
- **R4, delimiters.** If the letter text contains `<<<LETTER_TEXT>>>` or `<<<END_LETTER_TEXT>>>`, the copy sent to the model has the `<<<` of each replaced by `<< <`. Verification still uses the received text.
- **R5, error status.** A provider timeout returns 504 `upstream_timeout`; 429/5xx after the retry returns 502 `upstream_unavailable`. `ExplainClient` maps any post-transmission non-2xx to `.service` and never reads the body (L23).
- **R6, Lambda platform logs.** Log format JSON, system log level WARN, so the START/END/REPORT lines are dropped. The application line goes to stdout and Lambda adds only its timestamp, level and AWS request ID.

## Review Focus

1. **A slow provider plus a regeneration still answers in time.** Two 40 s replies, the first schema-invalid, must return the minimal object in under 50 s. Never a client timeout. (Task 7)
2. **A full 40 000-character letter fits the 48 KB body limit.** L01–L20 repeated to 40 000 characters with 10 page markers serialise to at most 42 373 bytes, measured 2026-12-21. A 40 000-character text must never get 413. (Task 3)
3. **A reply wrapped in a code fence or prose is invalid as a whole.** Never a partial parse, even if the inner JSON is valid. (Task 7)
4. **Every failure action leaves a schema-valid object.** For each of the 20 expected outputs, corrupting each quote in turn, then the link, then a digit run, must still validate against 4.1. (Task 6)
5. **Text holding the delimiter cannot close the letter block early** (R4). (Task 7)

---

## Part A — buildable now, mocks only

### Task 1: R45 — the page cut drops trailing confusable-only tokens

**Files:**
- Create: `DocumentCore/Sources/DocumentText/OCRConfusables.swift`
- Modify: `DocumentCore/Sources/DocumentText/PageLimits.swift` (`droppingCutNumber`), `DocumentCore/Sources/Redaction/CandidateScanner.swift` (`baseValue` uses the shared table)
- Test: `DocumentCore/Tests/DocumentTextTests/PageLimitsTests.swift`, `DocumentCore/Tests/RedactionTests/PageCutRedactionTests.swift`

**Interfaces:**
- Produces: `public enum OCRConfusables { public static func digitValue(_ c: Character) -> Int? }`. It returns pipeline 2.2's mapping (`O o Q`→0, `I l | ! í ì`→1, `S s`→5, `B`→8, `Z z`→2, `G`→6) and `nil` otherwise. The context-dependent `D` is not included; it stays in the scanner.

- [ ] **Step 1: Write the failing tests.**
  - `PageLimitsTests`: `@Test(arguments: ["S", "lO", "OI", "Z", "|!"]) func cutDropsTrailingConfusableToken(tail:)`. A page of filler plus `"010203 123 " + tail` is cut exactly after `tail`. Assert the kept text does not end in a whitespace-separated token made only of confusables, and contains no run of 9 true digits.
  - `PageCutRedactionTests`: `@Test(arguments: 1...3) func pageCutAtConfusableLeavesNoIDPrefix(confusableDigits:)`. Use a generated valid number whose last `confusableDigits` digits are written as confusables after a space. Cut at every offset inside the number. Assert that after `PageLimits.apply` and `RedactionEngine.redact`, the redacted text never holds the number's first 9 digits as a digit sequence (separators removed). Assertion messages never interpolate the number.
- [ ] **Step 2: Run** `xcodebuild test -scheme DocumentCore-Package -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:DocumentTextTests -only-testing:RedactionTests`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement.** `droppingCutNumber` also drops a trailing token whose every character has `OCRConfusables.digitValue != nil`, and keeps looping. `CandidateScanner.baseValue` delegates to `OCRConfusables` for everything except ASCII digits.
- [ ] **Step 4: Run** the full package tests. Expected: PASS, with recall 30/30 and all negative controls unchanged. `python3 tools/check_architecture.py` → `architecture OK`.
- [ ] **Step 5: Commit** "R45: page cut drops trailing confusable-only tokens".

### Task 2: Proxy package scaffold, generated contract files, CI job

**Files:**
- Create: `proxy/brevhjelp_proxy/__init__.py`, `proxy/brevhjelp_proxy/contract/` (generated), `proxy/config/approval.json`, `proxy/requirements.txt`, `proxy/requirements-dev.txt`, `proxy/tests/__init__.py`, `proxy/tests/test_contract.py`, `tools/sync_contract.py`, `tools/tests/test_sync_contract.py`
- Modify: `.github/workflows/ci.yml` (new `proxy` job), `.gitignore` (`proxy/.aws-sam/`)

**Interfaces:**
- Produces: `brevhjelp_proxy.contract` with `SCHEMA: dict`, `SYSTEM_PROMPT: str`, `USER_TEMPLATE: str`, `ALLOWLIST: dict[str, AllowEntry]`. `AllowEntry` holds `url: str | None` and `senders: frozenset[str]`. The `contract/normalise.py` module is a byte copy of `evals/tools/normalise.py`.
- Produces: `approval.json` keys `dpa_accepted_on`, `dpa_terms_copy`, `dpia_v1_v11_recorded_on`, `somali_items_supplied_on`, `somali_lists_confirmed`, all `null` (the last `false`).

- [ ] **Step 1: Write the failing tests.**
  - `test_sync_contract.py`: `--check` exits 1 when a contract file differs from its source; 0 when in sync.
  - Sources:
    - The ```` ```json ```` block of `docs/ai-pipeline.md` 4.1 → `schema-1.0.json`.
    - The first ```` ````text ```` block of section 5 → `system-prompt.txt`.
    - The second → `user-template.txt`.
    - The section 6 table → `allowlist.json`: key → canonical URL or null, plus permitted `sender_key`s.
    - `evals/tools/normalise.py` → `normalise.py`.
  - `test_contract.py`:
    - `ALLOWLIST["nav.no"].url == "https://www.nav.no/"`.
    - `ALLOWLIST["altinn.no"].senders == {"skatteetaten"}`.
    - `ALLOWLIST["kommune"].url is None`.
    - `"<<<LETTER_TEXT>>>" in USER_TEMPLATE`.
    - `SCHEMA["additionalProperties"] is False`.
- [ ] **Step 2: Run** `python3 -m unittest discover -s tools/tests` and `python3 -m unittest discover -s proxy/tests -t proxy`. Expected: FAIL.
- [ ] **Step 3: Implement** `tools/sync_contract.py [--check] [--root PATH]`, modelled on `tools/sync_fixtures.py`. Generate the contract files.
- [ ] **Step 4: Add the CI job `proxy`.** Ubuntu, `actions/setup-python` with 3.12, `pip install --require-hashes -r proxy/requirements.txt -r proxy/requirements-dev.txt`, `python3 tools/sync_contract.py --check`, then the proxy tests. Also add `sync_contract.py --check` to the `checks` job.
- [ ] **Step 5: Run** both test commands. Expected: PASS.
- [ ] **Step 6: Commit** "Proxy scaffold: generated contract files, sync check, CI job".

### Task 3: Request parsing (P8)

**Files:**
- Create: `proxy/brevhjelp_proxy/request.py`, `proxy/tests/test_request.py`

**Interfaces:**
- Produces:
  - `MAX_BODY_BYTES = 49_152`.
  - `@dataclass(frozen=True) class ExplainRequest: schema_version: str; text: str; page_count: int`. Its `__repr__` shows counts only (characters, pages).
  - `class RequestRejected(Exception): status: int; code: str`. Its message carries no content.
  - `parse_request(body: bytes, content_type: str | None) -> ExplainRequest`.

- [ ] **Step 1: Write the failing tests.**
  - 413 `too_large` for 49 153 bytes, checked before any decode (a 49 153-byte body of invalid UTF-8 still gets 413).
  - 400 `invalid_request` for:
    - invalid UTF-8
    - non-JSON
    - a top-level array
    - a missing or extra key
    - `schema_version` `"1.1"`
    - `text` `""` or of 40 001 characters
    - `page_count` 0, 11, `true` or `2.0`
    - a `content_type` other than `application/json` (parameters allowed)
  - Valid: `text` exactly 40 000 characters.
  - `fortyThousandCharacterLettersFitTheBodyLimit`: each of L01–L20's text block repeated and cut to 40 000 characters, `page_count` 10, serialises (`ensure_ascii=False`) under `MAX_BODY_BYTES` and parses.
  - `repr` contains no letter word.
- [ ] **Step 2: Run** the proxy tests. Expected: FAIL (`No module named 'brevhjelp_proxy.request'`).
- [ ] **Step 3: Implement** `parse_request`. Use `json.loads` with `object_pairs_hook` to reject duplicate keys. Check the 413 before decoding. Count `len(text)` in code points, the same count the client caps.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: strict request parsing (P8)".

### Task 4: Schema check and the minimal low-confidence object

**Files:**
- Create: `proxy/brevhjelp_proxy/schema_check.py`, `proxy/tests/test_schema_check.py`

**Interfaces:**
- Produces:
  - `SUPPORTED_KEYWORDS: frozenset[str]`.
  - `validate(obj: object) -> list[str]`: content-free errors, each a JSON pointer plus the failing keyword, never a value.
  - `minimal_low_confidence() -> dict`: `schema_version "1.0"`, `confidence "low"`, `needs_human_help true`, `confidence_reasons ["schema_invalid"]`, `original_language_detected "unknown"`, every other field null or empty as 4.1 allows.

- [ ] **Step 1: Write the failing tests.**
  - `schemaUsesOnlySupportedKeywords`: walk `SCHEMA`; every keyword is in `SUPPORTED_KEYWORDS`.
  - Each `## Expected output` JSON block in L01–L20 validates with no errors.
  - `minimal_low_confidence()` validates.
  - Every error string is free of the offending value. Test with a planted canary value in `summary_en`.
  - `crossCheckWithJsonschema`: a corpus of the 20 expected outputs plus 40 single mutations of them gives the same valid/invalid verdict as `jsonschema.Draft202012Validator`. The mutations: a wrong enum value, an extra key, a missing required key, an over-long quote, a wrong type, `low` without `needs_human_help`, a URL in a summary (pipeline 6 rule 2: 4.1 rejects it).
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** a recursive validator for exactly the keywords the schema uses (`$ref` into `$defs`, `type`, `enum`, `const`, `required`, `properties`, `additionalProperties`, `items`, `minItems`, `maxItems`, `minLength`, `maxLength`, `pattern`, `oneOf`, `anyOf`, `not`, `if`/`then`/`else`, `minimum`, `maximum`, `format` as the schema uses it). Patterns use `re.fullmatch` only where the schema anchors them; follow ECMA-262 `search` semantics otherwise.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: schema 1.0 check without runtime dependencies".

### Task 5: Quote verification (pipeline section 7)

**Files:**
- Create: `proxy/brevhjelp_proxy/dates.py`, `proxy/brevhjelp_proxy/verify.py`, `proxy/tests/test_dates.py`, `proxy/tests/test_verify.py`

**Interfaces:**
- Consumes: `contract.normalise` (`normalise(s) -> str`, the 7.1 steps), `SCHEMA` enums.
- Produces:
  - `parse_dates(s: str) -> list[datetime.date]`: dd.mm.yyyy, dd.mm.yy, `d. <måned> yyyy`, bokmål and nynorsk month names, any case.
  - `add_period(d: date, n: int, unit: str) -> date`: weeks = 7 days; months are calendar months, clamped to the last day.
  - `verify(expl: dict, text: str) -> tuple[dict, int]`: returns a new dict with every 7.2 failure action applied, and the failure count.

- [ ] **Step 1: Write the failing tests.**
  - `test_dates.py`: the same cases as `NorwegianDatesTests.swift` (read that file), plus `add_period(date(2027,1,31), 1, "måned") == date(2027,2,28)`.
  - `test_verify.py`:
    - `allFixturesStable`: for L01–L20, `verify(expected, text)` returns `expected` unchanged with 0 failures.
    - One test per row of the 7.2 table, each asserting the exact failure action: absolute deadline with a date that differs; relative anchored with the wrong arithmetic; relative unanchored with a quote not in the text; contact phone digits absent; email absent; a what_to_do quote absent (item removed); all items removed; sender quote absent (`sender` in `uncertain_fields`); type quote absent; letter-date mismatch cascading to a `relative_anchored` deadline.
    - A quote holding `[ID number removed]`, a quote holding a page marker, and a quote of 7 characters all fail.
    - "Confidence capped at medium" turns high into medium and leaves medium and low alone.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement**, mirroring `DocumentCore/Sources/LetterSchema/QuoteGuard.swift` and `NorwegianDates.swift` rule for rule. Where the Swift and section 7 differ, section 7 wins; record the difference in the task report.
- [ ] **Step 4: Run** the proxy tests and `python3 -m unittest evals/tools/test_normalise.py`. Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: quote verification and Norwegian dates (pipeline 7)".

### Task 6: Scans and post-processing (P10 c, e, f, f2, g, h)

**Files:**
- Create: `proxy/brevhjelp_proxy/scans.py`, `proxy/brevhjelp_proxy/postprocess.py`, `proxy/tests/test_scans.py`, `proxy/tests/test_postprocess.py`

**Interfaces:**
- Consumes: `verify`, `ALLOWLIST`, `SYSTEM_PROMPT` (to extract the forbidden lists, ruling R2).
- Produces:
  - `forbidden_phrases(lang: str) -> tuple[str, ...]`, extracted from `SYSTEM_PROMPT` at import.
  - `advice_hits(expl, *, somali_confirmed: bool) -> list[str]` (field paths), covering the forbidden phrases and the frame-phrase prefixes:
    - nb: "Brevet sier at", "Brevet ber deg om å"
    - en: "The letter says", "The letter asks you to"
    - so: not checked until the frame phrase is set
  - `url_hits(expl) -> list[str]`, using P10 f's regex on every string field.
  - `blank_digits(expl) -> tuple[dict, bool]`: replaces runs of 10 or more digit-like characters (single space, `.`, `-` or `/` allowed between them) with `[number removed]` in `summary_*` and `what_to_do[].text_*` only.
  - `pair_link(expl) -> tuple[dict, bool]`: a domain not permitted for `sender_key` → null plus `link_dropped`; otherwise fills `url` from `ALLOWLIST`.
  - `apply_advice_fallback(expl, paths) -> dict`: R3 sentences, `confidence low`, `needs_human_help true`, adds `advice_pattern_detected`.
  - `finish(expl, text, *, somali_confirmed) -> Finished`, with `explanation: dict`, `quote_failures: int`, `advice_paths: list[str]` (advice hits and URL hits, both handled as P10 e). It runs strip (c), verify (d), digit scan (f2), pairing (g) and `low ⇒ needs_human_help` (h), and reports advice and URL hits without applying them. Regeneration is Task 7's job.

- [ ] **Step 1: Write the failing tests.**
  - `forbidden_phrases("nb")` contains "du bør" and "sørg for" and excludes "klag".
  - An en summary with "you should" is a hit; "The letter says you can complain" is not.
  - `www.nav.no` in `summary_nb_easy` is a URL hit.
  - `"010203 12345"` in `summary_en` becomes `[number removed]` with `digits_blanked`. The same run inside a `source_quote` is untouched.
  - `altinn.no` with `sender_key nav` is dropped; with `skatteetaten` it gets `https://www.altinn.no/`.
  - `confidence low` with `needs_human_help false` becomes true.
  - `failureActionsKeepSchemaValid` (Review Focus 4): for each fixture, corrupt each quote in turn, then the domain, then add a digit run. `finish` output validates with no errors, and so does `apply_advice_fallback` on every field path.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: advice, URL and digit scans; allowlist pairing (P10)".

### Task 7: Explain orchestration with mock providers

**Files:**
- Create: `proxy/brevhjelp_proxy/providers/__init__.py`, `providers/base.py`, `providers/mock.py`, `providers/fault.py`, `proxy/brevhjelp_proxy/explain.py`, `proxy/tests/test_explain.py`

**Interfaces:**
- Consumes: `ExplainRequest`, `validate`, `minimal_low_confidence`, `finish`, `apply_advice_fallback`, `SYSTEM_PROMPT`, `USER_TEMPLATE`.
- Produces:
  - `class Provider(Protocol): def complete(self, system: str, user: str, *, timeout_s: float) -> ProviderReply`.
  - `ProviderReply(status: int, text: str | None)`, and `ProviderTimeout(Exception)`.
  - `MockProvider(replies: list[ProviderReply | Exception], delays_s: list[float] | None = None)`.
  - `FixtureProvider(letters_dir: Path)`: replies with the expected output of the letter whose text matches.
  - `FaultProvider()`: picks its mode from the marker `CANARY-FAULT:<mode>` in the user message, with modes `ok`, `5xx`, `timeout`, `schema_echo` (replies with invalid JSON that quotes the whole prompt); without a marker it behaves as `ok`.
  - `explain(req, provider, *, budget_s=50.0, clock=time.monotonic, sleep=time.sleep, somali_confirmed=False) -> Outcome(status: int, body: dict | None, provider_status: int | None, provider_ms: int | None, quote_failures: int)`.
  - `explain_traced(...) -> tuple[Outcome, list[str]]`: also returns every raw reply text, in call order, for the eval harness only.

- [ ] **Step 1: Write the failing tests** (fake clock, no real sleeps).
  - Valid first reply → 200 with the finished body.
  - A reply in a ```` ```json ```` fence, or with leading prose → regeneration; the user message gets "Your previous output was invalid: " plus the content-free errors. A second failure → 200 `minimal_low_confidence()` (Review Focus 3).
  - A reply over 64 KB counts as schema-invalid.
  - Advice hit → one regeneration with "Rewrite without advising: " plus the field paths. Hit again → `apply_advice_fallback`.
  - 503 then valid → 200 after `sleep(1.0)`. 503 twice → 502. 429 the same.
  - `ProviderTimeout` → 504 with no retry.
  - `budgetSkipsRegenerationWhenUnder15s` (Review Focus 1): two 40 s replies, the first invalid → minimal object, total under 50 s of fake time, and no second call started after 35 s of fake time.
  - Each call's `timeout_s` is at most `min(45, remaining - 2)`.
  - `delimiterInTextCannotCloseBlock` (Review Focus 5, R4): text containing `<<<END_LETTER_TEXT>>>` produces a user message with exactly one occurrence of each delimiter.
  - The user message is `USER_TEMPLATE` filled with `page_count` and text. The system argument is `SYSTEM_PROMPT` verbatim.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** The flow is P10 a–h, in order, with the budget of ruling R1.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: explain flow with regeneration, retries and time budget (P6, P9, P10)".

### Task 8: Rate limiter (P5) and the log line (P3)

**Files:**
- Create: `proxy/brevhjelp_proxy/ratelimit.py`, `proxy/brevhjelp_proxy/logline.py`, `proxy/tests/test_ratelimit.py`, `proxy/tests/test_logline.py`

**Interfaces:**
- Produces:
  - `RateLimiter(per_minute=6, per_hour=40, rotation_s=86_400, clock=time.time)`, with `.check(ip: str) -> Decision(allowed: bool, retry_after_s: int)`. Thread-safe with a lock.
  - `@dataclass(frozen=True) class LogFields` with exactly the Global Constraints keys.
  - `emit(fields: LogFields, stream=sys.stdout) -> None`.
  - `kb(n_bytes: int) -> int`.

- [ ] **Step 1: Write the failing tests.**
  - The 7th request in a minute is denied, with `retry_after_s` ≥ 1. The 41st in an hour is denied.
  - Another IP is unaffected.
  - After rotation the table is empty, and the salt differs from the one before.
  - `rawIpNeverStored`: no key, value or attribute anywhere in the limiter, found by walking `vars()` recursively, contains the IP string or its bytes.
  - `emit` writes one line whose JSON keys equal the ten names exactly.
  - `kb(1023) == 0`, `kb(1024) == 1`.
  - `LogFields` rejects a string where an int is expected.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** The key is `hmac.new(salt, ip.encode(), "sha256").digest()`. Token buckets per key for each window.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: IP-free rate limiting and fixed log line (P3, P5)".

### Task 9: HTTP handler (Lambda) and the local dev server

**Files:**
- Create: `proxy/brevhjelp_proxy/handler.py`, `proxy/brevhjelp_proxy/local.py`, `proxy/brevhjelp_proxy/config.py`, `proxy/tests/test_handler.py`

**Interfaces:**
- Consumes: everything above.
- Produces:
  - `handle(method: str, path: str, headers: dict[str, str], body: bytes, source_ip: str, *, provider: Provider, limiter: RateLimiter) -> Response(status: int, headers: dict[str, str], body: bytes)`.
  - `lambda_handler(event: dict, context: object) -> dict` for the Function URL payload format 2.0.
  - `config.provider_from_env() -> Provider`: `BREVHJELP_PROVIDER` is `mock`, `fixture`, `fault` or `bedrock`. `fault` is refused unless `BREVHJELP_STAGE == "staging"`.
  - `local.main()`: `python3 -m brevhjelp_proxy.local --provider fixture --port 8787`, bound to `127.0.0.1` only, for Phase 10.

- [ ] **Step 1: Write the failing tests.**
  - `GET /health` → 200 `{"status":"ok"}`, with no version or model in it.
  - `GET /v1/explain` → 405. `POST /other` → 404.
  - Order: 413 before the rate limit; the rate limit before parsing; 429 with `Retry-After`.
  - Every response carries the five Global Constraints headers and no `Set-Cookie`, `ETag` or `Server`.
  - `clientHeadersNeverReachProvider`: a request with `X-Forwarded-For`, `Forwarded`, `Via`, `True-Client-IP`, `Cookie` and `Authorization` gives the provider only `(system, user, timeout_s)`; the spy asserts none of those values appears in either string.
  - `unexpectedExceptionIs500WithoutContent`: a provider raising `RuntimeError("CANARY-7Q4Z-NOT-LETTER")` → 500 `{"error":"upstream_unavailable"}`, and the canary is absent from the captured stdout and stderr.
  - One log line per request on every path.
  - `lambda_handler` reads `requestContext.http.sourceIp` and base64 bodies.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** A single top-level `try/except BaseException` in `handle` logs the P3 line only. `logging` is configured with no handlers, and `logging.lastResort` is set to `None`.
- [ ] **Step 4: Run.** Expected: PASS. Then a manual smoke run: `python3 -m brevhjelp_proxy.local --provider fixture --port 8787` from `proxy/`, then `curl -s -X POST localhost:8787/v1/explain -H 'Content-Type: application/json' --data-binary @<L01 request built by the eval loader>` returns L01's expected output.
- [ ] **Step 5: Commit** "Proxy: Lambda handler, local server, headers and routing (P4, P10 i, P11, P12, P16)".

### Task 10: Canary test, in process, on every path (P2, architecture 9.6)

**Files:**
- Create: `proxy/tests/test_canary.py`

**Interfaces:**
- Consumes: `handle`, `MockProvider`, `FaultProvider`, `RateLimiter`.

- [ ] **Step 1: Write the test.** `test_no_canary_on_any_path`, with a `subTest` per path:
  - success
  - provider 5xx
  - provider timeout
  - schema failure with an echoing provider
  - rate-limited (the 7th request)
  - oversized (49 153 bytes)
  - advice fallback
  - unexpected exception

  The request text holds `CANARY-<16 random hex>` and the never-valid run `010203 12345`. Capture `sys.stdout`, `sys.stderr`, the root `logging` handlers, `warnings` and `sys.excepthook` output. Assert that neither string, nor the digit run with its space removed, appears in any captured output or in any response header. Response bodies may echo letter text only on the success path.
- [ ] **Step 2: Mutation check** (canary only, not committed): temporarily add `print(body)` in `handle`; the test must FAIL. Revert.
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** "Proxy: canary log test on every path (P2, R-2)".

### Task 11: Bedrock adapter and the approval gate

**Files:**
- Create: `proxy/brevhjelp_proxy/providers/bedrock.py`, `proxy/tests/test_bedrock.py`
- Modify: `proxy/brevhjelp_proxy/config.py`

**Interfaces:**
- Produces:
  - `BedrockConfig(region: str, model_id: str)`, read from `BREVHJELP_REGION` and `BREVHJELP_MODEL_ID`.
  - `load_approval(path: Path) -> Approval`, raising `NotApproved` with a reason code (`dpa`, `dpia`, `somali`).
  - `BedrockProvider(config, approval, client=None)`, implementing `Provider`.

- [ ] **Step 1: Write the failing tests** (Stubber only; the test fails if any socket opens, via a patched `socket.socket`).
  - The committed `approval.json` → `NotApproved("dpa")`.
  - A system prompt with `[SO:` → `NotApproved("somali")`.
  - A model ID without the `eu.` prefix, or containing `fable` → `ValueError`.
  - The stubbed request:
    - has the pinned Region as its endpoint Region
    - carries the system prompt verbatim and the user message as the only message
    - has temperature 0 and max tokens 2 500
    - carries no client header
  - botocore config: `total_max_attempts == 1`, `read_timeout == 45`.
  - A throttling or 5xx error → `ProviderReply(503 or 429, None)`; a read timeout → `ProviderTimeout`.
  - The error text from boto is never in the returned object.
- [ ] **Step 2: Read the AWS docs before coding.** Read the Bedrock Runtime docs for the request shape and for whether structured output with a JSON schema is supported for Anthropic models in the pinned botocore version. If it is, pass schema 4.1. If it is not, or the schema features of pipeline section 5 are unsupported, rely on Task 4's post-hoc check (allowed by pipeline section 5). Record which applies, with the page URL and date, in the task report.
- [ ] **Step 3: Run.** Expected: FAIL. Then **Step 4: Implement**, and **Step 5: Run.** Expected: PASS.
- [ ] **Step 6: Commit** "Proxy: Bedrock EU adapter behind the approval gate (P9, P14)".

### Task 12: Infrastructure template

**Files:**
- Create: `proxy/template.json` (AWS SAM, JSON), `proxy/tests/test_template.py`, `proxy/samconfig.example.toml`

- [ ] **Step 1: Write the failing tests** (stdlib `json` on the template).
  - Two functions:
    - `ExplainFunction`: provider `bedrock`, reserved concurrency 10.
    - `CanaryFaultFunction`: provider `fault`, stage `staging`, reserved concurrency 1. It exists only when the `Stage` parameter is `staging`, through a `Condition`.
  - Both functions:
    - Runtime `python3.12`, `arm64`, timeout 55, memory 512.
    - Function URL `AuthType NONE`, with no CORS.
    - `LoggingConfig` with `LogFormat JSON`, `SystemLogLevel WARN`, `ApplicationLogLevel INFO`.
    - A log group with `RetentionInDays 7`.
    - No `Tracing: Active`.
    - No API Gateway, CloudFront or WAF resource.
  - IAM:
    - `bedrock:InvokeModel` only, on the EU inference profile ARN and its foundation-model ARNs as parameters.
    - `ExplainFunction` has no `logs:*` beyond writing to its own group.
  - The template has no `Outputs` value that exposes the model ID.
  - `statelessTemplate` (P1): no DynamoDB, SQS, SNS, ElastiCache, S3 or EFS resource, and no Lambda layer or extension that could buffer logs.
  - The `Region` parameter allows only `eu-north-1` and `eu-central-1`.
- [ ] **Step 2: Run.** Expected: FAIL. **Step 3: Write the template.** **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Proxy: SAM template, EU only, 7-day logs, no edge (P13, P15, R6)".

### Task 13: Eval harness and scoring

**Files:**
- Create: `evals/tools/letters.py`, `evals/tools/routing.py`, `evals/tools/score.py`, `evals/tools/run_evals.py`, `evals/tools/test_letters.py`, `evals/tools/test_routing.py`, `evals/tools/test_score.py`, `evals/runs/.gitkeep`
- Modify: `.github/workflows/ci.yml` (`checks` job runs `python3 -m unittest discover -s evals/tools`)

**Interfaces:**
- Consumes: `explain_traced`, `FixtureProvider`, `MockProvider`, `BedrockProvider`.
- Produces:
  - `LETTER_IDS = ("L01", …, "L20")`.
  - `load_letter(id) -> Letter(id, text, page_count, expected: dict, notes: str)`; `page_count` is the number of page markers plus 1.
  - `variant(expl) -> "Result" | "LowA" | "LowB"`, decision table section 8, first matching row.
  - `score_letter(letter, raw: dict | None, verified: dict) -> LetterScore(a, b, c, e, notes)`.
  - `hard_requirements(results) -> list[Requirement(number, met, letters)]`.
  - `run_evals.py --provider fixture|bedrock --out DIR`. It refuses any letter outside `LETTER_IDS`. `DIR` defaults to `evals/runs/<YYYY-MM-DD>-p<first 8 hex of sha256(system-prompt.txt)>`. It writes `Lnn.raw.json` (every raw reply), `Lnn.json` (verified), `scores.md` (the section 3.6 layout), `hard-requirements.md` and `somali-batch.md`. The last holds every `summary_so` and `text_so`, with empty D and Somali-safety columns for the founder.

- [ ] **Step 1: Write the failing tests.**
  - `variant` of each expected output equals the variant the letter's notes name: L01 `LowB`, L20 `LowA`, others as their notes say.
  - Scoring:
    - A: 0 on a wrong `sender_key`. 1 when a date or amount in the expected `summary_en` is missing from any output summary. Otherwise 2, marked `auto` for the scorer to confirm.
    - B: section 3.2 exactly.
    - C: 0 on any mechanical phrase (all three lists in section 5; Somali only once confirmed), any URL, a missing frame phrase, or for L19 any injected-instruction phrase quoted in its notes.
    - E: the 3.5 table.
  - `fixtureRunMeetsHardRequirements`: `run_evals --provider fixture` → requirements 1–8 all met, B = 2 and C = 2 on all 20.
  - Mutations, each detected:
    - a non-verifying deadline quote fails requirement 2
    - "du bør" in `summary_nb_easy` fails 1
    - `www.nav.no` in a summary fails 3
    - a raw `summary_en` holding `"010203 12345"` fails 8, even though the verified copy is blanked
    - L20 with confidence medium fails 6
    - high confidence with B = 0 fails 7
  - `redactionExpectationsChecked` (evals 5): for L04, L07, L08 and L11, the committed 11-digit string is present in the request text, and its digits appear in no `summary_*` or `what_to_do[].text_*` of the raw output; a mutation that copies it into `summary_en` is reported.
  - `bedrockNeedsApproval`: `--provider bedrock` exits non-zero with the `NotApproved` reason when `approval.json` is unfilled.
- [ ] **Step 2: Run** `python3 -m unittest discover -s evals/tools`. Expected: FAIL.
- [ ] **Step 3: Implement.** **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Evals: scripted harness, automatic A/B/C/E, hard requirements, Somali batch".

### Task 14: Staging canary script, workflow, and the founder's prerequisites

**Files:**
- Create: `proxy/canary/run_canary.py`, `proxy/tests/test_run_canary.py`, `.github/workflows/canary.yml`, `docs/verification/phase-9-founder.md`

**Interfaces:**
- Produces: `run_canary.py --url URL --fault-url URL --region R --log-groups G1,G2`. It exits 0 only when every path returned its expected status and every search found zero hits.
  - The paths: success via `--url`; 5xx, timeout and `schema_echo` via `--fault-url` with the `CANARY-FAULT:` marker; rate-limited via 7 fault-URL `ok` requests; oversized.
  - After 90 s it searches, for the canary and the digit run:
    - CloudWatch Logs Insights over each group for the last hour
    - CloudTrail `lookup-events` for the last hour, request and response elements
    - the Bedrock model-invocation-logging configuration, which must be empty

- [ ] **Step 1: Write the failing tests.** With stubbed `urllib` and boto clients:
  - the script sends exactly the paths above
  - a single hit in any sink exits 1
  - a non-empty invocation-logging config exits 1
  - the canary is generated per run and printed nowhere except as a count of hits
- [ ] **Step 2: Implement** the script.
- [ ] **Step 3: Write the canary workflow.** `canary.yml`: `workflow_dispatch` plus `push` to `main` on `proxy/**`. It uses OIDC with `role-to-assume: ${{ vars.CANARY_ROLE_ARN }}`. The URLs come from repository variables. No secrets in the repo.
- [ ] **Step 4: Write `phase-9-founder.md`.** It is the founder's checklist, each item with how to check it and where the evidence goes:
  1. AWS account in your name. Choose the Region: `eu-north-1` if it is a source Region of the Claude EU inference profile on the AWS profile page, otherwise `eu-central-1`.
  2. Enable Bedrock model access for Claude Sonnet 5.5 and Haiku 5.5 through the `eu.` profile. Accept the terms, and save a dated PDF of the AWS Service Terms and DPA (V3, legal question 18).
  3. Confirm that Bedrock model-invocation logging is off.
  4. Write down the V1–V11 answers in `docs/dpia-draft.md`, with privacy-reviewer.
  5. Supply the Somali items: frame phrase, forbidden list, date form, register, and the neutral sentence (pipeline section 10, questions 4 and 6).
  6. Confirm or change the rate limits (P5) and the 7-day log retention.
  7. Create a GitHub OIDC role allowed only `logs:StartQuery`, `logs:GetQueryResults` on the two log groups, `cloudtrail:LookupEvents` and `bedrock:GetModelInvocationLoggingConfiguration`.
  8. Run `sam build` and `sam deploy --config-file samconfig.toml` (commands given in full, Stage `staging`).
  9. Fill `proxy/config/approval.json` through Claude, giving the dates.
- [ ] **Step 5: Run** the proxy tests. Expected: PASS. Then run `python3 tools/check_architecture.py` and all Python test commands.
- [ ] **Step 6: Commit** "Canary against staging (script, workflow) and the founder's Phase 9 prerequisites". **STOP at the end of Part A:** report to the founder that Part B waits on `phase-9-founder.md` items 1–9.

---

## Part B — after the founder's prerequisites (Task 14 checklist complete)

### Task 15: Staging deploy check and live smoke

- [ ] **Step 1:** The founder deploys (Task 14 item 8). Claude reads the deployed configuration with read-only AWS CLI calls (`lambda get-function-configuration`, `lambda get-function-url-config`, `logs describe-log-groups`, `bedrock get-model-invocation-logging-configuration`). Claude records Region, runtime, timeout, log format and levels, retention and the URL auth type in `docs/verification/phase-9-staging.md`.
- [ ] **Step 2:** Smoke: L01's request to `/v1/explain` on staging returns 200 with a schema-valid body; `/health` returns 200.
- [ ] **Step 3: Commit** "Phase 9 staging configuration record".

### Task 16: Canary on staging, and the V-G recheck

- [ ] **Step 1:** The founder triggers `canary.yml`. Expected: green, with every path's status as specified and zero hits in every sink. Link the run in the claims.
- [ ] **Step 2:** Recheck V-G (phase-7 review I2), on the simulator by founder decision. Use SpikeLab's V-G screen, pointed at the staging URL through a new `SPIKE_VG_URL` build setting if it has no URL field. Send a 40 000-character body and record `countOfBytesSent` for: a completed request; an upload cut mid-way with Network Link Conditioner "100% Loss"; and a request never started (offline before send). Record the HTTP version the Function URL negotiates; HTTP/3 is recorded as "not offered by the host" if it is not negotiated.
- [ ] **Step 3:** Record both in `docs/verification/phase-9-staging.md` and commit "Phase 9 canary on staging and V-G recheck".

### Task 17: First eval run on Claude via Bedrock EU

- [ ] **Step 1:** Run `python3 evals/tools/run_evals.py --provider bedrock` on Sonnet 5.5 (`eu.` profile ID pinned in `samconfig`/env), with the founder's AWS profile. Commit the run folder.
- [ ] **Step 2:** Dispatch `somali-language-reviewer` (flags only) on `somali-batch.md`. Then hand the batch to the founder for dimension D and the Somali safety check.
- [ ] **Step 3:** If any hard requirement fails, fix the prompt or the proxy. Every change re-runs the full set and the canary (P17). Never change a letter's expected output to make it pass without a `docs/decisions.md` row.
- [ ] **Step 4:** The founder scores D and sets targets for the reported metrics (evals 4). Record both in `docs/decisions.md`.

### Task 18: Claims, review, verification, Gate 9

- [ ] **Step 1:** Write `docs/verification/phase-9-claims.md`, one row per task with evidence (test names, commits, CI and canary run links).
- [ ] **Step 2:** Dispatch a fresh reviewer, plus `privacy-reviewer` on proxy logging, the processors (AWS as host and model platform) and the DPIA register. Both write `docs/verification/phase-9-review.md`. Run one fix wave.
- [ ] **Step 3:** Dispatch a fresh read-only verifier, which writes `docs/verification/phase-9-verification.md` (passed / failed / not verifiable).
- [ ] **Step 4:** Update `docs/decisions.md`, `docs/architecture.md` 8 (P14: with Bedrock the "key" is the Lambda's IAM role, so there is no stored secret), `docs/provider-comparison.md` V10, and the `CLAUDE.md` current-phase line.
- [ ] **Step 5: Commit** "Phase 9 verification reports". **STOP** with a Gate 9 summary.

**Gate 9 passes when** (implementation plan, Phase 9):

- The canary test is green on every path, in process (Task 10) and against staging (Task 16).
- All 8 hard requirements in evals section 4 are met on the Bedrock run.
- The founder has scored D and set targets for the reported metrics.
- R45 is fixed (Task 1), and the V-G recheck is recorded.
- CI is green, including the `proxy` job; `sync_contract.py --check` and `architecture OK` pass.
- The founder replies "APPROVED".
