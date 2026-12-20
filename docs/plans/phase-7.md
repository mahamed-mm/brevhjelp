# Phase 7 — Foundations and Device Spikes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a building skeleton:

- the regenerated app
- the `DocumentCore` package with its dependency graph enforced
- CI
- the frozen shared contracts
- a generated String Catalog
- written device evidence for every Apple behaviour the privacy promises rely on (architecture V-A to V-M)

**Architecture:** One iPhone app target plus one local Swift package, `DocumentCore`, with seven generic targets and two letter-specific targets (architecture 2.1). Phase 7 creates the targets with empty bodies. It freezes only four contracts, which later phases build on: the page marker, `RedactedText`, the `LetterExplanation` types, and the quote-normalisation vectors. A separate `SpikeLab` app target, never shipped, runs the device experiments.

**Tech Stack:**

- **App and package:** Swift 6 (language mode 6, strict concurrency), SwiftUI, iOS 17.0 minimum, iPhone only.
- **Testing:** Swift Testing for unit tests, XCTest for the device-assisted ones.
- **Tooling:** Python 3 standard library only.
- **CI:** GitHub Actions (macOS runner).

**Spec:**

- `docs/implementation-plan.md` (Phase 7, sections 4–5)
- `docs/architecture.md` (2.1, 2.2, 9, 12)
- `docs/ai-pipeline.md` (3.2, 4.1, 7.1)
- `design/mockups/strings.md`
- `evals/letters/L01–L20`

## Global Constraints

- **iOS deployment target:** `17.0`. Device family: iPhone only (`TARGETED_DEVICE_FAMILY = 1`). No iPad, no Mac Catalyst.
- **Swift:** language mode 6 with strict concurrency, in every target including tests.
- **Dependencies:** none in the app, `DocumentCore` or `SpikeLab`. Test targets may add one only after it is named in a `docs/decisions.md` row. None is needed in Phase 7.
- **Package:**
  - name `DocumentCore`, local, at the repository root `DocumentCore/`
  - targets: `Capture`, `Recognition`, `Redaction`, `Schema`, `ExplainClient`, `SecureStore`, `PrivacyUI`, `LetterSchema`, `LetterReview`
- **Dependency graph:** exactly the edges in architecture 2.1. `ExplainClient` and `SecureStore` must never import `Vision`, `VisionKit`, `Capture` or `Recognition`.
- **Logging in `DocumentCore`:** no `print(` and no direct `Logger(` or `os_log(`.
- **Data:** no real personal data, ID numbers, names or letters anywhere. Fixtures are `evals/letters/L01–L20` only.
- **Fixed strings:**
  - Page marker: `— Page n —` (U+2014 EM DASH, space, `Page`, space, decimal n, space, U+2014).
  - Redaction token: `[ID number removed]`.
- **Request (not implemented in Phase 7, only referenced):** exactly `{schema_version: "1.0", text, page_count}`; headers `Accept-Language: *`, `User-Agent: Brevhjelp/1`.
- **Somali:** every Somali string is marked as needing the founder's review. Only the founder clears that mark.
- **The frozen Xcode template** is moved, not edited or deleted (Task 1).
- **Git:** Claude commits after each task. The founder pushes.

## Review Focus

1. **Escaped pipes and code spans in `strings.md` cells** (a `\|` or a `` `…` `` containing `|`) must not split a cell. Pinned in Task 7 by `test_escaped_pipe_stays_in_cell`.
2. **Case folding of `ß` and Norwegian `Æ Ø Å`.** Unicode full default case folding turns `ß` into `ss` and `Æ` into `æ`, and the Swift `QuoteGuard` in Phase 8 must reproduce the same bytes. Pinned in Task 6 by vectors `fold-sharp-s` and `fold-norwegian`.
3. **Import forms the architecture check could miss:** `@preconcurrency import Vision`, `import struct Vision.VNRequest`, `@_exported import VisionKit`, and leading whitespace. Pinned in Task 3 by `test_detects_attribute_and_kind_imports`.
4. **Fixture values at the edges of the schema:** `deadline: null` together with `deadline_basis: "relative_unanchored"`, `official_link.url: null`, `contact.email: null`, an empty `what_to_do`. Each must decode. Pinned in Task 5 by decoding all 20 letters, plus `decodesEmptyWhatToDo`.
5. **Page numbers of 10 and above in the marker,** and an en dash or hyphen-minus that only looks like the marker must not count as one. Pinned in Task 4 by `markerTwoDigit` and `lookalikeDashIsNotMarker`.

---

## File Structure

```
legacy/xcode-template/                 # frozen template, moved unchanged (Task 1)
Brevhjelp.xcodeproj                    # regenerated (Task 1)
App/BrevhjelpApp.swift                 # @main, placeholder root
App/RootView.swift                     # placeholder "Brevhjelp" text, no logic
App/Resources/Localizable.xcstrings    # generated (Task 7)
SpikeLab/                              # device-experiment app target, never shipped (Task 8)
DocumentCore/Package.swift             # 9 targets + test targets, edges per architecture 2.1 (Task 2)
DocumentCore/Sources/<Target>/<Target>.swift   # one placeholder per target (Task 2)
DocumentCore/Sources/Recognition/PageMarker.swift        # Task 4
DocumentCore/Sources/Redaction/RedactedText.swift        # Task 4
DocumentCore/Sources/LetterSchema/LetterExplanation.swift  # Task 5
DocumentCore/Sources/Schema/StrictDecoder.swift          # Task 5
DocumentCore/Tests/RecognitionTests/PageMarkerTests.swift
DocumentCore/Tests/RedactionTests/RedactedTextTests.swift
DocumentCore/Tests/LetterSchemaTests/LetterExplanationTests.swift
DocumentCore/Tests/LetterSchemaTests/Fixtures.swift      # reads evals/letters/*.md
tools/sim-destination.sh               # prints an available iPhone simulator destination (Task 2)
tools/check_architecture.py            # graph, import, logging and key-name checks (Task 3)
tools/gen_strings.py                   # strings.md → Localizable.xcstrings (Task 7)
tools/sync_fixtures.py                 # copies evals/letters into the LetterSchema test bundle (Task 5)
tools/tests/test_check_architecture.py
tools/tests/test_gen_strings.py
evals/quote-normalisation-vectors.json # Task 6
evals/tools/normalise.py               # reference normaliser, reused by the Phase 9 harness (Task 6)
evals/tools/test_normalise.py
.github/workflows/ci.yml               # Task 3
docs/verification/phase-7-spikes.md    # spike evidence (Tasks 8–11)
docs/verification/phase-7-{claims,review,verification}.md  # Task 12
```

## Founder inputs needed before Task 1

- **Bundle identifier** for the app, in reverse-DNS form (e.g. `no.<yourname>.brevhjelp`). It must be unique and is tied to your Apple account. Task 1 uses it as `<BUNDLE_ID>`. `SpikeLab` uses `<BUNDLE_ID>.spikelab`.
- **A physical iPhone on iOS 17 or later,** connected to the Mac with your Apple account signed into Xcode; the free personal team is enough for Phase 7. Claude cannot operate the device. The device steps in Tasks 8–11 are run by you from a checklist, and Claude records the results.

---

### Task 1: Move the frozen template and regenerate the app project

**Files:**
- Move: `brevhjelp/`, `brevhjelp.xcodeproj/`, `brevhjelpTests/`, `brevhjelpUITests/` → `legacy/xcode-template/` (unchanged)
- Create: `Brevhjelp.xcodeproj`, `App/BrevhjelpApp.swift`, `App/RootView.swift`

**Interfaces:**
- Produces: scheme `Brevhjelp`; app target `Brevhjelp` (bundle `<BUNDLE_ID>`, iOS 17.0, iPhone, Swift 6); `struct RootView: View` showing the text "Brevhjelp".

- [ ] **Step 1:** `git mv brevhjelp brevhjelp.xcodeproj brevhjelpTests brevhjelpUITests legacy/xcode-template/` and add `legacy/xcode-template/README.md`. Its one line: "Frozen Xcode template from Phase 0, kept for history; not built (decision 2026-12-20)."
- [ ] **Step 2:** Create the project `Brevhjelp` at the repository root (Xcode → iOS App, SwiftUI, no Core Data/SwiftData, no tests yet; or the Xcode integration `XcodeNewProject` tool), with:
  - source folder `App/`
  - deployment target 17.0
  - `TARGETED_DEVICE_FAMILY = 1`
  - `SWIFT_VERSION = 6.0`
  - `SWIFT_STRICT_CONCURRENCY = complete`
  - bundle id `<BUNDLE_ID>`
  - **remove** the generated asset catalog's sample colour only if it has one
- [ ] **Step 3:** Run `xcodebuild -project Brevhjelp.xcodeproj -scheme Brevhjelp -destination "$(tools/sim-destination.sh)" build`. (Task 2 adds the script; until then use `-destination 'generic/platform=iOS Simulator'`.) Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 4:** Commit: `git add -A legacy App Brevhjelp.xcodeproj && git commit -m "Regenerate app project (iOS 17, iPhone, Swift 6); move frozen template to legacy/"`.

### Task 2: DocumentCore package skeleton with the architecture's dependency graph

**Files:**
- Create: `DocumentCore/Package.swift`, `DocumentCore/Sources/<Target>/<Target>.swift` ×9, `DocumentCore/Tests/<Target>Tests/SmokeTests.swift` ×9, `tools/sim-destination.sh`
- Modify: `Brevhjelp.xcodeproj` (add the local package; link nothing yet)

**Interfaces:**
- Produces:
  - Package `DocumentCore`, `swift-tools-version:6.0`, `platforms: [.iOS(.v17)]`, one library product per target (same name).
  - Each target exposes `public enum <Target>Module { public static let name = "<Target>" }`.
  - Target dependencies, exactly:
    - Capture → none
    - Recognition → Capture
    - Redaction → Recognition
    - Schema → none
    - ExplainClient → Redaction, Schema
    - SecureStore → none
    - PrivacyUI → Redaction
    - LetterSchema → Schema, Redaction
    - LetterReview → Recognition
  - `tools/sim-destination.sh` prints `platform=iOS Simulator,id=<udid>` for the first available iPhone simulator on iOS 17 or later (from `xcrun simctl list devices available -j`).

- [ ] **Step 1: Write the failing smoke tests.** Each `<Target>Tests/SmokeTests.swift` contains `@Test func moduleName() { #expect(<Target>Module.name == "<Target>") }`.
- [ ] **Step 2:** Run `xcodebuild -scheme DocumentCore-Package -destination "$(tools/sim-destination.sh)" test` from `DocumentCore/`. Expected: build failure (symbols missing).
- [ ] **Step 3:** Write `Package.swift` with the edges above and `swiftLanguageModes: [.v6]`, and the nine placeholder files.
- [ ] **Step 4:** Rerun step 2. Expected: `** TEST SUCCEEDED **`, 9 tests passed.
- [ ] **Step 5:** Add the package to `Brevhjelp.xcodeproj` as a local package (no product linked yet). Rebuild the app (Task 1 step 3); expected `** BUILD SUCCEEDED **`.
- [ ] **Step 6:** Commit: `"Add DocumentCore package skeleton with architecture 2.1 dependency graph"`.

### Task 3: Architecture, logging and key-name checks, plus CI

**Files:**
- Create: `tools/check_architecture.py`, `tools/tests/test_check_architecture.py`, `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: `DocumentCore/Package.swift`; `swift package dump-package` JSON.
- Produces: `python3 tools/check_architecture.py [--root PATH]` exits 0 with `architecture OK` or exits 1 listing each violation as `<rule>: <file or target>: <detail>`. Rules:
  - `edge`: a manifest dependency not in the Task 2 list
  - `import`: a forbidden module imported in a target's sources. Per architecture 2.2 "Must never import":
    - ExplainClient: UIKit, Vision, VisionKit, Capture, Recognition, SecureStore
    - SecureStore: Vision, VisionKit, Capture, Recognition, Network
    - Redaction: UIKit, Network
    - Schema: everything except Foundation
    - LetterSchema and LetterReview: UIKit, Network
    - Capture: Network, Vision
    - Recognition: Network, Schema
    - PrivacyUI: Network
  - `log`: `print(`, `Logger(` or `os_log(` anywhere under `DocumentCore/Sources`
  - `key`: the substrings `ANTHROPIC_API_KEY`, `AWS_SECRET_ACCESS_KEY`, `MISTRAL_API_KEY`, `sk-ant-` in any tracked file outside `proxy/` and `docs/`

- [ ] **Step 1: Write failing tests** (standard-library `unittest`; each builds a temporary tree):
  - `test_clean_tree_passes`
  - `test_detects_forbidden_edge` (ExplainClient → Recognition)
  - `test_detects_plain_import` (`import Vision` in `Sources/ExplainClient/X.swift`)
  - `test_detects_attribute_and_kind_imports`: `@preconcurrency import Vision`, `import struct Vision.VNRequest`, `@_exported import VisionKit`, and an indented import, each reported as `import`
  - `test_ignores_import_in_comment` (`// import Vision` is not a violation)
  - `test_detects_print_and_logger`
  - `test_detects_key_name_outside_proxy`
  - `test_allows_key_name_in_docs`
- [ ] **Step 2:** Run `python3 -m unittest discover -s tools/tests -p 'test_check*'`. Expected: FAIL (module missing).
- [ ] **Step 3:** Implement `tools/check_architecture.py`. Import regex, matched per line after stripping `//` comments: `^\s*(@\w+\s+)*import\s+(\w+\s+)?(?P<mod>\w+)`.
- [ ] **Step 4:** Rerun step 2. Expected: 8 tests OK. Then run `python3 tools/check_architecture.py`. Expected: `architecture OK`.
- [ ] **Step 5:** Write `.github/workflows/ci.yml`, triggered on push and pull_request. Jobs:
  - **`checks`** (ubuntu-latest): Python unit tests, the Task 7 generator tests, the Task 6 normaliser tests.
  - **`architecture`** (macos-latest): `swift package dump-package` available; runs `check_architecture.py`.
  - **`package`** (macos-latest): `xcodebuild test` for `DocumentCore-Package` on `$(tools/sim-destination.sh)`.
  - **`app`** (macos-latest): `xcodebuild build` for `Brevhjelp`.
  - **Lint** (in the `architecture` job): the toolchain's built-in `swift format lint --recursive App DocumentCore SpikeLab`, default configuration, no third-party linter.

  No secrets used.
- [ ] **Step 6:** Commit: `"Add architecture/logging/key checks and CI"`. (CI runs after the founder pushes; the result goes into the Task 12 claims.)

### Task 4: Frozen contracts — page marker and RedactedText

**Files:**
- Create: `DocumentCore/Sources/Recognition/PageMarker.swift`, `DocumentCore/Sources/Redaction/RedactedText.swift`
- Test: `DocumentCore/Tests/RecognitionTests/PageMarkerTests.swift`, `DocumentCore/Tests/RedactionTests/RedactedTextTests.swift`

**Interfaces:**
- Produces:
  - `public enum PageMarker`, with:
    - `public static func literal(page: Int) -> String`
    - `public static func pages(in text: String) -> [Int]` (page numbers of exact markers, in order)
  - `public struct RedactedText: Sendable, Equatable, Hashable`, with:
    - `public let value: String`
    - `public static let token = "[ID number removed]"`
    - `init(engineOutput: String)`, **internal**: only the Phase 8 engine mints values
    - no public initialiser

- [ ] **Step 1: Write failing tests:**
  - `markerOne`: `#expect(PageMarker.literal(page: 1) == "\u{2014} Page 1 \u{2014}")`
  - `markerTwoDigit`: `literal(page: 10)` ends with `"Page 10 \u{2014}"`
  - `pagesFound`: `pages(in: "a\n— Page 1 —\nb\n— Page 2 —")` == `[1, 2]`
  - `lookalikeDashIsNotMarker`: `pages(in: "– Page 3 –\n- Page 4 -")` == `[]`
  - `tokenValue`: `#expect(RedactedText.token == "[ID number removed]")`
  - `internalInit` (with `@testable import Redaction`): `RedactedText(engineOutput: "x").value == "x"`
- [ ] **Step 2:** Run the package tests (Task 2 command). Expected: FAIL (symbols missing).
- [ ] **Step 3:** Implement both files. `pages(in:)` matches `\u{2014} Page (\d+) \u{2014}` only.
- [ ] **Step 4:** Run the package tests. Expected: all pass.
- [ ] **Step 5:** Commit: `"Freeze page-marker and RedactedText contracts"`.

### Task 5: Frozen contract — LetterExplanation (schema 1.0) with strict decoding

**Files:**
- Create: `DocumentCore/Sources/LetterSchema/LetterExplanation.swift`, `DocumentCore/Sources/Schema/StrictDecoder.swift`
- Test: `DocumentCore/Tests/LetterSchemaTests/LetterExplanationTests.swift`, `DocumentCore/Tests/LetterSchemaTests/Fixtures.swift`
- Create: `tools/sync_fixtures.py`. It copies `evals/letters/L*.md` unchanged into `DocumentCore/Tests/LetterSchemaTests/Letters/`; `--check` exits 1 on any difference and runs in the CI `checks` job. SwiftPM cannot bundle resources from outside the package, so `evals/letters` stays the single source.
- Modify: `DocumentCore/Package.swift`: `LetterSchemaTests` gets `resources: [.copy("Letters")]`.

**Interfaces:**
- Consumes: `Schema` (StrictDecoder).
- Produces:
  - `public enum StrictDecoder { public static func make() -> JSONDecoder }`: snake_case keys are mapped by explicit `CodingKeys`, not a key strategy.
  - `public struct LetterExplanation: Codable, Sendable, Equatable`, with exactly the 22 required fields of `docs/ai-pipeline.md` 4.1, in Swift camelCase with explicit `CodingKeys`.
  - Nested types:
    - `WhatToDo` (`textSo`, `textNbEasy`, `textEn`, `sourceQuote`, `uncertain`)
    - `Contact` (`phone`, `email`, `sourceQuote`, all optional)
    - `OfficialLink` (`domain: DomainKey`, `url: String?`)
  - Enums, raw values verbatim from 4.1. Swift case names are the raw value in lowerCamelCase with `.` and `_` removed (`nav.no` → `navNo`, `relative_unanchored` → `relativeUnanchored`):
    - `SenderKey`: nav, skatteetaten, udi, helfo, kommune, lanekassen, husbanken, politiet, bank, inkasso, annet
    - `LetterType`: vedtak, varsel, krav, informasjon, innkalling, annet
    - `DeadlineBasis`: absolute, relative_anchored, relative_unanchored
    - `Confidence`: high, medium, low
    - `ConfidenceReason`: the 19 values in 4.1
    - `UncertainField`: sender, letter_type, letter_date, contact
    - `DomainKey`: the 10 domains in 4.1
    - `OriginalLanguage`: nb, nn, en, mixed, other, unknown
  - Dates (`letterDate`, `deadline`) stay `String?` (ISO `YYYY-MM-DD`). Date semantics belong to Phase 8 `QuoteGuard`.
  - An unknown enum raw value throws. Decoding fails closed.

- [ ] **Step 1: Write failing tests:**
  - `decodesAllTwentyFixtures`: for each `L01…L20`, extract the first ```` ```json ```` block under `## Expected output` and `try StrictDecoder.make().decode(LetterExplanation.self, from:)`. Expect 20 successes and `schemaVersion == "1.0"` on each.
  - `l01Values`: L01 decodes to `senderKey == .nav`, `letterType == .vedtak`, `deadline == nil`, `deadlineBasis == .relativeUnanchored`, `whatToDo.count == 2`, `officialLink.domain == .navNo`, `confidence == .medium`.
  - `unknownEnumFails`: L01 with `"letter_type": "brev"` throws.
  - `missingRequiredFails`: L01 without `"needs_human_help"` throws.
  - `decodesEmptyWhatToDo`: L01 with `"what_to_do": []` decodes with `whatToDo.isEmpty`.
- [ ] **Step 2:** Run the package tests. Expected: FAIL.
- [ ] **Step 3:** Implement the types and the fixture loader (`Fixtures.letterJSON(_ id: String) throws -> Data`).
- [ ] **Step 4:** Run the package tests. Expected: all pass, 20 fixtures decoded. If a fixture fails, the fixture or the type is wrong. Report it to the founder before changing any fixture, because `evals/letters` are spec.
- [ ] **Step 5:** Commit: `"Freeze LetterExplanation schema 1.0 types with strict decoding"`.

### Task 6: Quote-normalisation vectors and reference normaliser

**Files:**
- Create: `evals/quote-normalisation-vectors.json`, `evals/tools/normalise.py`, `evals/tools/test_normalise.py`

**Interfaces:**
- Produces:
  - `normalise(s: str) -> str`, implementing `docs/ai-pipeline.md` 7.1 steps 1–6 in order: NFC; whitespace runs to one space and trim; remove soft hyphen and zero-width characters; unify quotes; unify dashes; full case folding (`str.casefold()`).
  - The vectors file: `[{"id": str, "input": str, "expected": str, "rule": "1".."6"|"marker"}]`, used unchanged by Phase 8 `QuoteGuard` tests and the Phase 9 harness.

- [ ] **Step 1: Write the vectors**, at least one per rule plus edge cases:
  - `nfc-combining` (`"a\u030A"` → `"å"`)
  - `ws-nbsp` (`"12\u00A034"` → `"12 34"`)
  - `ws-newlines` (`"klage-\nfrist"` → `"klage- frist"`)
  - `soft-hyphen` (`"kla\u00ADge"` → `"klage"`)
  - `zero-width` (`"a\u200Bb\uFEFF"` → `"ab"`)
  - `quotes` (`"«Dato»"` → `"\"dato\""`)
  - `dashes` (`"6–8 — x"` → `"6-8 - x"`)
  - `fold-norwegian` (`"ÆØÅ"` → `"æøå"`)
  - `fold-sharp-s` (`"Straße"` → `"strasse"`)
  - `marker` (`"— Page 2 —"` → `"- page 2 -"`)
- [ ] **Step 2: Write the failing test** `test_vectors`: for every vector, `normalise(input) == expected`. Run `python3 -m unittest evals/tools/test_normalise.py`. Expected: FAIL (module missing).
- [ ] **Step 3:** Implement `normalise`.
- [ ] **Step 4:** Rerun. Expected: OK, all vectors pass.
- [ ] **Step 5:** Commit: `"Add quote-normalisation vectors and reference normaliser (pipeline 7.1)"`.

### Task 7: String Catalog generated from strings.md

**Files:**
- Create: `tools/gen_strings.py`, `tools/tests/test_gen_strings.py`, `App/Resources/Localizable.xcstrings`
- Modify: `Brevhjelp.xcodeproj` (add the catalog to the app target)

**Interfaces:**
- Consumes: the tables in `design/mockups/strings.md` with header `| key | EN | NB | SO (draft) | status |`, the key in backticks. A key followed by ` (one)` or ` (other)` is a plural row.
- Produces: `python3 tools/gen_strings.py [--check]`. It writes `App/Resources/Localizable.xcstrings`:
  - `sourceLanguage: "en"`, one entry per key
  - localisations `en`, `nb` with state `translated`, and `so` with state `needs_review`
  - placeholders `{name}` converted to `%@`, the original placeholder names listed in the entry's `comment`
  - plural rows become `variations.plural.one` and `.other` of one key, with `{n}` converted to `%lld`
  - rows with status `retired` skipped
  - `--check` exits 1 if the file on disk differs from what would be generated (CI drift check)

- [ ] **Step 1: Write failing tests:**
  - `test_basic_row`
  - `test_placeholder_to_format_with_comment` (`low.from`: `Waxaa soo diray {sender}.` → `Waxaa soo diray %@.`, comment names `sender`)
  - `test_somali_needs_review`
  - `test_retired_row_skipped` (`processing.error.server`)
  - `test_plural_rows_become_variations` (`redact.count.some` one/other → one key with two plural variations per language, `%lld`)
  - `test_escaped_pipe_stays_in_cell` (`a \| b` stays one cell, unescaped to `a | b`)
  - `test_check_detects_drift`
- [ ] **Step 2:** Run `python3 -m unittest discover -s tools/tests -p 'test_gen*'`. Expected: FAIL.
- [ ] **Step 3:** Implement the generator, then run it to produce the catalog.
- [ ] **Step 4:** Rerun the tests (expected OK) and `python3 tools/gen_strings.py --check` (expected exit 0). Rebuild the app (expected `** BUILD SUCCEEDED **`). Add `gen_strings.py --check` to the CI `checks` job.
- [ ] **Step 5:** Commit: `"Generate String Catalog from strings.md (Somali marked needs_review)"`.

### Task 8: SpikeLab target and spike S1 — VisionKit capture (V-A, V-B)

**Files:**
- Create: `SpikeLab/SpikeLabApp.swift`, `SpikeLab/SpikeList.swift`, `SpikeLab/Spikes/CaptureSpike.swift`, `SpikeLab/ContainerSnapshot.swift`, `docs/verification/phase-7-spikes.md`
- Modify: `Brevhjelp.xcodeproj` (new app target `SpikeLab`, bundle `<BUNDLE_ID>.spikelab`, iOS 17, Swift 6, not embedded in `Brevhjelp`)

**Interfaces:**
- Produces:
  - `struct ContainerSnapshot: Equatable`, with `static func take() -> ContainerSnapshot` (every file path under the app's home directory with size and modification date) and `func diff(_ other: ContainerSnapshot) -> [String]`.
  - A `SpikeList` menu with one entry per spike. Each spike screen shows its observations as plain text, for a screenshot.
  - `phase-7-spikes.md`, one section per V-item: claim, method, device and iOS, observation, screenshot file name, verdict (true / false / not verifiable), fallback applied.

- [ ] **Step 1:** Build `SpikeLab` on the simulator. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 2: CaptureSpike.** It presents `VNDocumentCameraViewController`. It records whether any delegate callback arrives before the user taps Save (V-A: expected none, only `didFinishWith`), and the page count received. It takes a `ContainerSnapshot` before and after a 2-page scan and shows the diff (V-B: expected an empty diff, tmp included).
- [ ] **Step 3: Device checklist (founder).**
  1. Install SpikeLab on the iPhone.
  2. Open the Photos app and note the newest photo.
  3. Run CaptureSpike and scan two pages of a printed synthetic letter (L01).
  4. Screenshot the result screen.
  5. Check Photos again: no new item.
- [ ] **Step 4:** Claude records V-A and V-B in `phase-7-spikes.md`. If V-A is false, record "restore the per-capture prompt" (architecture 12). If V-B is false, record "purge on launch and on Delete all data", plus a `docs/decisions.md` row.
- [ ] **Step 5:** Commit: `"SpikeLab target; spike S1 (V-A, V-B) with results"`.

### Task 9: Spike S2 — OCR is on device; recognition languages (V-C, V-D)

**Files:**
- Create: `SpikeLab/Spikes/OCRSpike.swift`
- Modify: `docs/verification/phase-7-spikes.md`

**Interfaces:**
- Consumes: CaptureSpike's page images.
- Produces: OCRSpike, which runs `VNRecognizeTextRequest` (`.accurate`, language correction on, `recognitionLanguages = ["nb-NO", "en-US"]`) and shows:
  - `supportedRecognitionLanguages()` (V-D: is `nn` listed?)
  - character count and line count
  - wall time

- [ ] **Step 1:** Build and run OCRSpike on the simulator with a bundled synthetic page image (render L01's text to an image in the spike). Expected: recognised text contains `Vedtak om dagpenger`.
- [ ] **Step 2: Device checklist (founder), V-C evidence per DPIA R-27.**
  - **(a) Airplane mode** on, Wi-Fi off. Scan L01, run OCR, screenshot the text.
  - **(b) Network observation.** With the device connected to the Mac, record Instruments → Network for the OCR run, and screenshot the empty connection list.
  - **(c) Documentation.** Claude adds the Apple documentation citation for on-device-only recognition.
- [ ] **Step 3:** Claude records V-C and V-D. If V-C is false, mark it a **blocker for G1** and STOP to ask the founder. If `nn` is not supported, record "bokmål + language correction; nynorsk eval sample" (architecture 12).
- [ ] **Step 4:** Commit: `"Spike S2 (V-C, V-D) with results"`.

### Task 10: Spikes S3–S5 — storage, snapshot cover, bytes-sent counter (V-E, V-F, V-G, V-M)

**Files:**
- Create: `SpikeLab/Spikes/BackupFlagSpike.swift`, `SpikeLab/Spikes/SnapshotCoverSpike.swift`, `SpikeLab/Spikes/BytesSentSpike.swift`, `SpikeLab/Spikes/SettingsLinkSpike.swift`, `tools/spike_server.py`
- Modify: `docs/verification/phase-7-spikes.md`

**Interfaces:**
- Produces:
  - **BackupFlagSpike** creates `Application Support/Spike/` with `isExcludedFromBackup = true`, then writes a file inside it, and shows both URLs' resource values.
  - **SnapshotCoverSpike** shows fake letter text ("SAK-2026-TEST-01, Hodan") with a full-screen cover applied on `scenePhase == .inactive`, and offers a switch to the fallback, a UIKit `willResignActive` overlay window.
  - **BytesSentSpike** runs three requests on an ephemeral `URLSession` and shows `countOfBytesSent` at completion for each: (a) airplane mode, (b) a host that refuses the connection, (c) `tools/spike_server.py --mode close-after-headers`.
  - **SettingsLinkSpike** opens `UIApplication.openSettingsURLString`.
  - `tools/spike_server.py` is a standard-library HTTP server on the Mac, with `--mode ok|close-after-headers|delay`.

- [ ] **Step 1:** Build all four spikes on the simulator. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 2: Device checklist (founder).**
  - **V-F:** with SnapshotCoverSpike open, screenshot the app switcher after each of: home swipe, app-switcher swipe, Control Centre, Notification Centre, an incoming call from another device. Repeat with the UIKit fallback if any screenshot shows the fake text.
  - **V-G:** run the three BytesSent cases and screenshot the counters.
  - **V-M:** tap SettingsLinkSpike and screenshot which Settings page opens.
- [ ] **Step 3:** Claude records the results.
  - **V-E** is documentation plus observation; the per-file flag is adopted regardless (architecture 12).
  - **V-F:** if the snapshot leaks, the UIKit fallback becomes the decision.
  - **V-G:** if the counter is not 0 before transmission, record "no offline sentence; every failure uses the service sentence" and add a `docs/decisions.md` row.
  - **V-M:** if false, the 03c manual variant is the path (already designed).
- [ ] **Step 4:** Commit: `"Spikes S3–S5 (V-E, V-F, V-G, V-M) with results"`.

### Task 11: Spikes S6–S8 — localisation, VoiceOver language, memory and logging (V-H, V-I, V-J, V-K, V-L)

**Files:**
- Create: `SpikeLab/Spikes/LocaleSpike.swift`, `SpikeLab/Spikes/VoiceOverLanguageSpike.swift`, `SpikeLab/Spikes/LoggerSpike.swift`
- Modify: `docs/verification/phase-7-spikes.md`

**Interfaces:**
- Consumes: `App/Resources/Localizable.xcstrings` from Task 7 (copied into SpikeLab's bundle at build time).
- Produces:
  - **LocaleSpike**, with an in-app picker so / nb / en, shows:
    - `String(localized: "redact.count.some", bundle:, locale:)` for n = 0, 1, 2
    - today's date with `Date.FormatStyle(date: .long, locale:)` for `so`
    - a number with digit grouping (`1 180`)
  - **VoiceOverLanguageSpike** shows a Somali sentence followed by a Norwegian quote whose run carries `languageIdentifier = "nb"` (an `AttributedString` attribute).
  - **LoggerSpike** logs `Logger(subsystem: "spike", category: "privacy").info("value: \(secret)")` with `secret = "SAK-2026-TEST-01"` and no privacy annotation, in a Release build.

- [ ] **Step 1:** Build on the simulator. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 2: Device checklist (founder).**
  - **V-H, V-I:** screenshot LocaleSpike in each language. You judge whether the Somali date and number formats are acceptable; Claude does not.
  - **V-J:** with VoiceOver on, listen to the quote and note whether it is read with Norwegian pronunciation.
  - **V-L:** run the Release build, open Console.app on the Mac filtered to subsystem `spike`, and screenshot it. Expected: `value: <private>`.
- [ ] **Step 3:** Claude records the results.
  - **V-K** (iOS does not page app memory to disk) is recorded as documentation-only and an accepted residual.
  - **Fallbacks per architecture 12:**
    - V-H: a per-language lookup table.
    - V-I: hand-written Somali plural handling plus a founder-approved date format.
    - V-J: a UIKit speech-language attribute.
    - V-L: no change, because the facade already prevents interpolation.
- [ ] **Step 4:** Commit: `"Spikes S6–S8 (V-H to V-L) with results"`.

### Task 12: Phase 7 verification and gate report

**Files:**
- Create: `docs/verification/phase-7-claims.md`, `docs/verification/phase-7-review.md` (reviewer agent), `docs/verification/phase-7-verification.md` (verifier agent)
- Modify: `docs/decisions.md` (one row per false spike and per fallback adopted), `CLAUDE.md` (current-phase line)

- [ ] **Step 1:** Write the claims, one row per Task 1–11 deliverable:
  - the evidence (test names and counts, CI run link after the founder's push, the spike screenshot file names)
  - the commit hash
- [ ] **Step 2:** Dispatch an independent **reviewer** (read-only: code, docs, spike evidence; it has not seen this plan's execution). It checks against architecture 2.1/2.2/12, pipeline 4.1/7.1, the Global Constraints and the Review Focus, and writes `phase-7-review.md`.
- [ ] **Step 3:** Dispatch a fresh **verifier** (read-only). It checks the claims and the review findings, reruns every command in this plan, and marks each item passed / failed / not verifiable in `phase-7-verification.md`.
- [ ] **Step 4:** Fix clear findings, each in its own commit, and have the verifier recheck them. List founder-only items as unresolved.
- [ ] **Step 5:** Commit: `"Phase 7 verification reports"`. STOP with a Gate 7 summary for the founder:
  - what passed
  - every spike verdict
  - every fallback adopted
  - open questions
  - push needed

**Gate 7 passes when:**

- CI is green on the founder's push (all four jobs).
- `check_architecture.py` reports `architecture OK`.
- All 13 spikes are written up with device evidence or a documented reason they are documentation-only (V-E, V-K).
  - *Amended 2026-12-20 (founder decision, `docs/decisions.md`):* simulator evidence is accepted; every spike the simulator cannot settle takes its safe fallback, V-J moves to Phase 12, and V-A and V-C become Gate 8 items (V-C blocking for any real letter).
- Every false spike has its fallback recorded in `docs/decisions.md`.
- The founder has judged V-I (Somali formats).
- The founder replies "APPROVED".
