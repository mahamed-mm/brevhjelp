# Phase 8 — DocumentCore: the On-Device Pipeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the whole letter pipeline, working and tested, with no network beyond a local mock: capture → OCR → read-back → redaction → request → schema → quote guard → allowlist → routing → opt-in store, plus the Privacy Cover. The Gate 7 safe fallbacks are built in.

**Architecture:** `DocumentCore` grows from empty targets to working code. One graph change comes first: the text model and page marker move from `Recognition` into a new Vision-free target, `DocumentText`, so `Redaction` and `ExplainClient` no longer link Vision. One more new target, `DiagnosticLog`, is the only code allowed to log. Every target is built test-first. A final `PipelineTests` target runs the whole chain against a local URL stub, and proves no disk write and no content in logs.

**Tech Stack:**

- **Package:** Swift 6 (language mode 6, strict concurrency), iOS 17.0 minimum. Vision, VisionKit, Accelerate, SwiftUI and UIKit only where the graph allows.
- **Testing:** Swift Testing. `URLProtocol` stubs for the network. `OSLogStore` for the log test.
- **Tooling:** Python 3 standard library only.

**Spec:**

- `docs/implementation-plan.md` (Phase 8, including the Gate 7 carry-overs)
- `docs/architecture.md` (2.1–2.2, 3.1–3.8, 4.2–4.5, 5, 9.1–9.7)
- `docs/ai-pipeline.md` (2, 3.2, 6, 7, 8)
- `evals/README.md` (6)
- `docs/verification/phase-7-review.md` (items deferred to Phase 8)
- `docs/decisions.md` (Gate 7 rows; founder answers of 2026-12-21)

## Global Constraints

- **iOS deployment target:** `17.0`. iPhone only. Swift language mode 6 with strict concurrency in every target, tests included.
- **Dependencies:** none, in any target. Apple frameworks only.
- **Dependency graph** (after Task 1, enforced by `tools/check_architecture.py`):
  - `Capture → []`, `DocumentText → []`, `Recognition → [Capture, DocumentText]`, `Redaction → [DocumentText]`, `Schema → []`, `DiagnosticLog → []`
  - `ExplainClient → [Redaction, Schema, DiagnosticLog]`, `SecureStore → [DiagnosticLog]`, `PrivacyUI → [Redaction]`
  - `LetterSchema → [Schema, Redaction]`, `LetterReview → [DocumentText]`
  - The transitive closure of `ExplainClient`, `Redaction`, `LetterSchema` and `SecureStore` contains neither `Capture` nor `Recognition`, so none of them links Vision or VisionKit.
- **Logging:** only `DocumentCore/Sources/DiagnosticLog/Log.swift` may call `Logger`. It accepts `StaticString` messages and `Int` values only. No other code logs (Gate 7, V-L fallback).
- **Data:** no real personal data, names, letters or ID numbers anywhere. Committed ID-like strings use only the three never-valid prefixes `010203 123`, `450607 101`, `311299 124`. Valid numbers are generated at test time, kept in memory, and never printed, logged, interpolated into a failure message, or written to disk.
- **Fixed strings:** page marker `— Page n —` (U+2014, space, `Page`, space, decimal n ≥ 1, space, U+2014). Redaction token `[ID number removed]`.
- **Request:** body exactly `{"schema_version": "1.0", "text": <redacted text>, "page_count": <1–10>}`. Headers exactly `Content-Type: application/json; charset=utf-8`, `Accept: application/json`, `Accept-Language: *`, `User-Agent: Brevhjelp/1`. Nothing else.
- **Founder decisions, 2026-12-21:**
  - Redaction recall target: 30 of 30 in mode V, plus mode I and every negative control as written in `evals/README.md` 6.4. Any miss fails the build.
  - The label rule (pipeline 2.4) is confirmed, no longer a working assumption.
  - Quote normalisation removes soft hyphens and zero-width characters **before** collapsing whitespace (pipeline 7.1 steps 2 and 3 swapped).
- **Required by the specs, settled in this plan:** a normalised quote that contains the normalised token `[id number removed]` fails the 7.2 check (architecture 3.7 and 9.3, privacy review Phase 4 answer 2).
- **Gate 7 fallbacks (`docs/decisions.md`):**
  - V-B: scratch folders are purged at launch and on Delete all data.
  - V-F: SwiftUI cover plus a UIKit overlay window plus `ignoreSnapshotOnNextApplicationLaunch`.
  - V-G: no offline class; every send failure is a service failure.
  - V-L: facade-only logging.
- **Types that hold letter content** (`CapturedPage`, `RecognizedDocument`, `RedactedText`, `RedactionReport`, `ExplainRequest`) are not `Codable`. Their `description` and `debugDescription` give counts only.
- **Errors** are enums without associated strings (architecture L2). Never log or surface `localizedDescription`.
- **Somali:** the package contains no user-facing copy in any language.
- **Git:** Claude commits after each task. The founder pushes. Work happens on branch `phase-8`.

## Review Focus

1. **A number touching a page marker.** An ID number as the last token of page 1 or the first of page 2 is caught, and a candidate never spans `— Page 2 —`. Pinned in Task 6 by `numberAtPageEdgesCaught` and `candidateNeverCrossesMarker`.
2. **A quote that quotes the token.** The model may echo `[ID number removed]`. Such a quote must fail, while the same sentence without the token passes. Pinned in Task 9 by vector `quote-contains-token`.
3. **NFD text from OCR.** The OCR variant `ö` (allowed for `ø` in labels) arriving as `o` + U+0308 must still match the label, and `å` arriving as `a` + U+030A must still verify quotes. The joiner NFC-normalises. Pinned in Task 2 by `joinedTextIsNFC` and in Task 6 by `labelMatchesAfterNFC`.
4. **A month-end anchored deadline.** "innen 1 måned" from `31.01.2027` must give `2027-02-28`, not March. Pinned in Task 10 by `monthPeriodClampsToLastDay`.
5. **Over-long input.** Eleven dense pages must keep whole first pages within 10 pages and 40 000 characters, and report the truncation. A single page over the cap is cut at 40 000 characters. Pinned in Task 2 by `hardCapKeepsWholeFirstPages` and `singleHugePageIsCut`.

---

## File Structure

```
DocumentCore/Package.swift                                  # Task 1 (graph), Task 8 (Vectors resource), Task 17 (PipelineTests)
DocumentCore/Sources/DocumentText/PageMarker.swift          # moved from Recognition (Task 1), precondition (Task 2)
DocumentCore/Sources/DocumentText/RecognizedDocument.swift  # Task 2: TextLine, RecognizedPage, RecognizedDocument
DocumentCore/Sources/DocumentText/Readability.swift         # Task 2: "too little text" (pipeline 3.2)
DocumentCore/Sources/DocumentText/PageLimits.swift          # Task 2: soft cap 6, hard cap 10, 40 000 characters
DocumentCore/Sources/DiagnosticLog/Log.swift                # Task 3: the only logging code
DocumentCore/Sources/Redaction/NorwegianIDChecksum.swift    # Task 4
DocumentCore/Sources/Redaction/CandidateScanner.swift       # Task 5
DocumentCore/Sources/Redaction/NorwegianIDRule.swift        # Task 6: label rule + rule
DocumentCore/Sources/Redaction/RedactionEngine.swift        # Task 6: engine, RedactionRule, RedactionReport
DocumentCore/Sources/Schema/ValidatedPayload.swift          # Task 7
DocumentCore/Sources/LetterSchema/LetterExplanation+Validated.swift  # Task 7
DocumentCore/Sources/LetterSchema/QuoteNormaliser.swift     # Task 9
DocumentCore/Sources/LetterSchema/QuoteCheck.swift          # Task 9
DocumentCore/Sources/LetterSchema/NorwegianDates.swift      # Task 10
DocumentCore/Sources/LetterSchema/QuoteGuard.swift          # Task 10
DocumentCore/Sources/LetterSchema/Allowlist.swift           # Task 11
DocumentCore/Sources/LetterSchema/ResultRouting.swift       # Task 11: ExplainOutcome, ResultVariant
DocumentCore/Sources/Capture/                                # Task 12: CapturedPage, QualityCheck, DocumentCameraView
DocumentCore/Sources/Recognition/TextRecognizer.swift       # Task 12
DocumentCore/Sources/LetterReview/LetterReader.swift        # Task 13
DocumentCore/Sources/SecureStore/                            # Task 14: RecordStore, ContainerPurge
DocumentCore/Sources/PrivacyUI/                              # Task 15: PrivacyCover, PrivacyCoverController, RedactionChipText, SensitiveText
DocumentCore/Sources/ExplainClient/                          # Task 16: ExplainRequest, DocumentMeta, ExplainClient
DocumentCore/Tests/<Target>Tests/                            # one test target per target
DocumentCore/Tests/PipelineTests/                            # Task 17: end-to-end, no disk write, no content in logs
evals/quote-normalisation-vectors.json, evals/quote-match-vectors.json, evals/tools/normalise.py   # Task 8
tools/check_architecture.py, tools/sync_fixtures.py         # Tasks 1, 8, 17
docs/verification/phase-8-device.md                         # Task 18: Gate 8 device checklist
```

---

### Task 1: Graph change — `DocumentText` and `DiagnosticLog`

The Phase 7 review (M2) found that `ExplainClient → Redaction → Recognition` lets `ExplainClient` link Vision once `Recognition` uses it. Implementation plan line 91 and architecture 12 require that it links neither Vision nor VisionKit. The text model moves into a Vision-free target.

**Files:**
- Modify: `DocumentCore/Package.swift` (edges as in Global Constraints)
- Move with `git mv`: `Sources/Recognition/PageMarker.swift` → `Sources/DocumentText/PageMarker.swift`; `Tests/RecognitionTests/PageMarkerTests.swift` → `Tests/DocumentTextTests/PageMarkerTests.swift`
- Create: `Sources/DocumentText/DocumentText.swift`, `Sources/DiagnosticLog/DiagnosticLog.swift` (placeholders with `public enum <Target>Module`), smoke tests for both
- Modify: `tools/check_architecture.py`, `tools/tests/test_check_architecture.py`
- Modify: `docs/architecture.md` 2.1 diagram and 2.2 table (two rows added, `Redaction`/`LetterReview`/`Recognition` "depends on" updated), `docs/decisions.md`

**Interfaces:**
- Produces: modules `DocumentText` (owns `PageMarker`) and `DiagnosticLog`. `Recognition` re-exports nothing; importers of `PageMarker` import `DocumentText`.

- [ ] **Step 1: Write the failing Python tests** in `tools/tests/test_check_architecture.py`:
  - `test_closure_rejects_vision_path`: a fake manifest where `Redaction → Recognition` reports `closure: ExplainClient reaches Recognition`.
  - `test_document_text_must_not_import_vision`: a file in `Sources/DocumentText` with `import Vision` is reported.
  - `test_schema_only_foundation`: `import Combine` in `Sources/Schema` is reported (deferred T3 branch).
  - `test_missing_edge_reported` and `test_unknown_target_reported` (deferred T3 branches).
  - `test_comment_marker_inside_string_is_code`: the line `let u = "http://x"; print(u)` is reported as `log:` (strip_comment must not cut at `//` inside a string literal; deferred T3).
  - `test_log_facade_file_exempt`: `Logger(` in `DocumentCore/Sources/DiagnosticLog/Log.swift` is not reported, the same line in any other file is.
- [ ] **Step 2: Run** `python3 -m unittest discover -s tools/tests`. Expected: the seven new tests FAIL.
- [ ] **Step 3: Implement** in `tools/check_architecture.py`:
  - `EXPECTED_EDGES` per Global Constraints.
  - `FORBIDDEN_IMPORTS`: add `DocumentText: {Vision, VisionKit, UIKit, Network}`, `DiagnosticLog: {Vision, VisionKit, UIKit, Network}`. Add `Vision`, `VisionKit` to `Redaction`, `LetterSchema` and `LetterReview`. Add `DocumentText` to `ExplainClient` and `SecureStore`, so neither can name a `RecognizedDocument`.
  - `NO_VISION_CLOSURE = {"ExplainClient", "Redaction", "LetterSchema", "SecureStore"}`, with a `check_closure(manifest)` that walks dependencies transitively and reports any of `Capture`, `Recognition`.
  - `LOG_EXEMPT = {"DocumentCore/Sources/DiagnosticLog/Log.swift"}`.
  - `strip_comment` ignores `//` inside a double-quoted string literal on the same line.
- [ ] **Step 4: Implement** the `Package.swift` edges and the file moves. Update the import in the moved test.
- [ ] **Step 5: Run** the tools tests, `python3 tools/check_architecture.py`, and the package tests (`cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination "$(../tools/sim-destination.sh)"`). Expected: all OK, `architecture OK`, `** TEST SUCCEEDED **`.
- [ ] **Step 6: Commit** "Phase 8: DocumentText and DiagnosticLog targets; closure check". Include a `docs/decisions.md` row: "Text model and page marker live in Vision-free `DocumentText`; `ExplainClient`'s closure excludes Vision by construction (review M2)".

### Task 2: `DocumentText` — text model, joiner, readability, page limits

**Files:**
- Create: `Sources/DocumentText/RecognizedDocument.swift`, `Readability.swift`, `PageLimits.swift`
- Modify: `Sources/DocumentText/PageMarker.swift` (precondition)
- Test: `Tests/DocumentTextTests/RecognizedDocumentTests.swift`, `ReadabilityTests.swift`, `PageLimitsTests.swift`

**Interfaces:**
- Produces:
  - `public struct TextLine: Sendable, Equatable { public let string: String; public let boundingBox: CGRect; public let confidence: Float; public init(string:boundingBox:confidence:) }`
  - `public struct RecognizedPage: Sendable, Equatable { public let number: Int; public let lines: [TextLine]; public init(number:lines:); public var text: String }`. `text` is the lines joined with `"\n"`.
  - `public struct RecognizedDocument: Sendable, Equatable { public init(pages: [RecognizedPage]); public let pages: [RecognizedPage]; public var pageCount: Int; public var joinedText: String }`. Not `Codable`. `description` gives `RecognizedDocument(pages: N, characters: M)`.
  - `public enum Readability { public static func isTooLittleText(_ text: String) -> Bool }`
  - `public enum PageLimits { public static let softCap = 6; public static let hardCap = 10; public static let maxCharacters = 40_000; public static func exceedsSoftCap(_ document: RecognizedDocument) -> Bool; public static func apply(_ document: RecognizedDocument) -> (document: RecognizedDocument, truncated: Bool) }`

- [ ] **Step 1: Write the failing tests:**
  - `joinedTextFormat`: pages "A" and "B" join to `"A\n— Page 2 —\nB"`. There is no marker before page 1. **Ruling:** the specs show markers between pages but not the surrounding line breaks. One `\n` on each side is chosen and recorded in `docs/decisions.md`.
  - `joinedTextIsNFC`: a page holding `"a\u{030A}"` gives `joinedText` containing `"\u{00E5}"`, and no U+030A.
  - `pagesMustBeNumberedFromOne`: `RecognizedDocument(pages:)` with numbers `[1, 3]` traps. Test it with `#expect(processExitsWith: .failure)`, or replace the precondition with a throwing init if exit tests are unavailable on the iOS simulator. Record which.
  - `literalRejectsZero`: `PageMarker.literal(page: 0)` traps (deferred T4).
  - `descriptionHasCountsOnly`: `"\(doc)"` contains neither page text nor any line string.
  - `tooLittleText`: true for 79 letter-or-digit characters; true for 11 tokens of 2+ letters; true when 36% of tokens have no vowel (`aeiouyæøå`, case-insensitive) and no digit; false for the L01 body.
  - `softCap`: 7 pages → `exceedsSoftCap` is true; 6 → false.
  - `hardCapKeepsWholeFirstPages`: 11 pages of 3 900 characters each give 10 pages, `truncated == true`, and `joinedText.count <= 40_000`. Pages are dropped whole from the end until both limits hold.
  - `singleHugePageIsCut`: one page of 41 000 characters gives 40 000 characters, `truncated == true`.
- [ ] **Step 2: Run** the package tests. Expected: the new tests FAIL.
- [ ] **Step 3: Implement.** NFC via `precomposedStringWithCanonicalMapping`. Token = a maximal run of non-whitespace. Thresholds are exactly pipeline 3.2: fewer than 80 letter-or-digit characters, or fewer than 12 tokens of 2+ letters, or more than 35 percent of tokens with no vowel and no digit.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: DocumentText model, joiner, readability and page limits".

### Task 3: `DiagnosticLog` — the logging facade

**Files:** Create `Sources/DiagnosticLog/Log.swift`. Test: `Tests/DiagnosticLogTests/LogTests.swift`.

**Interfaces:**
- Produces: `public struct Log: Sendable { public init(category: StaticString); public func event(_ message: StaticString, _ values: Int...); public func failure(_ message: StaticString, _ values: Int...) }`. The subsystem is the fixed `"DocumentCore"`. Messages and integers are logged with `privacy: .public`; nothing else can be passed.

- [ ] **Step 1: Write the failing test** `eventReachesOSLogStore`. It logs `event("decode failed", 3)` under category `"test"`, reads `OSLogStore(scope: .currentProcessIdentifier)` entries since the test started, and expects one entry whose composed message contains `decode failed` and `3`.
- [ ] **Step 2: Run.** Expected: FAIL (no `Log`).
- [ ] **Step 3: Implement** with `os.Logger`. `event` maps to `.info` and `failure` to `.error`. Values are joined with a space.
- [ ] **Step 4: Run.** Expected: PASS. Also run `python3 tools/check_architecture.py`. Expected: `architecture OK` (the file is exempt).
- [ ] **Step 5: Commit** "Phase 8: DiagnosticLog facade (V-L fallback)".

### Task 4: `Redaction` — mod-11 checksum and generated test numbers

**Files:**
- Create: `Sources/Redaction/NorwegianIDChecksum.swift`
- Create: `Tests/RedactionTests/GeneratedIDNumbers.swift` (test-only helper)
- Test: `Tests/RedactionTests/ChecksumTests.swift`

**Interfaces:**
- Produces (internal): `enum NorwegianIDChecksum { static func isValid(_ digits: [Int]) -> Bool }` (11 digits) and `static func checkDigits(_ first9: [Int]) -> (Int, Int)?` (nil when either computes to 10).
- Produces (tests): `enum GeneratedIDNumbers { enum Kind { case fodselsnummer, dNumber, hNumber }; static func make(_ kind: Kind, using rng: inout some RandomNumberGenerator) -> [Int] }`. It draws a random date and individual number and computes the check digits with `checkDigits`, redrawing when nil. For D-numbers 40 is added to the day, for H-numbers 40 to the month. The helper never converts its output to `String` outside the substitution in Task 6.

- [ ] **Step 1: Write the failing tests:**
  - `workedExampleIsInvalid`: `01020312345` is invalid; `checkDigits([0,1,0,2,0,3,1,2,3])` is nil (k1 = 10).
  - `committedPrefixesNeverValid`: for each prefix `010203123`, `450607101`, `311299124` and every two-digit suffix 00–99, `isValid` is false.
  - `generatedNumbersValidate`: 1 000 generated numbers of each kind are valid.
  - `k1ElevenMapsToZero`: a prefix whose r1 is 0 gets k1 = 0. Find one by search in the test, with no literal valid number.
  - `noRangeCheck`: a generated D-number (day 41–71) and H-number (month 41–52) are valid.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** with the weight vectors of pipeline 2.3 exactly: `w1 = [3,7,6,1,8,9,4,5,2]` and `w2 = [5,4,3,2,7,6,5,4,3,2]`. 11 maps to 0, and 10 is invalid.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: mod-11 checksum and generated test numbers".

### Task 5: `Redaction` — candidate scanner

**Files:** Create `Sources/Redaction/CandidateScanner.swift`. Test: `Tests/RedactionTests/CandidateScannerTests.swift`.

**Interfaces:**
- Produces (internal):
  - `struct Candidate: Equatable { let range: Range<String.Index>; let digits: [Int]; let trueDigitCount: Int }`
  - `enum CandidateScanner { static func candidates(in text: String, digitCounts: ClosedRange<Int>) -> [Candidate] }`. `digitCounts` is `11...11` for the checksum path and `10...12` for the label rule.

- [ ] **Step 1: Write the failing tests.** Every printed form in pipeline 2.2 yields exactly one 11-digit candidate whose range covers digits and internal separators only:
  - `01020312345`, `010203 12345`, `010203-12345`, `010203.12345`, `01 02 03 12345`
  - `"010203\n   12345"`, `O1O2O3 12345`, `0l0203 1234S`

  Then these tests:
  - `separatorsAllowed`: NBSP, narrow NBSP, tab, `–`, `/` and `:` each work as the single separator.
  - `twoNonWhitespaceSeparatorsRejected`: `01..0203 12345` yields none. `01.02.03.12345` yields one.
  - `sevenSeparatorsRejected`: `0 1 0 2 0 3 1 2 3 4 5` (10 spaces) yields none. `01 02 03 12 34 5` (5) yields one.
  - `confusablesNeedEightTrueDigits`: `SOSIALHJELP` yields none. `O1O2O3 12345` (8 true digits) yields one. `OlOZO3 12345` (7) yields none.
  - `dOnlyInsideDigits`: `D10203 12345` yields none (D at a word start). `0102D3 12345` yields one.
  - `twelveDigitRunIsNotTwoCandidates`: `010203123456` yields none at `11...11` and one at `10...12`.
  - `candidateNeverCrossesMarker`: `"010203\n— Page 2 —\n12345"` yields none.
  - `boundariesNotDigitLike`: `X01020312345Y` yields one. `701020312345` yields none at `11...11`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** a single left-to-right scan over `Character`s:
  - **Digit-like characters:** the mapping table of pipeline 2.2. A confusable counts only when the finished run has at least `digitCount − 3` true digits (8 of 11, per spec).
  - **Separators:** the 2.2 set, plus a line break optionally followed by leading whitespace. At most 6 separator characters per candidate, never two non-whitespace separators in a row, never a page marker.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: OCR-tolerant candidate scanner".

### Task 6: `Redaction` — label rule, rule, engine, recall set

**Files:**
- Create: `Sources/Redaction/NorwegianIDRule.swift`, `Sources/Redaction/RedactionEngine.swift`
- Test: `Tests/RedactionTests/RecallSetTests.swift`, `NegativeControlTests.swift`, `EngineInvariantTests.swift`
- Create: `Tests/RedactionTests/MustNotCompile/RedactedTextPublicInit.swift.txt` (documentation of intent, not compiled: `RedactedText(engineOutput:)` from outside the module must not compile)

**Interfaces:**
- Consumes: `RecognizedDocument.joinedText` (Task 2), `CandidateScanner` (Task 5), `NorwegianIDChecksum` (Task 4), `RedactedText.init(engineOutput:)` (Phase 7, internal).
- Produces:
  - `public protocol RedactionRule: Sendable { func ranges(in text: String) -> [Range<String.Index>] }`
  - `public struct NorwegianIDRule: RedactionRule { public init() }`
  - `public struct RedactionReport: Sendable { public let count: Int; public let spans: [Range<String.Index>] }`: not `Codable`, and `description` gives `RedactionReport(count: N)`.
  - `public struct RedactionEngine: Sendable { public init(rules: [any RedactionRule]); public func redact(_ document: RecognizedDocument) -> (text: RedactedText, report: RedactionReport) }`. An empty rule list is the explicit "no redaction" path (architecture 2.3).

- [ ] **Step 1: Write the failing tests.**
  - `recallModeI`: all 30 strings R01–R30 of `evals/README.md` 6.2, copied verbatim into the test file. Each is checked for the mode I result in that table, the exact `[ID number removed]` replacement, the count, and the surrounding text unchanged (`Navn: Amina`, `og`, labels).
  - `recallModeV`: the same 30 strings with a generated valid number (Task 4 helper, all three kinds across the set) substituted **position by position**, keeping every separator and confusable letter. All 30 must be caught. For R24 (10 digits) the last generated digit is dropped. Failure messages name the R-number only, never the string.
  - `negativeControls`: N01–N11 from 6.3 are left byte-identical in both modes, and so is the extra case `KID-nummer: 01020312345`.
  - `labelMatchesAfterNFC`: `"Fo\u{0308}dselsnummer: 010203 12345"` (the `ö` variant, decomposed) is still caught after `RecognizedDocument` joins it, in mode I.
  - `numberAtPageEdgesCaught`: a mode V number as the last token of page 1 and the first of page 2 is caught, count 2.
  - `everyLabelInList`: each label of pipeline 2.4, with `ø` as `o`, `0` and `ö`, triggers the rule for a failing 11-digit run 1 to 40 characters after it. At 41 characters it does not, and on the line before the previous line it does not.
  - `invariants`:
    - the output contains no 11-digit-like run that validates
    - `count == spans.count`, and every span's substring is exactly the token
    - the token never appears in the input of these tests
    - redacting twice gives the same output
    - `"\(report)"` contains no digits other than the count
  - `generatedNumbersNeverCommitted`: every generated number, as an 11-digit string, appears in no file under the repository root (found from `#filePath`), excluding `.git` and build folders.
  - Recall target (founder, 2026-12-21): the suite fails on any single miss.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** `NorwegianIDRule` takes 11-digit candidates that validate, plus 10–12 digit candidates with an ID label in the window, per pipeline 2.4:
  - **Window:** the 40 characters before the run, on the same line or the previous line.
  - **Labels:** the 2.4 list, case-insensitive, `ø` matching `o`, `0` or `ö`, with an optional trailing `:`, `.` or whitespace.
  - **Word boundary:** the character before the label is start-of-text, whitespace, `(`, `/` or `.`/`,`/`;`/`!`/`?`. Never a letter, a digit or a hyphen.

  The engine merges overlapping ranges, replaces right to left, and computes token spans in the output.
- [ ] **Step 4: Run.** Expected: PASS, all 30 in both modes, all negatives.
- [ ] **Step 5: Commit** "Phase 8: NorwegianIDRule, RedactionEngine and the recall set". The recall target and label rule rows are already in `docs/decisions.md` (2026-12-21).

### Task 7: `Schema` — validated decoding

**Files:**
- Create: `Sources/Schema/ValidatedPayload.swift`, `Sources/LetterSchema/LetterExplanation+Validated.swift`
- Test: `Tests/SchemaTests/SchemaDecodingTests.swift`, `Tests/LetterSchemaTests/ValidationTests.swift`

**Interfaces:**
- Produces:
  - `public protocol ValidatedPayload: Decodable, Sendable { static var knownSchemaVersions: Set<String> { get }; var schemaVersion: String { get }; func isSemanticallyValid() -> Bool }`
  - `public enum SchemaFailure: Error, Sendable, Equatable { case tooLarge, notDecodable, unknownVersion, invalid }`
  - `public enum SchemaDecoding { public static let maxBodyBytes = 65_536; public static func decode<P: ValidatedPayload>(_ type: P.Type, from data: Data) throws(SchemaFailure) -> P }`. It uses `StrictDecoder.make()`, maps every `DecodingError` to `.notDecodable`, and never carries a message.
  - `LetterExplanation: ValidatedPayload`, with `knownSchemaVersions = ["1.0"]`. It is semantically valid unless:
    - a non-null `deadline` lacks `deadlineSourceQuote` or `deadlineBasis`, or
    - any summary, or any `what_to_do` text, contains `http://`, `https://` or `www.` (pipeline 6 rule 2).

- [ ] **Step 1: Write the failing tests:**
  - `bodyOverLimitIsTooLarge`: 65 537 bytes.
  - `garbageIsNotDecodable`.
  - `unknownEnumFailsClosed`: L01 with `letter_type` changed to `"brev"` gives `.notDecodable`.
  - `oldVersionUnknown`: L01 with `schema_version: "0.9"` gives `.unknownVersion`.
  - `deadlineWithoutQuoteInvalid`.
  - `urlInSummaryInvalid`.
  - `allTwentyFixturesDecodeValid`.
  - `failureCarriesNoText`: `"\(error)"` for each case contains no fixture text.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** Check order: size, then decode, then version, then semantic. Architecture 9.2's versioned decoder for saved history records is out of scope here; it ships with `HistoryRecord` in Phase 10.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: validated schema decoding".

### Task 8: Shared vectors — normalisation order, token rule, case-fold vectors

Python first, so the Swift tests copy settled vectors (review M13, T6).

**Files:**
- Modify: `docs/ai-pipeline.md` 7.1 (steps 2 and 3 swapped, renumbered) and 7.2 (new condition: `AND normalised(quote) does not contain "[id number removed]"`)
- Modify: `docs/architecture.md` 3.7 (order sentence)
- Modify: `evals/tools/normalise.py` (order; `check_quote` token rule), `evals/tools/test_normalise.py`
- Modify: `evals/quote-normalisation-vectors.json`, `evals/quote-match-vectors.json`
- Modify: `tools/sync_fixtures.py`, `tools/tests/test_sync_fixtures.py` (if present; else add one)
- Modify: `DocumentCore/Package.swift` (`LetterSchemaTests` resources add `.copy("Vectors")`), `docs/decisions.md`

- [ ] **Step 1: Change the vectors first** (they are the failing tests):
  - `zero-width-between-spaces-order` now expects `"a b"`, and `zero-width-after-trim-order` expects `"a"`.
  - Add `fold-capital-sharp-s`: `"ẞ"` → `"ss"`, rule 6.
  - Add `fold-final-sigma`: `"ΣΑΣ"` → `"σασ"`, rule 6.
  - Add match pair `quote-contains-token`, expected `fail`: text `"Fødselsnummer: [ID number removed]. Klagefristen er 6 uker."`, quote `"Fødselsnummer: [ID number removed]."`.
  - Add match pair `same-sentence-without-token`, expected `pass`: the same text, quote `"Klagefristen er 6 uker."`.
- [ ] **Step 2: Run** `python3 -m unittest discover -s evals/tools`. Expected: FAIL on the changed and new vectors.
- [ ] **Step 3: Implement** the order swap and the token rule in `normalise.py`. Extend `sync_fixtures.py` to also copy the two vector files into `DocumentCore/Tests/LetterSchemaTests/Vectors/`, with `--check` covering them.
- [ ] **Step 4: Run** the evals tests, `python3 tools/sync_fixtures.py`, then `--check`, the tools tests, and the package build. Expected: all pass.
- [ ] **Step 5: Commit** "Phase 8: quote normalisation order and token rule (pipeline 7.1/7.2)". The M13 and token-rule rows are already in `docs/decisions.md` (2026-12-21). The proxy (Phase 9) implements the same order and rule.

### Task 9: `LetterSchema` — quote normaliser and the base check

**Files:** Create `Sources/LetterSchema/QuoteNormaliser.swift`, `QuoteCheck.swift`. Test: `Tests/LetterSchemaTests/QuoteVectorTests.swift`.

**Interfaces:**
- Produces:
  - `public enum QuoteNormaliser { public static func normalise(_ s: String) -> String }`
  - `public enum QuoteCheck { public static let minimumLength = 8; public static func verifies(_ quote: String, in text: RedactedText) -> Bool }`. True only when all of these hold: the normalised quote is a substring of the normalised text; it contains no match of `- page [0-9]+ -`; it has at least 8 `Character`s; it does not contain `[id number removed]`.

- [ ] **Step 1: Write the failing tests** `normalisationVectors` and `matchVectors`. They load both JSON files from `Bundle.module` (`Vectors/`) and assert every vector, with the vector id in the failure message.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** pipeline 7.1 in the new order:
  1. NFC
  2. remove U+00AD, U+200B–U+200D, U+FEFF
  3. collapse whitespace runs (the 7.1 set) to one space, then trim
  4. unify quotes
  5. unify dashes
  6. full default case folding

  Use `folding(options: .caseInsensitive, locale: nil)` if it passes `fold-sharp-s`, `fold-capital-sharp-s`, `fold-final-sigma` and `fold-norwegian`. Otherwise map the scalars from Unicode CaseFolding.txt (status C and F) that the vectors require, and record which approach in a code comment.
- [ ] **Step 4: Run.** Expected: PASS, all 24 normalisation and 17 match vectors.
- [ ] **Step 5: Commit** "Phase 8: QuoteNormaliser and QuoteCheck against the shared vectors".

### Task 10: `LetterSchema` — `QuoteGuard` per-field checks

**Files:**
- Create: `Sources/LetterSchema/NorwegianDates.swift`, `QuoteGuard.swift`
- Modify: `Sources/LetterSchema/LetterExplanation.swift` (public memberwise initialiser, deferred T5)
- Test: `Tests/LetterSchemaTests/NorwegianDatesTests.swift`, `QuoteGuardTests.swift`

**Interfaces:**
- Consumes: `QuoteCheck` (Task 9).
- Produces:
  - `public init(schemaVersion:sender:senderKey:senderSourceQuote:letterType:letterTypeSourceQuote:letterDate:letterDateSourceQuote:summarySo:summaryNbEasy:summaryEn:deadline:deadlineSourceQuote:deadlineBasis:whatToDo:contact:officialLink:confidence:confidenceReasons:uncertainFields:needsHumanHelp:originalLanguageDetected:)` on `LetterExplanation`, with the same order as the stored properties. Also matching inits on `WhatToDo`, `Contact` and `OfficialLink`.
  - `enum NorwegianDates { static func dates(in quote: String) -> [DateComponents]; static func period(in quote: String) -> DateComponents?; static func adding(_ period: DateComponents, to date: DateComponents) -> DateComponents }` (internal).
  - `public enum QuoteGuard { public static func apply(to explanation: LetterExplanation, text: RedactedText) -> LetterExplanation }`

- [ ] **Step 1: Write the failing tests.**

  **Dates:**
  - `parsesNumericDates`: `10.12.2026` and `10.12.26` both parse to 2026-12-10.
  - `parsesMonthNames`: `"10. desember 2026"` parses, and so does every bokmål and nynorsk month name.
  - `periodRegex`: matches `6 uker`, `tre veker`, `fjorten dagar`, `1 måned`. Uses the pipeline 7.2 period regex and number words verbatim.
  - `monthPeriodClampsToLastDay`: `31.01.2027` + 1 month gives 2027-02-28.

  **Guard, one test per row of the 7.2 table:**
  - `absoluteDeadlineDateMismatchNulled`: deadline, basis and quote are nulled; `quoteNotFound` added; high is capped to medium.
  - `anchoredDeadlineRecomputed`: a mismatch against letter date + period nulls the deadline.
  - `unanchoredWithDeadlineNulled`.
  - `contactDigitsMustAppear`: `+47 55 55 33 33` matches a quote containing `55553333`. A mismatch nulls phone, email and quote, and adds `noContact` and `quoteNotFound`.
  - `failingWhatToDoItemRemoved`: removing every item gives an empty `whatToDo`.
  - `senderQuoteFailure`: quote nulled, `sender` in `uncertainFields`, capped.
  - `letterTypeQuoteFailure`.
  - `letterDateFailureTakesAnchoredDeadline`.
  - `capOnlyLowersHigh`: medium and low are unchanged.
  - `allFixturesStable`: the 20 fixtures, guarded against their own letter text redacted by the Task 6 engine, keep every quote that the proxy-side Python `check_quote` accepts.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** the 7.2 table exactly, including each "On failure" action. Order of checks: letter date first, because the anchored deadline depends on it, then sender, type, deadline, contact, what_to_do. Each failure adds `quoteNotFound` at most once.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: QuoteGuard per-field checks and Norwegian date parsing".

### Task 11: `LetterSchema` — allowlist guard and result routing

**Files:** Create `Sources/LetterSchema/Allowlist.swift`, `ResultRouting.swift`. Test: `Tests/LetterSchemaTests/AllowlistTests.swift`, `ResultRoutingTests.swift`.

**Interfaces:**
- Produces:
  - `public enum Allowlist { public static func canonicalURL(for key: DomainKey) -> URL; public static func permittedSenders(for key: DomainKey) -> Set<SenderKey> }`. The data is the pipeline 6 table: canonical URLs and permitted `sender_key`s. **Phone numbers are not shipped in Phase 8:** Q18 is open, and they belong to the sender picker (Phase 10).
  - `public enum AllowlistGuard { public static func apply(to explanation: LetterExplanation) -> LetterExplanation }`. It drops the link (domain and url set to nil, `linkDropped` added) when the key is not permitted for `senderKey` or when the url is not the canonical URL.
  - `public enum ExplainOutcome: Sendable { case explained(LetterExplanation), schemaInvalid }` (review M3: the 7.3 substitute is an outcome case, not a fake `LetterExplanation`).
  - `public enum ResultVariant: Sendable, Equatable { case lowConfidenceA, lowConfidenceB, result }`
  - `public enum ResultRouting { public static func route(_ outcome: ExplainOutcome) -> ResultVariant }`

- [ ] **Step 1: Write the failing tests:**
  - `everyKeyHasCanonicalURL`: matches the 10 domain keys of the table exactly.
  - `altinnPermittedForSkatteetaten`.
  - `regjeringenPermittedForNone`.
  - `wrongSenderDropsLink`.
  - `nonCanonicalURLDropsLink`.
  - Routing, one test per row of pipeline 8 in order (first match wins):
    1. `.schemaInvalid` → A
    2. low or `needsHumanHelp` → A
    3. vedtak, varsel, krav or innkalling with a nil deadline → B
    4. medium → result
    5. high → result
  - `informasjonWithoutDeadlineIsResult`.
  - `annetMediumWithoutDeadlineIsResult`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: AllowlistGuard, ExplainOutcome and ResultRouting".

### Task 12: `Capture` and `Recognition`

**Files:**
- Create: `Sources/Capture/CapturedPage.swift`, `QualityCheck.swift`, `DocumentCameraView.swift`
- Create: `Sources/Recognition/TextRecognizer.swift`
- Create: `Tests/RecognitionTests/RenderedPages.swift` (renders synthetic L01 text to an image, adapted from `SpikeLab/Spikes/OCRSpike.swift`)
- Test: `Tests/CaptureTests/QualityCheckTests.swift`, `Tests/RecognitionTests/TextRecognizerTests.swift`

**Interfaces:**
- Produces:
  - `public struct CapturedPage: @unchecked Sendable { public let number: Int; public let image: CGImage; public init(number:image:) }`: not `Codable`, `description` gives `CapturedPage(number: N, width: W, height: H)`.
  - `public enum QualityVerdict: Sendable, Equatable { case sharp, blurry, tooLittleContent }`
  - `public enum QualityCheck { public static func verdict(for image: CGImage) -> QualityVerdict }`
  - `public struct DocumentCameraView: UIViewControllerRepresentable { public init(onFinish: @escaping ([CapturedPage]) -> Void, onCancel: @escaping () -> Void, onFailure: @escaping () -> Void); public static var isSupported: Bool }`. The page images go to `onFinish` in memory and are never written anywhere.
  - `public struct TextRecognizer: Sendable { public init(); public func recognize(_ pages: [CapturedPage]) async throws(RecognitionFailure) -> RecognizedDocument }` and `public enum RecognitionFailure: Error, Sendable { case visionFailed }`.

- [ ] **Step 1: Write the failing tests:**
  - `sharpTextPageIsSharp`: a rendered L01 page.
  - `blurredPageIsBlurry`: the same page through `CIGaussianBlur`, radius 8.
  - `blankPageIsTooLittleContent`: all white.
  - `recognisesSyntheticL01`: `joinedText` contains `Vedtak om dagpenger`, and `pageCount == 1`.
  - `twoPagesJoinWithMarker`: `joinedText` contains `— Page 2 —` once.
  - `languagesIncludeNynorskWhenSupported`: the request's `recognitionLanguages` is `["nb-NO", "nn-NO", "en-US"]` filtered by `supportedRecognitionLanguages()`, in that order. The method is exposed internally for the test.
  - `recognitionRunsOffMainActor`: assert `!Thread.isMainThread` inside the work closure, via an internal hook.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - **Recognition:** `VNRecognizeTextRequest` with `.accurate` and `usesLanguageCorrection = true`. Lines come in reading order with their normalised bounding boxes and confidences.
  - **Quality check:** a Laplacian on a grayscale copy scaled to a 1 024-pixel long edge, using Accelerate/vImage. Blurry when the Laplacian variance is below `QualityCheck.blurVarianceThreshold = 100`. Too little content when fewer than `QualityCheck.minEdgeFraction = 0.005` of pixels have an absolute Laplacian above 30. **Ruling:** the specs set no values. These are provisional constants, recorded in `docs/decisions.md` and calibrated on device photos in Phase 12.
  - **`DocumentCameraView`** wraps `VNDocumentCameraViewController`. Its coordinator converts the `VNDocumentCameraScan` pages to `CGImage`s in memory.
- [ ] **Step 4: Run** the package tests on the simulator. Expected: PASS. `DocumentCameraView` is compile-checked only; V-A is checked on a phone at Gate 8 (Task 18).
- [ ] **Step 5: Commit** "Phase 8: Capture quality check, document camera wrapper and TextRecognizer".

### Task 13: `LetterReview` — on-device read-back

**Files:** Create `Sources/LetterReview/LetterReader.swift`. Test: `Tests/LetterReviewTests/LetterReaderTests.swift`.

**Interfaces:**
- Produces:
  - `public struct Found<Value: Sendable>: Sendable { public let value: Value; public let isSure: Bool }`
  - `public struct ReadBack: Sendable { public let sender: Found<String>?; public let letterDate: Found<DateComponents>?; public let dateSentence: Found<String>? }`
  - `public enum LetterReader { public static func readBack(_ document: RecognizedDocument) -> ReadBack }`. It never computes or labels a deadline (architecture 2.2).

- [ ] **Step 1: Write the failing tests.** All inputs are synthetic lines in the style of the fixtures:
  - `senderFromLetterhead`: `"NAV Arbeid og ytelser"` in the first 8 lines of page 1 gives `"NAV"`, sure. The names table: NAV / Arbeids- og velferdsetaten → `NAV`; Skatteetaten; UDI / Utlendingsdirektoratet → `UDI`; Helfo; Lånekassen; Husbanken; Politiet. A line containing the word `kommune` gives that line, not sure.
  - `senderMissing`: nil.
  - `letterDateFromDatoLine`: `"Dato: 10.12.2026"` gives 2026-12-10, sure.
  - `letterDateUnlabelled`: the first `dd.mm.yyyy` in the first 15 lines, not sure.
  - `dateSentence`: the first sentence containing a date or a pipeline 7.2 period. It is sure when it also contains `frist` or `innen`. `"Klagefristen er 6 uker fra du mottok vedtaket."` is sure.
  - `noDeadlineWording`: no `ReadBack` property or type name contains "deadline".
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** Sentences split on `.`, `!` or `?` followed by whitespace or the end of the text. Reuse no code from `LetterSchema`, because `LetterReview` cannot import it. The period regex is duplicated with a comment that names pipeline 7.2 as its source.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: LetterReview read-back matchers".

### Task 14: `SecureStore` — opt-in record store and purges

**Files:** Create `Sources/SecureStore/RecordStore.swift`, `ContainerPurge.swift`. Test: `Tests/SecureStoreTests/RecordStoreTests.swift`, `ContainerPurgeTests.swift`.

**Interfaces:**
- Produces:
  - `public protocol StorableRecord: Codable, Sendable { associatedtype IndexRow: Codable, Sendable, Equatable; var id: UUID { get }; var indexRow: IndexRow { get } }`
  - `public actor RecordStore<Record: StorableRecord> { public init(directory: URL); public func save(_ record: Record) throws(StoreFailure); public func load(id: UUID) throws(StoreFailure) -> Record?; public func index() throws(StoreFailure) -> [Record.IndexRow]; public func delete(id: UUID) throws(StoreFailure); public func deleteAll() throws(StoreFailure) }`
  - `public enum StoreFailure: Error, Sendable { case writeFailed, readFailed, locked }`
  - `public enum ContainerPurge { public static func purgeScratch() throws; public static func purgeEverything(historyDirectory: URL, defaultsDomain: String) }`:
    - `purgeScratch` empties Caches and tmp (the V-B fallback: called at launch and on Delete all data, with the app wiring in Phase 10).
    - `purgeEverything` runs architecture 4.5 steps 2 to 6. Steps 1 and 7 are app-level, in Phase 10.

- [ ] **Step 1: Write the failing tests** (architecture 9.5):
  - `savedFilesAreExcludedFromBackup`: the directory, `index.json` and the record file all report `isExcludedFromBackup == true` (V-E: per file, never inherited).
  - `savedFilesHaveCompleteProtection`: `fileProtection == .complete` on each file. Skipped on the simulator with a recorded reason if it reports nil there; Gate 8 runs it on a phone.
  - `indexHoldsOnlyIndexRows`: the index decodes as `[IndexRow]` and contains no field that is not in `IndexRow`.
  - `deleteAllRemovesDirectory`.
  - `deleteOneRemovesFileAndRow`.
  - `purgeScratchEmptiesCachesAndTmp`.
  - `purgeEverythingLeavesNoHistoryAndEmptyDefaults`.
  - `rewriteKeepsAttributes`: saving the same id twice keeps both attributes. An atomic write creates a new file, so they are re-applied after every write, as the Apple reference cited in V-E warns.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.** Files are written with `Data.write(to:options: [.atomic, .completeFileProtection])`, then `isExcludedFromBackup` is set on the file and the directory. One JSON file per record, `<uuid>.json`, plus `index.json`. Failures are logged through `DiagnosticLog` with fixed messages only.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: SecureStore record store and container purges".

### Task 15: `PrivacyUI` — cover, chips, sensitive text

**Files:** Create `Sources/PrivacyUI/PrivacyCover.swift`, `PrivacyCoverController.swift`, `RedactionChipText.swift`, `SensitiveText.swift`. Test: `Tests/PrivacyUITests/RedactedSegmentsTests.swift`, `PrivacyCoverControllerTests.swift`.

**Interfaces:**
- Produces:
  - `extension View { public func privacyCover() -> some View }`: a neutral full-screen overlay whenever `scenePhase != .active`. No text and no letter data.
  - `@MainActor public final class PrivacyCoverController { public static let shared: PrivacyCoverController; public func install(in scene: UIWindowScene); public var isCoverVisible: Bool { get } }`. On `UIScene.willDeactivateNotification` it synchronously shows an overlay `UIWindow` at `windowLevel = .alert + 1` and calls `UIApplication.shared.ignoreSnapshotOnNextApplicationLaunch()`. On `didActivateNotification` it hides the window (V-F fallback, both mechanisms).
  - `public enum RedactedSegment: Equatable, Sendable { case text(String), chip }` and `public enum RedactedSegments { public static func segments(of text: RedactedText) -> [RedactedSegment] }`
  - `public struct RedactionChipText: View { public init(_ text: RedactedText, chipLabel: String) }`. Each chip is its own accessibility element labelled `chipLabel`. The label is supplied by the app in the UI language.
  - `public struct SensitiveText: View { public init(_ string: String) }`: `.textSelection(.disabled)`, no context menu, no data detectors.

- [ ] **Step 1: Write the failing tests:**
  - `segmentsSplitOnToken`: `"a [ID number removed] b"` gives `[.text("a "), .chip, .text(" b")]`.
  - `segmentsAdjacentTokens`.
  - `segmentsNoToken`.
  - `segmentsTokenAtEdges`.
  - `controllerShowsCoverOnWillDeactivate`: post the notification for a test window scene; `isCoverVisible` becomes true synchronously and false after `didActivate`.
  - `coverHasNoTextSubviews`: the overlay window's view tree contains no `UILabel` or `UITextView`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** "Phase 8: PrivacyUI cover (SwiftUI + UIKit window), chips and SensitiveText".

### Task 16: `ExplainClient` — request, send, classify

**Files:** Create `Sources/ExplainClient/ExplainRequest.swift`, `ExplainClient.swift`. Test: `Tests/ExplainClientTests/ExplainClientTests.swift` (with a `URLProtocol` stub).

**Interfaces:**
- Consumes: `RedactedText` (Redaction), `ValidatedPayload`, `SchemaDecoding`, `SchemaFailure` (Task 7), `Log` (Task 3).
- Produces:
  - `public struct DocumentMeta: Sendable { public let pageCount: Int; public init(pageCount: Int) }`: precondition `1...10`.
  - `public struct ExplainRequest: Sendable, Equatable { public static func make(text: RedactedText, meta: DocumentMeta, schemaVersion: String) -> ExplainRequest; public let body: Data }`. The body is built once; `description` gives `ExplainRequest(bytes: N)`.
  - `public enum ExplainFailure: Error, Sendable, Equatable { case service, cancelled }`. **V-G fallback:** there is no offline case; every network, HTTP and transport failure is `.service`.
  - `public enum ExplainResponse<P: ValidatedPayload>: Sendable { case valid(P), schemaInvalid }`
  - `public final class ExplainClient: Sendable { public init(endpoint: URL, userAgent: String); public func send<P: ValidatedPayload>(_ request: ExplainRequest, expecting: P.Type) async throws(ExplainFailure) -> ExplainResponse<P> }`. Cancellation goes through Swift task cancellation and gives `.cancelled`. An internal `init(endpoint:userAgent:protocolClasses:)` exists for tests.

- [ ] **Step 1: Write the failing tests** against the stub:
  - `bodyHasExactlyThreeKeys`: `schema_version`, `text`, `page_count`, with the values given.
  - `textIsNFCBytes`.
  - `headersExact`: the four headers of Global Constraints. No `Cookie`, no `Authorization`, no other `X-` header. `Accept-Language` is `*` even when the test sets the process locale to `so`.
  - `sessionConfiguration`: ephemeral; `urlCache == nil`; `httpCookieStorage == nil`; `httpShouldSetCookies == false`; `urlCredentialStorage == nil`; `waitsForConnectivity == false`; request timeout 15 s; resource timeout 60 s.
  - `retrySendsIdenticalBytes`: two sends of one `ExplainRequest` give byte-identical bodies.
  - `http500IsService`: the response body is never returned or logged.
  - `offlineIsService`: `URLError(.notConnectedToInternet)` from the stub gives `.service` (V-G fallback).
  - `cancelIsCancelled`.
  - `invalidJSONIsSchemaInvalid`.
  - `oversizeIsSchemaInvalid`: 65 537 bytes.
  - `validL01IsValid`.
  - `requestDescriptionHasNoText`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** architecture 3.6 with the V-G fallback. Never a background session. Logs go through `Log(category: "explain")` with fixed messages and integer status codes only.
- [ ] **Step 4: Run.** Expected: PASS. Also run `python3 tools/check_architecture.py`. Expected: `architecture OK`.
- [ ] **Step 5: Commit** "Phase 8: ExplainClient with the V-G fallback".

### Task 17: `PipelineTests` — end to end, no disk write, no content in logs

**Files:**
- Modify: `DocumentCore/Package.swift`: add `.testTarget(name: "PipelineTests", dependencies: [all eleven targets])`, with resources copied from the fixtures and vectors via `sync_fixtures.py`.
- Modify: `tools/check_architecture.py` (`INTEGRATION_TESTS = {"PipelineTests"}`, allowed to depend on any target) and its tests (`test_integration_test_target_allowed`, `test_other_test_target_still_restricted`)
- Modify: `tools/sync_fixtures.py` (also copy `evals/letters/L01-nav-vedtak.md` and the L01 response into `Tests/PipelineTests/Fixtures/`)
- Create: `Tests/PipelineTests/RenderedPages.swift` and `GeneratedIDNumbers.swift`, copies of the Task 12 and Task 4 helpers (test targets cannot share sources; **ruling:** two duplicated helper files are cheaper than a shared test-support target in the checked graph)
- Modify: `.github/workflows/ci.yml` (package job: add a Release-configuration run of `PipelineTests`)
- Test: `Tests/PipelineTests/PipelineTests.swift`, `NoDiskWriteTests.swift`, `NoContentInLogsTests.swift`

`PipelineTests` uses only `public` API (no `@testable`), so it also builds and runs in Release.

- [ ] **Step 1: Write the failing tests:**
  - `fullChainL01`. Steps:
    - Render L01 into two pages and add a mode V generated number on page 2.
    - Run `TextRecognizer`, then `LetterReader.readBack`, then `RedactionEngine([NorwegianIDRule()])`, then `ExplainRequest.make`.
    - Send through the stub, which returns the L01 fixture response with its `text` matching.
    - Map the client's `ExplainResponse`: `.valid(e)` becomes `ExplainOutcome.explained(e)` and `.schemaInvalid` stays `.schemaInvalid`.
    - Run `QuoteGuard`, then `AllowlistGuard`, then `ResultRouting`.

    Expect: the request body contains `[ID number removed]` and not the generated digits; the variant is the one L01's fixture declares; the read-back sender is `NAV`.
  - `noDiskWriteDefaultPath` (architecture 9.4):
    - Snapshot every regular file under `NSHomeDirectory()`: path, size, modification date. Also snapshot `URLCache.shared.currentDiskUsage`.
    - Run `fullChainL01`'s steps with no `RecordStore`, then snapshot again.
    - Expect no added or changed file outside the test runner's own `Library/Preferences` plist and `Library/Caches/<test bundle>` logs. Each exempt path is listed explicitly in the test with a reason.
    - Repeat with the send cancelled mid-flight, and with an HTTP 500.
  - `noContentInLogs` (architecture 9.7):
    - Put the canary `CANARY-7Q4Z-NOT-LETTER` and a mode V number into the recognised text, then run the chain.
    - Read `OSLogStore(scope: .currentProcessIdentifier)` entries from the start of the test.
    - Expect neither the canary nor the 11 digits in any entry's composed message.
- [ ] **Step 2: Run.** Expected: FAIL (no target).
- [ ] **Step 3: Implement** the target, the check exemption, the sync copies and the CI step:

  ```bash
  xcodebuild test -scheme DocumentCore-Package -configuration Release \
    -only-testing:PipelineTests -destination "$(../tools/sim-destination.sh)"
  ```
- [ ] **Step 4: Run** all checks plus the package tests in Debug, then `PipelineTests` in Release. Expected: all pass, `architecture OK`.
- [ ] **Step 5: Commit** "Phase 8: end-to-end pipeline tests (no disk write, no content in logs)".

### Task 18: Gate 8 device checklist, claims, review and verification

**Files:**
- Create: `docs/verification/phase-8-device.md`, `docs/verification/phase-8-claims.md`, `docs/verification/phase-8-review.md` (reviewer agent), `docs/verification/phase-8-verification.md` (verifier agent)
- Modify: `docs/decisions.md`, `CLAUDE.md` (current-phase line), `docs/implementation-plan.md` (if Gate 8 wording changes)

- [ ] **Step 1: Write `phase-8-device.md`.** It is the founder's phone checklist for the Gate 8 device items, each with its steps, its pass condition and a result template:
  - **V-C (blocking):** SpikeLab S2 in airplane mode on a printed L01, plus a whole-device capture (`rvictl -s <UDID>` then `tcpdump -i rvi0`) during the OCR run. Pass: OCR succeeds offline, no packets during the run, and the online and offline texts are byte-identical.
  - **V-A:** SpikeLab S1, a two-page scan. Pass: one `didFinishWith` carrying both pages, and no per-page hook in the camera UI.
  - **9.4 on device:** `PipelineTests` run on the phone (`xcodebuild test -destination 'platform=iOS,id=<UDID>'`), plus SpikeLab S1's "images read" snapshot with an empty diff.
  - **9.5 on device:** `SecureStoreTests` on the phone, including `savedFilesHaveCompleteProtection`.

  Prerequisite: `Config/Signing.local.xcconfig` with the founder's team, and a reachable phone.
- [ ] **Step 2: Write the claims**, one row per Task 1–17 deliverable, with evidence (test names and counts, CI run link) and the commit hash.
- [ ] **Step 3: Dispatch an independent reviewer** (read-only, most capable model). It checks against the Spec list, the Global Constraints and the Review Focus, and writes `phase-8-review.md`.
- [ ] **Step 4: Dispatch a fresh verifier** (read-only). It reruns every command in this plan and marks each claim and each Gate 8 criterion passed, failed or not verifiable in `phase-8-verification.md`.
- [ ] **Step 5: Fix clear findings**, one fix wave plus one scoped re-review. List founder-only items as unresolved.
- [ ] **Step 6: Commit** "Phase 8 verification reports". STOP with a Gate 8 summary: what passed, the device items pending, open questions, and the push needed.

**Gate 8 passes when** (implementation plan, Phase 8):

- Redaction recall is 30 of 30 in mode V, plus mode I and every negative control as specified (founder target, 2026-12-21).
- The quote guard passes every vector in both shared files.
- No disk write on the default path is proven on the simulator (Task 17) **and** on a phone (Task 18 device checklist).
- Storage attributes are proven on a phone (9.5).
- V-C passes on a phone. Until it does, no real letter is scanned anywhere.
- V-A is checked on a phone.
- The Gate 7 fallbacks are built: V-B (`ContainerPurge`), V-F (`PrivacyCoverController`), V-G (no offline class), V-L (`DiagnosticLog` only).
- Package code coverage is reported. No target number is set; the founder decides whether it is enough.
- CI is green and `check_architecture.py` reports `architecture OK`.
- The founder replies "APPROVED".
