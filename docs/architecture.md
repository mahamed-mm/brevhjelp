# Brevhjelp — Architecture proposal and module boundaries

Status: Phase 4 draft, 2026-12-20, revised the same day to apply the Phase
4 privacy review (`docs/archive/privacy-review-phase4.md` P4-1 to P4-5, P4-11 to
P4-14 and "Answers to the architect"). Owner: ios-architect. Documentation only:
no Swift, no package manifest, no Xcode change. The existing Xcode template
is frozen until Gate 6. Sections 2 to 5 and 7 were brought up to the code on
2026-12-24 (Phase 10). P and a number
above 17 is a ruling of Phase 10 (`docs/decisions.md`), P10-n a finding of
`docs/privacy-review-phase10.md`; P1 to P17 are the proxy rules of pipeline section 9.

Inputs: `docs/ai-pipeline.md` (the specification this document implements),
`docs/archive/privacy-review-phase4.md`, `CLAUDE.md` (guardrails G1 to G8), `docs/decisions.md`,
`docs/dpia-draft.md` (requirements register R-1 to R-20, data inventory D1
to D18), `docs/user-flows.md` (marker table, Flow 6), `design/screens.md`
(section 1 and the notes addressed to ios-architect), `docs/prd.md`
(features 5 to 11, 18, 21, 23; risks 1, 5, 14, 15, 16; Q7, Q16, Q17, Q21,
Q22), `docs/archive/privacy-review-phase3.md` (S3, S7, S9).

`docs/ai-pipeline.md` is the single specification for redaction (its
section 2), the request payload (3), the output schema (4), quote
normalisation and verification (7), confidence routing (8) and proxy rules
(9). Wherever this document and the pipeline document could be read
differently, the pipeline document wins and this one is corrected
(privacy review Phase 4; decision 2026-12-20). Section 11 maps each item
to the pipeline section that defines it. The provider is chosen by the
founder from `docs/provider-comparison.md`.

Conventions: "verify" marks an Apple API behaviour this document relies on
but has not confirmed on a device; every "verify" is collected in section
12 and becomes a task in the Gate 6 implementation plan. Type and target
names are proposals. No Swift appears in this document.

---

## 1. Goals and constraints

The architecture has one job: make the guardrails properties of the code
structure, not of developer discipline. Each constraint below is phrased so
that a reviewer can check it against a dependency graph, a file listing or
a test, and names the guardrail or DPIA requirement it serves.

| ID | Constraint | Serves |
|---|---|---|
| C-1 | The camera image exists only inside the `Capture` and `Recognition` targets and the in-memory `ScanSession`. No other target can name the image type. It is never written to the Photos library, the app container, `tmp/` or a cache. | G1, D1 |
| C-2 | Unredacted recognised text is a type (`RecognizedDocument`) that is not `Codable`, is not accepted by `ExplainClient` or `SecureStore`, and prints only counts when described. It lives in memory only. | G1, D2, R-7 |
| C-3 | Exactly one network call carries letter content, from `ExplainClient` to the proxy, and `ExplainClient` accepts only the `RedactedText` type, which only the `Redaction` engine can create. | G1, G2, E1 in the DPIA diagram |
| C-4 | The network call is reachable only from the Processing step, which is reachable only from the "Send for explanation" action on Redaction Preview, plus the user-tapped "Try again" on the Processing error card re-sending the identical in-memory bytes. No timer, no background task, no launch-time call. | decision 2026-12-20 (scan order), S3 |
| C-5 | With history off, the default path writes nothing to disk: no file, no `UserDefaults` key containing letter content, no URL cache, no state restoration, no background `URLSession`. A test proves it (section 9). | G1, R-10, R-13 |
| C-6 | History is opt-in, device-only, stored with Data Protection Complete, excluded from backup, not indexed, never shared; it contains the explanation and the redacted text, never the photo and never the unredacted text. Turning it off deletes it. | G1, R-6, R-11, R-12, A12 |
| C-7 | "Delete all data" enumerates every location the app can write (section 4.5) and ends in the fresh-install state. | R-20 |
| C-8 | No third-party SDK of any kind in MVP. Apple frameworks only. Any future dependency is named, justified and privacy-reviewed first. | G1, R-16 |
| C-9 | Logging goes through one facade that accepts static messages and numbers only. `print` is banned in core targets by a build-phase check. Sensitive types describe themselves as counts. | R-7, R-16, D16 |
| C-10 | The client renders a deadline only when `deadline_source_quote` is present and found verbatim (after the normalisation in `docs/ai-pipeline.md` 7.1, identical on proxy and client) in the redacted recognised text; otherwise the deadline is "not found". This guard lives in `LetterSchema`, not in a view. | G3, decision 2026-12-20 |
| C-11 | The client renders a link only if its host is on the shipped allowlist; the guard lives in `LetterSchema`. Links open in `SFSafariViewController` or Safari, never a `WKWebView`. | G6, S7 |
| C-12 | Every screen that can show letter content is covered by the Privacy Cover when the scene becomes inactive. | R-14, S9 |
| C-13 | The request carries no device identifier, no account, no attestation token, no analytics. Abuse control is rate limiting at the proxy. | decision 2026-12-20 (attestation), R-9 |
| C-14 | The proxy is stateless, lives in the EU/EEA, keeps no request or response body, does not forward the client IP, and has a test proving no body reaches its logs. | G2, R-1 to R-4 |
| C-15 | The shared core is a Swift package whose generic targets import no letter logic, so Egenkontroll can depend on them without inheriting Brevhjelp's schema, redaction rules or copy. | G8, PRD feature 23 |
| C-16 | Everything the user reads is Dynamic Type, three languages via String Catalogs, leading/trailing only, with Norwegian letter text bidi-isolated for a later RTL UI. | PRD features 19, 20 |

Non-constraints, stated to avoid over-promising: the app cannot prevent
user screenshots or screen recording, cannot wipe memory pages
deterministically (Swift releases memory; it does not zero it), and cannot
delete Apple crash reports already sent. Copy says so where it matters
(screens.md `confirm.delete_everything.note`).

---

## 2. Module map

### 2.1 Overview

One app target and one local Swift package. The package has a working name,
`DocumentCore`, chosen so that Egenkontroll can import it without importing
a Brevhjelp-branded module (founder to confirm the name, section 10). The
package has two groups of targets: generic ones that any document-scanning
app can use, and letter-specific ones only Brevhjelp imports.

```mermaid
flowchart TB
    subgraph APP["Brevhjelp app (iPhone, SwiftUI)"]
        direction TB
        A1["Screens: 13 screens + sheets<br/>(design/screens.md)"]
        A2["ScanSession coordinator<br/>in-memory state machine, owns all letter data"]
        A3["LocalizationController<br/>String Catalogs so / nb / en, in-app override"]
        A4["Settings + UsageCounters<br/>UserDefaults, totals only"]
        A5["Hand-offs<br/>tel:, SFSafariViewController, openSettingsURLString"]
    end

    subgraph PKG["Swift package: DocumentCore (working name)"]
        direction TB
        subgraph GEN["Generic targets (Egenkontroll reuses)"]
            Capture["Capture<br/>VisionKit document camera wrapper,<br/>CapturedPage (not Codable), quality check"]
            DocumentText["DocumentText<br/>Vision-free text model:<br/>RecognizedDocument (not Codable), page marker"]
            Recognition["Recognition<br/>Vision text recognition,<br/>fills the DocumentText model"]
            Redaction["Redaction<br/>engine + RedactedText type,<br/>pluggable rules, count only"]
            Schema["Schema<br/>envelope, schema_version,<br/>strict decoding, Validated protocol"]
            ExplainClient["ExplainClient<br/>ephemeral URLSession, no cache,<br/>accepts RedactedText only"]
            DiagnosticLog["DiagnosticLog<br/>the only logging facade,<br/>fixed-vocabulary events"]
            SecureStore["SecureStore<br/>opt-in records, Protection Complete,<br/>backup-excluded, deleteAll"]
            PrivacyUI["PrivacyUI<br/>Privacy Cover, Redaction Chip renderer,<br/>SensitiveText"]
        end
        subgraph LET["Letter-specific targets (Brevhjelp only)"]
            LetterSchema["LetterSchema<br/>LetterExplanation (Codable), quote, date,<br/>length and allowlist guards, confidence routing"]
            LetterReview["LetterReview<br/>on-device read-back matchers:<br/>sender, letter date, date sentence"]
            LetterPipeline["LetterPipeline<br/>the one safety order: page limit, redaction,<br/>request; then quote, date, length and link guards,<br/>routing"]
        end
    end

    subgraph EGEN["Egenkontroll (future app)"]
        E1["Checklist screens"]
        E2["ChecklistSchema, SpeechCapture, PDFRender<br/>(its own targets, not in DocumentCore)"]
    end

    A1 --> A2
    A1 --> PrivacyUI
    A2 --> Capture
    A2 --> Recognition
    A2 --> DocumentText
    A2 --> LetterReview
    A2 --> LetterPipeline
    A2 --> Redaction
    A2 --> ExplainClient
    A2 --> LetterSchema
    A2 --> SecureStore

    Recognition --> Capture
    Recognition --> DocumentText
    Redaction --> DocumentText
    LetterReview --> DocumentText
    ExplainClient --> Redaction
    ExplainClient --> Schema
    ExplainClient --> DiagnosticLog
    SecureStore --> DiagnosticLog
    LetterSchema --> Schema
    LetterSchema --> Redaction
    LetterPipeline --> DocumentText
    LetterPipeline --> Redaction
    LetterPipeline --> Schema
    LetterPipeline --> ExplainClient
    LetterPipeline --> LetterSchema
    PrivacyUI --> Redaction

    E1 --> Capture
    E1 --> DocumentText
    E1 --> Recognition
    E1 --> Redaction
    E1 --> ExplainClient
    E1 --> Schema
    E1 --> SecureStore
    E1 --> PrivacyUI
    E1 --> DiagnosticLog
    E2 --> Schema
```

Arrows are compile-time dependencies ("imports"). The absence of an arrow
is the point: the transitive closure of `ExplainClient`, `Redaction`,
`LetterSchema`, `SecureStore` and `LetterPipeline` contains neither
`Capture` nor `Recognition`, so none of them can link Vision or VisionKit.
The app imports `Redaction` and `LetterSchema` for their types and the
allowlist; the safety steps run in `LetterPipeline`, never one by one from
the app (Phase 8 review M7). The text model and page marker live in the
Vision-free `DocumentText` target (review M2); `Recognition` only fills it.
The package manifest encodes these edges after Gate 6; until then this
diagram is the contract.

### 2.2 Target responsibilities

| Target | Owns | Depends on | Must never import | Reused by Egenkontroll |
|---|---|---|---|---|
| `Capture` | Wraps `VNDocumentCameraViewController` (VisionKit) in a `UIViewControllerRepresentable`; returns an ordered array of `CapturedPage` (an in-memory image plus page index); `QualityCheck` producing a per-page verdict (sharp / blurry / too little content) using Accelerate or Core Image on the returned image; `isSupported` check for devices and the simulator. | VisionKit, UIKit, Accelerate or Core Image | Foundation networking, Vision text types | Yes |
| `DocumentText` | `RecognizedDocument`, `RecognizedPage`, `TextLine` (not `Codable`, counts-only description) and `PageMarker`, the page-marker literal and page join defined in `docs/ai-pipeline.md`. Pure Swift, so `Redaction` and `LetterReview` can read the text model without linking Vision. | Foundation | Vision, VisionKit, UIKit, networking | Yes |
| `Recognition` | Runs `VNRecognizeTextRequest` (accurate level, language correction on, recognition languages Norwegian bokmål and English, nynorsk if supported, see section 12) per page; returns the `DocumentText` model (`RecognizedDocument` = ordered `RecognizedPage`s, each with `TextLine`s: string, normalised bounding box, confidence), joining pages with `PageMarker`; computes `textDensity` for the "too little text" decision. The places where a new paragraph starts come from the positions of the lines; the empty lines there are added by `Redaction`, after the removal (pipeline 3.2). | Vision, `Capture` (for `CapturedPage`), `DocumentText` | Networking, `Schema` | Yes |
| `Redaction` | `RedactionEngine` applying an ordered list of `RedactionRule`s to a `RecognizedDocument` and producing `RedactedText` (with an empty line between paragraphs when the letter then still fits both limits; never before the removal, because the rules count line breaks) plus a `RedactionReport` (count, and the token spans, which only tests read; spans are memory-only and never logged or persisted, R-7); `NorwegianIDRule`, which implements `docs/ai-pipeline.md` section 2 exactly (section 3.4); the `RedactedText` type with a non-public initialiser so only the engine can mint it; the fixed replacement token `[ID number removed]`. Pure Swift, no UI, no I/O. | `DocumentText` | UIKit, networking, file system, Vision, VisionKit | Yes (engine); `NorwegianIDRule` optional |
| `Schema` | `Envelope` (schema_version, confidence enum, needs_human_help), `Validated` protocol (a decoded response must pass semantic checks before use), strict `JSONDecoder` configuration (unknown enum case fails closed), fixture loading for tests. Generic over the payload type. | Foundation | Everything else | Yes |
| `DiagnosticLog` | The only logging facade (`Log.swift` is the single file allowed to construct a `Logger`); fixed-vocabulary events, no free text, no letter content. | Foundation, os | Vision, VisionKit, UIKit, networking | Yes |
| `ExplainClient` | Builds an `ExplainRequest` from `RedactedText` plus `DocumentMeta` (page count only; `ui_language` was removed, pipeline 3.1); sends it once over an ephemeral `URLSession` with `urlCache` nil, cookies off, foreground only; every send failure is a service failure (no offline class: superseded by the V-G fallback, decisions 2026-12-20; section 3.6); validates the response via `Schema`; holds the built request in memory for a user-tapped retry; exposes cancel. Generic over request and response payload. | Foundation, `Redaction` (for `RedactedText`), `Schema`, `DiagnosticLog` | UIKit, Vision, VisionKit, `Capture`, `Recognition`, `DocumentText`, `SecureStore` | Yes |
| `SecureStore` | A record store for small `Codable` values under Application Support with Data Protection Complete, backup exclusion, an index file carrying only list-row fields, `deleteRecord`, `deleteAll`, and `purgeEverything` (the R-20 enumeration helper). Knows nothing about letters. | Foundation, `DiagnosticLog` | `Recognition`, `Capture`, `DocumentText`, networking | Yes |
| `PrivacyUI` | `PrivacyCover` modifier (scene-phase driven overlay); `RedactionChipText` renderer that turns the sentinel in `RedactedText` into an inline chip in the UI language with its own accessibility element; `SensitiveText` wrapper that disables selection, context menus and copy. | SwiftUI, `Redaction` (for the sentinel) | Networking | Yes |
| `LetterSchema` | `LetterExplanation` `Codable` type mirroring the JSON schema in `docs/ai-pipeline.md`; `QuoteGuard` (verbatim check with the normalisation set in section 3.7; an absolute deadline must also be a time limit of the letter); `DateGuard` and `LengthGuard` (every date, and every number of days, weeks or months, in the AI's own texts must stand in the letter); `AllowlistGuard` with the shipped allowlist data (domains, and sender contact numbers if Q18 is accepted); `ResultRouting` (high/medium → Result, low or needs_human_help → Low Confidence A, failed deadline on a date-bearing type → Low Confidence B); letter-type label keys. | `Schema`, `Redaction` (for `RedactedText` in the quote guard) | UIKit, networking, Vision, VisionKit | No |
| `LetterReview` | On-device pattern matchers that fill Text Review: sender string from letterhead lines against a small sender name list, letter date, one date-bearing sentence. Returns candidates with a confidence tag for the amber "Check this" state. Never computes or labels a deadline. | `DocumentText` | Vision, VisionKit, UIKit, networking | No |
| `LetterPipeline` | The one safety order. `prepare`: `PageLimits`, then `RedactionEngine` with `NorwegianIDRule`, then the `ExplainRequest`; all three again with a smaller budget while the request is over the proxy's character or body size limit. Returned as a `PreparedLetter` (redacted text, removed count, request, truncated flag). `conclude`: `QuoteGuard`, `DateGuard`, `LengthGuard`, `AllowlistGuard`, then `ResultRouting`, returned as a `LetterResult` whose variant is always derived from its explanation. Adds one rule to routing: a missing sender, or one whose quote is not verified, never leads to Low Confidence B, whose heading says the sender is understood. The app sends the request itself through `ExplainClient`. Both types describe themselves without letter text. | `DocumentText`, `Redaction`, `Schema`, `ExplainClient`, `LetterSchema` | UIKit, networking, Vision, VisionKit | No |
| App: screens | The 13 screens and sheets in `design/screens.md`, navigation stack, confirm dialogs. | all of the above | | |
| App: `ScanSession` | One object per scan that owns `[CapturedPage]`, `RecognizedDocument`, the `PreparedLetter` (`RedactedText` and the built `ExplainRequest`), and the `LetterResult` (with the `LetterExplanation`); let go on Done and wherever else the letter ends (3.2, 3.8). The only place where the letter in work is held. | | | |
| App: `HistoryStore`, `HistoryRecord` | The saved letters over `SecureStore` (4.2): one queue for all calls, so that a save never ends behind a deletion asked for after it. Holds a letter in memory that could not be written because the phone was locked. | | | |
| App: `AppStart` | Makes the app's model only when the settings can be read. Before the first unlock after a restart they read as empty, and the app would write over the user's choices. After three seconds in front it starts all the same (P171). | | | |
| App: `LocalizationController` | In-app language choice, bundle and locale injection, layout direction (section 6). | | | |
| App: Settings, `UsageCounters` | `UserDefaults`-backed settings and integer totals (section 4.3). | | | |
| App: hand-offs | `tel:` via `UIApplication.open` (system confirmation shows the number), `SFSafariViewController` for allowlisted links, `openSettingsURLString` for Camera Denied. | | | |

### 2.3 What Egenkontroll reuses and what it adds

Egenkontroll (photo + voice → checklist → PDF for plumbers) imports the
nine generic targets unchanged (`Capture`, `DocumentText`, `Recognition`,
`Redaction`, `Schema`, `DiagnosticLog`, `ExplainClient`, `SecureStore`,
`PrivacyUI`). It adds its own `ChecklistSchema` (built
on `Schema`), `SpeechCapture` (Speech framework; a second capture source
feeding the same `ExplainClient`), and `PDFRender`. It does not import
`LetterSchema`, `LetterReview` or `LetterPipeline` and therefore has no Norwegian letter
types, no allowlist, no quote guard and no Brevhjelp strings. Without `LetterPipeline` it
has to keep the safety order (page limit, redaction, request) in its own code. If
Egenkontroll chooses not to redact, it must still obtain a `RedactedText`
by running the `RedactionEngine` with an empty rule list; that makes "no
redaction" an explicit, reviewable line of code rather than a bypass.

Things the generic targets deliberately do not contain: letter-type enums,
the page-marker wording as a user-facing string (the literal sent to the
model is a constant; the user-facing "Page n" label is an app string), any
Somali or Norwegian copy, any sender list.

---

## 3. Data flow and boundaries

### 3.1 Sequence

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant SC as Scanner (VisionKit, system UI)
    participant CAP as Capture
    participant REC as Recognition
    participant REV as LetterReview
    participant RED as Redaction
    participant S as ScanSession + screens
    participant EC as ExplainClient
    participant PX as Proxy (EU/EEA)
    participant AI as Provider (EU/EEA)
    participant ST as SecureStore

    U->>SC: capture one or more pages
    SC-->>CAP: VNDocumentCameraScan (images in memory)
    CAP-->>S: [CapturedPage] + QualityVerdict per page
    S->>REC: recognise([CapturedPage])
    REC-->>S: RecognizedDocument (unredacted, memory only, not Codable)
    S->>REV: readBack(RecognizedDocument)
    REV-->>S: sender?, letterDate?, dateSentence? → Text Review
    U->>S: Yes, this is right
    S->>RED: LetterPipeline.prepare: page limit, NorwegianIDRule, request
    RED-->>S: PreparedLetter (RedactedText, count, request) → Redaction Preview
    U->>S: Send for explanation
    S->>EC: explain(RedactedText, DocumentMeta)
    Note over EC: ExplainRequest built once and kept in memory<br/>for a user-tapped "Try again"; never rebuilt from pages
    EC->>PX: HTTPS POST /v1/explain {schema_version, text, page_count}
    PX->>AI: provider request + API key (no client IP, no client headers)
    AI-->>PX: JSON
    PX-->>EC: JSON, Cache-Control: no-store
    EC-->>S: decoded + Validated LetterExplanation
    S->>S: LetterPipeline.conclude: QuoteGuard, DateGuard, LengthGuard, AllowlistGuard, ResultRouting
    S->>S: unredacted text and read-back released
    alt history on
        S->>ST: save(HistoryRecord: explanation + RedactedText + dates)
    end
    U->>S: Done
    S->>S: ScanSession = nil → pages, unredacted text, payload released
```

### 3.2 Where each datum lives and dies

Mapped to the DPIA data inventory.

| DPIA item | Type | Created in | Held by | Released when | Can reach disk? | Can reach network? |
|---|---|---|---|---|---|---|
| D1 image | `CapturedPage` | `Capture` | `ScanSession` | When the letter ends: Done, "No, scan again", Start over, Cancel, Delete all data, termination. A replaced or removed page goes at once. No time limit: a letter that is left open stays in memory until iOS ends the app (P10-5, founder to decide) | No by our code (not `Codable`; no target with file access can name it). Whether Apple's scanner writes page pictures to tmp/ is open until a phone test (L21) | No (`ExplainClient` cannot name it) |
| D2 unredacted text | `RecognizedDocument` | `Recognition` | `ScanSession` | As soon as there is a result; else as D1 | No (not `Codable`) | No |
| D3 ID matches | internal to `NorwegianIDRule`; only the count and the token spans leave it, in `RedactionReport` | `Redaction` | Only the count, in the `PreparedLetter` of `ScanSession`; the chips are drawn from the tokens in the text. The matched digits never leave the rule | When the text is prepared; the count as D1 | No (not `Codable`; never logged, R-7) | No |
| D4 read-back fields | `ReadBack` value | `LetterReview` | `ScanSession` | As D2 | No | No |
| D5 redacted text | `RedactedText` | `Redaction` | `ScanSession`, `ExplainRequest`, optionally `HistoryRecord` | as D1, or until deleted if saved | Only via `SecureStore` when history is on | Yes, once, via `ExplainClient` |
| D6 page count | `DocumentMeta` | `Recognition` | `ExplainRequest` | as D1 | No | Yes, with D5 |
| D7 UI language | removed from the request (pipeline 3.1; DPIA R-8 closed); exists only as a setting | app | `UserDefaults` | Delete all data | Yes (no content) | **No** |
| D10 response | `LetterExplanation` | `ExplainClient` → `LetterSchema` | `ScanSession`, optionally `HistoryRecord` | as D5 | Only via `SecureStore`; never `URLCache` | No (never re-sent) |
| D11 history record | `HistoryRecord` | app | `SecureStore`; `HistoryStore` in memory while the phone is locked | delete one / all / history off / Delete all data; one that waits also when the app ends | Yes, protected and backup-excluded | No |
| D12 settings | `UserDefaults` keys | app | system | Delete all data | Yes (contains no content) | No |
| D13 counters | integer totals | app | `UserDefaults` | Delete all data | Yes, and into the backup (no text; the totals for each letter type and confidence come from the answer, 4.3; no timestamps except one last-asked date) | No in MVP |
| D14 snapshot | system | iOS | iOS | iOS-managed | Yes, by iOS, but shows the Privacy Cover. One exception: while the system's camera question stands over Camera Primer, when no letter can be on the screen | No |

### 3.3 Type-level boundaries

The type system does the work that a code-review checklist would otherwise
have to do.

- `CapturedPage` and `RecognizedDocument` do not conform to `Codable`,
  `NSCoding` or `Transferable`. They cannot be persisted, placed in
  `UserDefaults`, `SceneStorage` or a pasteboard, or encoded into a
  request, without first adding a conformance in the owning target, which
  is a reviewable change.
- `RedactedText` is a struct whose stored string is not publicly
  settable and whose only initialiser is internal to `Redaction`. The
  `RedactionEngine` is the single producer. A test-only initialiser is
  gated behind `@testable import` and does not exist in release builds.
- `ExplainClient.explain` takes `RedactedText` and `DocumentMeta`. There is
  no overload taking `String`, `RecognizedDocument` or an image. Because
  `ExplainClient` does not import `Capture` or `Recognition`, such an
  overload cannot be written without changing the dependency graph.
- `SecureStore` stores values constrained to a `StorableRecord` protocol
  that `RecognizedDocument` and `CapturedPage` do not and cannot adopt
  (they are not `Codable`).
- `CapturedPage`, `RecognizedDocument`, `RedactedText` and `ExplainRequest`
  implement `CustomStringConvertible` and `CustomDebugStringConvertible` to
  return counts only ("RecognizedDocument(pages: 2, characters: 1834)"),
  so accidental interpolation into a log, assertion or error message
  leaks nothing. This is a mitigation for C-9, not a replacement for it.
- `ScanSession` is the single owner. Views receive read-only projections
  for rendering; nothing copies letter data into view state, `@AppStorage`
  or `@SceneStorage`.

### 3.4 Redaction design (`NorwegianIDRule`)

`NorwegianIDRule` implements `docs/ai-pipeline.md` section 2 and nothing
else. That section is the specification; this one says how it maps onto
the target and which architectural guarantees surround it. If the two
documents are ever read differently, pipeline section 2 wins (P4-1, DPIA
R-23). Scope is PRD A6: fødselsnummer, D-numbers and H-numbers (the same
national identity number family); names, addresses, KID and account numbers
are not touched (Q6 remains open and is not needed for this).

What the rule does, by reference:

- **Candidates (pipeline 2.2).** Runs of 11 digit-like characters with the
  separators listed there: every kind of blank, a line break, full stop, slash,
  colon, the hyphen and the dashes OCR returns for it. At most 6 separators in a
  candidate, never two that are no blanks in a row, never across a page marker,
  and never a part of a valid `dd.mm.yyyy`. Confusable letters are mapped
  **before** the checksum, only in a word that holds a true digit, and only when
  at least 8 of the 11 characters are true digits. No true digit may touch a
  candidate; a look-alike letter may.
- **Printed forms (pipeline 2.2 and 2.4).** What is not one run of digits:
  numbers in two boxes with a line between them, with a heading between the
  parts, with one box for each digit, with a sign in the middle, and the last
  five digits alone. `PrintedForms` finds these.
- **Checksum (pipeline 2.3).** The two mod-11 check digits with the weight
  vectors written there; a computed check digit of 10 is invalid; 11 maps
  to 0. **There is no day or month range check.** D-numbers and H-numbers
  pass the same checksum and need no special case; a range check would
  turn an OCR-corrupted day or month digit into a miss, the wrong trade for
  guardrail 1.
- **Label rule (pipeline 2.4; R-18, confirmed by the founder 2026-12-21).** Any
  run of 10 to 12 digit-like characters is removed
  regardless of checksum when an ID label from the pipeline's list appears
  in the 40 characters before it on the same or the previous line, matched
  at the start of a word (P4-7). An unlabelled run that fails the checksum
  stays in the text.
- **Replacement (pipeline 2.5).** Each removed candidate, separators
  included, becomes the fixed English token `[ID number removed]`, one
  string for proxy, model and rubric. `PrivacyUI` renders it as the
  Redaction Chip in the UI language.
- **Output (pipeline 2.5).** `redacted_text`, `count`, and `spans` (ranges
  of the tokens in the redacted text). The count drives the Redaction
  Preview count line and the Processing reassurance line and is not sent.
  The app does not use the spans: the chips are drawn from the tokens in the
  text, and only tests read the spans. They are not `Codable`, and are never
  logged, cached or persisted in any build configuration (R-7). The matched
  digits never leave the rule.

Architectural guarantees around the rule: it is pure (no I/O, no access to
the logging facade, no UIKit); it runs after "Yes, this is right" and
before Redaction Preview; the unredacted `RecognizedDocument` it consumes
is released as soon as there is a result, or with the letter; everything
from Redaction Preview onward, including Result and history, shows only the redacted text. The
known limits and accepted trade-offs are those of pipeline 2.6, which begins with
a table of the forms that are still sent, and are not re-decided
here. The recall set is `evals/README.md` section 6 (section 9.1 below).

### 3.5 What the proxy sees and what comes back

Request (pipeline 3.2, exactly). Body: `schema_version` (const `"1.0"`),
`text` (the redacted recognised text as shown on Redaction Preview,
NFC-normalised, page markers included, 1 to 40 000 characters),
`page_count` (1 to 10). Headers: `Content-Type: application/json;
charset=utf-8`, `Accept: application/json`, `Accept-Language: *` (fixed,
never the device locale), `User-Agent: Brevhjelp/1` (app major version
only, no build number, OS or device; the `URLSession` default user agent is
replaced because it reveals the OS build). Nothing else: no cookies, no
authorisation header, no device identifier, no client-generated request
ID, no UI language, no timestamp, no redaction count, no idempotency key.
Transport metadata the proxy necessarily sees: client IP, TLS parameters,
timestamp, size.

The empty lines between paragraphs are added after the removal, and left out, all
of them, when the text would be too long with them. They never cost text.

Client-enforced limits before sending (pipeline 3.2): page soft cap 6 with
the `multipage.softcap` sentence, hard cap 10, text hard cap 40 000
characters (first pages kept). The "too little text" thresholds in
pipeline 3.2 decide Error Unreadable before Text Review.

Response (pipeline 4.1 and P10). The JSON of schema 4.1: sender and type
with their source quotes, three summaries, deadline with `deadline_basis`
and quote, `what_to_do[]` with per-item text in three languages and a
source quote, contact with quote, allowlisted `official_link`, confidence,
`confidence_reasons`, `uncertain_fields`, `needs_human_help`,
`schema_version`. The proxy has already validated it, dropped unknown
properties, run quote verification and the forbidden-pattern, URL and
allowlist scans. Headers: `Cache-Control: no-store`, `Pragma: no-cache`,
no `Set-Cookie`. When the provider output cannot be made valid after one
regeneration, the proxy returns a minimal valid low-confidence object
(`schema_invalid`), never the broken object and never a 502 for that case.
Transport-level failures (400, 413, 429 with `Retry-After`, 502 after a
provider failure) carry a status and a short machine code; the provider's
error text, which can echo the prompt, is never forwarded, displayed or
logged.

### 3.6 `ExplainClient` behaviour

- Session: `URLSessionConfiguration.ephemeral`, `urlCache` set to nil,
  `httpCookieStorage` nil, `httpShouldSetCookies` false,
  `urlCredentialStorage` nil, `waitsForConnectivity` false (an offline
  failure must surface immediately; it is shown as a service failure, since
  the offline sentence is superseded by the V-G fallback, see below), TLS as enforced by App Transport Security defaults. Never a
  background session configuration, which persists bodies to disk.
- Address: HTTPS with a host and without a user name or password; plain HTTP
  only to the same device, for the local mock. Anything else is refused before
  a client exists. The app that ships has an empty address until the proxy is
  deployed (`Config/App-Release.plist`), so it can send nothing.
- Timeouts: `timeoutIntervalForRequest` is 58 s and `timeoutIntervalForResource`
  60 s (ruling R50, decisions 2026-12-21), matching the "usually under a minute"
  copy. The first is URLSession's idle timer, not a connect timeout: it also runs
  while the client waits for the first byte of the answer, and the proxy holds
  its answer back for up to 50 s. The proxy's own budget is shorter (50 s,
  section 8), so the client normally receives a status, not a timeout.
- Body sent: the client reports once when the whole body has been handed over, at
  the latest when the answer arrives, and not when the send fails before that.
  Processing uses it for its progress lines. The report can come just after the
  send has ended, so `ScanSession` ignores one that belongs to an older send.
- **Superseded by the V-G fallback (decisions 2026-12-20):** there is no
  offline-before-send class. `ExplainFailure` has no offline case, every
  send failure is a service failure, and `processing.error.offline` ("has
  not left your phone") is never shown. The table below is kept as the
  record of the original design, which returns only if a later device
  check makes `countOfBytesSent` trustworthy and a decision row says so.
- Error classification as originally designed (superseded, see above),
  which drove the two Error Card sentences (screens.md 2.8, S3 condition 4):

  | Condition | Class | Copy |
  |---|---|---|
  | The task's `countOfBytesSent` is 0 **and** the error is one of `notConnectedToInternet`, `cannotFindHost`, `cannotConnectToHost`, `dnsLookupFailed`, `internationalRoamingOff`, `dataNotAllowed`, or `secureConnectionFailed` during the handshake | offline-before-send | `processing.error.offline` ("has not left your phone") |
  | Anything else: any byte sent, `timedOut`, `networkConnectionLost`, any HTTP status, oversized or invalid response, and `cancelled` at any byte count | service | `processing.error.server` ("Nothing was saved") |

  Zero bytes sent is the criterion; the error code is a necessary but not
  sufficient condition (P4-12, DPIA R-26). `cancelled` never shows the
  offline sentence, even at zero bytes, because Stop copy must not claim
  the text did not leave (F9). V-G is therefore a byte-count test, not a
  question about `URLError` semantics.
- Retry: the built `ExplainRequest` (bytes) is kept by `ScanSession` while
  Processing is on screen. "Try again" sends those bytes. There is no
  automatic retry, no exponential back-off, no retry on cancel. Leaving
  Processing via "Back to the letter" keeps the bytes (they are the same
  redacted text the user is looking at); leaving via Done or rescan
  discards them with the session.
- Stop: cancels the task. The copy never claims the text did not leave
  (F9).
- Redirects (R34): the session delegate refuses every HTTP redirect, because a 307/308 would re-send the POST body to another host. A redirect response counts as a service failure, is never followed and never decoded (leak row L32). Login questions from a server are refused for the same reason: answering one sends the body a second time.
- Validation (pipeline 7.3): decode with the strict decoder from `Schema`;
  run the payload's `Validated` checks (schema 4.1, known
  `schema_version`, body at most 64 KB; the size is asked when the whole answer is
  in memory). A response that fails is not an
  error to the user: the client substitutes a minimal low-confidence object
  (`confidence = low`, `needs_human_help = true`, `confidence_reasons =
  ["schema_invalid"]`, every other field null or empty) and routes to
  Result Low Confidence variant A with the unknown-sender subline. A partial
  parse is never shown, the body is never logged, and the device counts it
  as a low-confidence result.

### 3.7 Quote guard normalisation (`LetterSchema.QuoteGuard`)

The client runs the verification of `docs/ai-pipeline.md` section 7
unchanged, on the `text` bytes it still holds in memory (the same
`RedactedText` it sent), so proxy and client verify identical input with
an identical algorithm. Normalisation is pipeline 7.1, applied to both text
and quote, and nothing else: Unicode NFC; soft hyphens and zero-width characters
removed first; then every whitespace run (space, tab, NBSP, narrow NBSP,
line feed, carriage return, form feed, U+2028/2029) to one space, trimmed;
quotation marks unified to `'` and `"`; dashes unified to `-`; Unicode
default case folding. Punctuation is kept. A word hyphenated across a line
break is kept as is, so a quote that "repairs" it fails, the safe side. The
check (7.2): the normalised quote is a substring of the normalised text,
contains no normalised page marker, does not contain the normalised
redaction token, and is at least 8 characters long;
then the per-field extra checks (date parsing for absolute and anchored
deadlines, contact digits in the contact quote, substring for
what-the-letter-says items) with the failure actions listed there. Because
the guard runs on `RedactedText`, a quote spanning a redaction token fails
safe; that is required, not merely acceptable (privacy review Phase 4,
answer 2).

Two more guards run after it, on the same text: `DateGuard` for the dates in the
AI's own texts and `LengthGuard` for the numbers of days, weeks and months in them
(pipeline 7.2). One failure makes the whole answer low confidence. These two, and
the rule that an absolute deadline must be a time limit of the letter, exist only
in the app. The proxy gets them before Phase 9 Part B (pipeline 9.1), so until then
the two sides are not equal.

Both implementations are tested against one shared vector file,
`evals/quote-normalisation-vectors.json` (raw string and expected
normalised string pairs), with its companion `evals/quote-match-vectors.json`
(quote/text pairs with expected pass or fail; decisions 2026-12-20). Both
exist since Phase 8 and are copied into the `LetterSchemaTests` bundle by
`tools/sync_fixtures.py`, which CI checks; they are run by the client test
target and, from Phase 9, by the proxy repository's CI, so the two cannot
drift apart (P4-5). `evals/deadline-anchor-vectors.json` and
`evals/sender-phone-vectors.json` are run by both as well.
`evals/deadline-limit-vectors.json` and `evals/explanation-length-vectors.json` are
run by the app; the proxy's tests skip them by name until pipeline 9.1 is done.

### 3.8 Concurrency and memory

`Recognition`, the quality check and the read-back run off the main actor; results
are `Sendable` values delivered to `ScanSession` on the main actor.
`LetterPipeline.prepare` (page limit, redaction, request) stays on the main actor,
because it took 19 ms for 12 very full pages on a Mac (P75). The final review of
Phase 10 measured more, also on a Mac: 31 to 77 ms for 12 000 characters and 110 to
255 ms for 40 000. P75 holds until it is measured on a phone at the start of
Phase 11.

Page images are kept for the whole live session, because the Full text viewer shows
each page's text beside its photo on Text Review and again on Result (screens.md 2.6,
2.9, S8). They are released when the letter ends (Done, "No, scan again", Start over,
Cancel on the page prompt, Cancel in the Scanner when no page has been taken, Delete
all data, process termination); a page that is replaced or removed goes at once. The
unredacted text goes earlier, as soon as there is a result. A read or a send that
ends after the letter is thrown away. A saved copy opened from History
has no photo (P4-14). Memory release is deterministic through ownership
but not a wipe; iOS does not page anonymous memory to disk (verify), and
this residual is recorded in the leak audit.

---

## 4. Storage model

### 4.1 Default: nothing

With history off, the scan loop writes nothing. Concretely: no file under
Documents, Library, Application Support, Caches or tmp; no `UserDefaults`
key that holds text, a name, a date or an amount of a letter; no `URLCache` entry; no
`SceneStorage` or state-restoration archive; no pasteboard write; no
Spotlight item; no `NSUserActivity`. Section 9.4 is the test.

Settings and counters are the only things written by default. The settings do not
derive from a letter. Some counters do: the totals for each letter type, for each
confidence level and for a missing deadline are counted from the AI's answer. They are
bare totals (P83), nothing sends them, no screen shows them, and like all settings they
go into the phone's iCloud backup. The privacy review of Phase 10 (P10-6) advises
leaving the letter types out until the moderated sessions need them; the founder decides
at Gate 10.

### 4.2 Opt-in history (`SecureStore`)

- Location: Application Support/History/, created only when the user turns
  history on; removed entirely when history is turned off or on Delete all
  data.
- Format: one JSON file per record (`<uuid>.json`) plus `index.json`. No
  SwiftData, Core Data or SQLite: a plain-file store makes Data Protection
  and backup exclusion attributes auditable per file, has no WAL or SHM
  side files, and makes "delete all" a directory removal. The frozen
  template's SwiftData model is therefore not reused (the project decision
  itself stays with the post-Gate-6 plan).
- Record content (`HistoryRecord`): record version, id, saved-at time, the text
  that was sent with its page markers, and the `LetterExplanation` after all
  guards (all three summaries, so the local language switch works on a saved
  copy). The result variant is not stored but worked out again. Never an image,
  never unredacted text, never a user label (Q16 open).
- Index content: record id, sender, letter-type key, letter date, saved time,
  "not sure" flag. Exactly the History list row; no summary text, so the list can
  render without opening records. The sender stands there only when a sentence of
  the letter proves it (P157). The letter type stands there only with
  its quote. When index and records disagree, the records
  count and the index is made again.
- Protection: every file written with `completeFileProtection`
  (`NSFileProtectionComplete`, R-11). Files are unreadable while the device
  is locked; a save that races with a lock fails, waits in memory only, and is
  retried on the next foreground, never queued to a background task. If the app
  ends first, that letter is not saved.
- A deletion that fails: nothing more is saved, history goes on showing "On" with
  the letters that are left, and it is tried again each time the app comes to the
  front (P117, P120). The app does not tell the user yet; the sentence is the
  founder's (P10-4).
- A saved letter that cannot be read keeps its row, so that the user can delete it.
- Backup exclusion: `isExcludedFromBackup` set on the History directory
  and on each file (belt and braces; whether the directory attribute alone
  covers new children is to be verified, R-6). A test asserts the
  attribute (section 9.5).
- Not indexed, not shared: no Core Spotlight calls, no `NSUserActivity`,
  no `Transferable`, no share sheet, no file-sharing or
  open-in-place entitlement, so the folder is invisible in the Files app
  (R-12).
- Optional Face ID gate on History (R-19): if the founder wants it, it is a
  `LocalAuthentication` check in the app before pushing History; it does
  not change the store.

### 4.3 Settings and counters

`UserDefaults` standard suite, app-owned keys only:

- `language` (so / nb / en), `historyEnabled`, `promiseSeen`, `aiSheetSeen`,
  `settingsVersion`.
- `deletionAsked`: stored when "Delete all data" begins and gone with the wipe. When
  a start finds it, the app goes on with the deletion before it draws a screen
  (4.5, P180, P183).
- `UsageCounters`: integer totals for the PRD section 6 metrics (screens
  reached, letters begun, results, retakes, unreadable, confidence tallies,
  letter-type tallies, missing deadlines, switch-target tallies,
  original-text-viewed, letters saved and deleted, contact taps), one `Double` for time-to-first-result, three integers for
  the understanding question and one date for last-asked (R-13, S12).
  Increments only; no event list; no timestamps other than that one date.
  Nothing leaves the device in MVP (Q17).

`UserDefaults` is backed up by default. It holds no text of a letter, but the totals
for each letter type go into that backup too (4.1, P10-6). It is removed in full by
Delete all data.

### 4.4 Explicitly empty locations

Documents/ (no file sharing, nothing written), Caches/ and tmp/ (purged on
every launch and on Delete all data; the no-disk-write test asserts they stay
empty after a scan), Keychain (nothing in MVP; attestation is not adopted), iCloud
(no entitlement, no CloudKit, no key-value store).

After a letter the app empties tmp/ and `Caches/com.apple.DocumentCamera/Scans` too,
where Apple's scanner may leave page pictures (P215): when the letter ends, on "No, scan
again" and on "Start over". Removing the only page does not empty them at once; they go
when that letter ends. The rest of Caches/ stays, because the system's text reader seems
to keep its models there. **Open for Phase 11, on a phone:** Apple does not document the
name of the scanner's folder (it was seen on the simulator), nor whether the scanner
leaves pictures there or elsewhere. A clean-up that fails is only logged.

### 4.5 "Delete all data" enumeration (R-20)

Executed in this order, each step independent of the previous one's
success. While it runs no letter begins, no screen opens and history cannot be
turned on.

1. Store "off" for history, then the key `deletionAsked` (4.3). End the letter in
   work: cancel a send or a read, let `ScanSession` go, empty its folders (4.4).
2. Drop letters that wait in memory, and remove Application Support/History/
   recursively (records and index).
3. Remove everything under Caches/ and tmp/.
4. Call `URLCache.shared.removeAllCachedResponses()` even though the
   explain session has no cache, in case any other system component wrote
   there.
5. Remove the app's `UserDefaults` persistent domain (settings, counters,
   flags, last-asked date, `deletionAsked`).
6. Remove any Keychain items under the app's access group (none expected
   in MVP; the step exists so the list stays complete if attestation is
   ever adopted).
7. Reset in-memory state: language back to Somali default, history off,
   promise not seen; present Language Select.

Between steps 2 and 3 the app asks iOS to clear the website data of the page inside the
app, where official sites open (`SFSafariViewController.DataStore`, P10-3). It does not
wait for the answer, so it does not know whether that worked. The tests prove only that
the call is made; whether the data is gone is open for Phase 11, on a phone.

**When the app is stopped in the middle.** The next start finds `deletionAsked`, shows
Language Select at once and goes on; "Continue" does nothing until it has ended. Three
limits:

- The key together with history "on" means that the user has turned history on since
  then: the key goes and nothing is deleted (P183).
- After a restart of the phone the app waits until the settings can be read. If that
  takes more than three seconds in front, it starts without seeing the key (P171), and
  the deletion goes on at a later start.
- If the letters cannot be deleted, the wipe takes the key all the same, "off" is stored,
  and only the store goes on trying. The letters stay listed under "Saved letters". The
  user is not told (P10-4).

A real stop by the system was not tried; the tests start a second model on the same
files.

Not covered, and said in copy (`confirm.delete_everything.note`): the
user's screenshots, Safari history from allowlisted links, the Phone app
call log, Apple crash reports already sent, and the iOS app-switcher
snapshot, which the Privacy Cover keeps neutral.

"Delete all saved letters" runs step 2 only, and "Turn off and delete" the same after
storing "off". "Delete this" removes one record and its index row.

---

## 5. Leak audit

Every channel that could carry letter content (image, unredacted text,
redacted text, explanation) off the intended path, and the control.
Confidence: high = Apple-documented default or purely our own code;
medium = relies on a behaviour marked verify; low = cannot be fully
controlled.

| # | Channel | Risk | Control | Confidence |
|---|---|---|---|---|
| L1 | `os_log` / `Logger` / `print` / `NSLog` | A log line interpolates text, a match or a response | One `Log` facade in the package accepting static message literals plus integer or enum metadata only; `print` and direct `Logger` use banned in core targets by a build-phase grep; sensitive types describe as counts (3.3); `Logger` dynamic arguments are private by default in release builds (verify the default is not overridden anywhere) | high |
| L2 | Assertions, `fatalError`, thrown error descriptions | `localizedDescription` of a decoding or validation error contains a value | Errors are enums without associated strings from content; `DecodingError` is mapped to an error class before leaving `Schema`; never log `localizedDescription` | high |
| L3 | Crash reports (Apple) | Heap contents | No third-party crash SDK (R-16); Apple crash logs contain stack traces, not heap strings, in the normal case; MetricKit diagnostics likewise; opt-in by the user to Apple | high |
| L4 | Analytics | Any | None. No SDK, no custom endpoint, counters device-only (C-13) | high |
| L5 | `URLCache` | Response JSON written to disk | Ephemeral configuration, `urlCache` nil, `Cache-Control: no-store` from the proxy, `removeAllCachedResponses` on Delete all data (R-10) | high |
| L6 | Background `URLSession` | Bodies persisted to disk by the system | Never used; the explain session is foreground-only; the request is lost if the process dies, by design | high |
| L7 | Cookies and credential storage | Server could set identifiers | Cookie storage nil, `httpShouldSetCookies` false, proxy sets no cookies | high |
| L8 | Spotlight / Core Spotlight | Saved letters searchable system-wide | No Core Spotlight calls anywhere; no `NSUserActivity` with content (R-12) | high |
| L9 | Siri, Shortcuts, App Intents donations | Content in a donated activity or intent | No `NSUserActivity`, no App Intents exposing content; if intents are ever added (open the scanner), they carry no parameters | high |
| L10 | Handoff | Activity with content on another device | No `NSUserActivity`, no `userActivity` modifiers | high |
| L11 | Widgets, Live Activities | Content rendered outside the app | None in MVP; a future widget must show no letter data | high |
| L12 | iCloud / Finder backup | History store in the user's iCloud | `isExcludedFromBackup` on directory and files; test asserts it; History sheet copy says so (R-6) | medium (verify directory inheritance) |
| L13 | iCloud sync | Any | No iCloud entitlement, no CloudKit, no `NSUbiquitousKeyValueStore`; `UserDefaults` holds no text of a letter, but it is part of the phone's backup, with the totals for each letter type (4.1) | high |
| L14 | App-switcher snapshot (D14) | Screen with letter text written to disk by iOS and visible in the switcher | Privacy Cover applied when `scenePhase` becomes inactive, removed on active (R-14); consider also `ignoreSnapshotOnNextApplicationLaunch`. On Face ID iPhones a slow swipe up from the home indicator can trigger resign-active and the snapshot in quick succession, so the cover must be in place synchronously on resign-active, not after an animation. One exception: the system's camera question over Camera Primer, which the user has to see beside the hint; no letter can be on the screen then | medium (verify the cover is in place before iOS captures, including for incoming-call banners, Control Centre and the slow swipe-up case) |
| L15 | State restoration / `SceneStorage` / `AppStorage` | View state archived to disk | Not used for any letter data; the Processing screen and results are not restorable; a cold start always opens Camera Primer | high |
| L16 | Clipboard (D15) | Universal Clipboard to other devices | No copy action (R-15); SwiftUI `Text` is unselectable by default; any UIKit text renderer used for chips has selection and editing off, no edit menu, `dataDetectorTypes` empty, and no `ImageAnalysisInteraction` on the page photo (see L31); `SensitiveText` wrapper enforces this | high |
| L17 | Share sheet / export / Files | Content leaves via another app | No share sheet, no `Transferable`, no file-sharing entitlement, no Documents writes | high |
| L18 | Screenshots and screen recording | User's own capture | Cannot be prevented and should not be. Result shows redaction chips, so a screenshot never carries an ID number. Copy on Delete all data says screenshots are the user's own | low (accepted) |
| L19 | Keyboard autocorrect learning, predictive text | Typed letter content learned by the keyboard | There is no text field in the scan loop and none elsewhere in MVP (non-goals 7 and 11). If one is ever added, autocorrection is disabled | high |
| L20 | Photos library | Image saved | Never calls the Photos API; no Photos entitlement or usage string; VisionKit's document camera returns images to the delegate and does not save to Photos (verify) | medium |
| L21 | VisionKit document camera internals | Temporary files or caches written by the system view controller | Not documented; the no-disk-write test inspects tmp/ and Caches/ after a scan on device (verify); if VisionKit writes temporaries, Delete all data and launch purge remove them and this table is updated. After a letter the app empties tmp/ and `Caches/com.apple.DocumentCamera/Scans` (P215, 4.4). That folder's name is not documented by Apple; a picture elsewhere in Caches/ would stay until the next start. Open for Phase 11, on a phone | medium |
| L22 | Vision text recognition | Server-side processing | `VNRecognizeTextRequest` is on-device; the Vision framework offers no cloud mode for text recognition (R-5). Evidence standard DPIA R-27, accepted by the privacy reviewer: (a) a citation of current Apple documentation stating this; (b) an airplane-mode device test in which OCR succeeds on the recall fixtures; (c) a network-observation run (Instruments network template or the iOS App Privacy Report) showing no connection opened between capture and Redaction Preview; (d) (b) and (c) repeated on every supported iOS major version at each release. Failure of any is a G1 blocker and the OCR engine must change | medium |
| L23 | Provider error bodies | Prompt echoed in an error | Proxy returns status and error code only; client never displays or logs the body of a non-2xx response | high |
| L24 | Proxy logs, CDN or WAF | Body logged upstream of our code | Section 8 and R-2 to R-4; test with a canary string | high for our code, medium for platform defaults (verify per chosen host) |
| L25 | `tel:` hand-off | Phone number leaves the app | Intended; the number is the letter's, the system shows a confirmation; nothing else is passed | high |
| L26 | `SFSafariViewController` / Safari | URL leaves the app | Intended; only allowlisted hosts; no query parameters derived from the letter; never `WKWebView` (S7). The page inside the app can keep website data for our app; "Delete all data" asks iOS to clear it (P10-3, 4.5), which only a phone can confirm (Phase 11) | high for the letter, medium for website data |
| L27 | Memory after release | Freed memory read by a later allocation or forensic tool | Not controllable from Swift; iOS does not swap app memory to disk (verify); accepted residual | low (accepted) |
| L28 | Debug tooling | Xcode console, `CFNETWORK_DIAGNOSTICS`, network proxies | Debug-only; release configuration strips them; the no-body-in-logs test runs in release configuration too | high |
| L29 | Hostname and DNS metadata | The proxy hostname is visible to the local network operator and DNS resolver (a mosque's or café's Wi-Fi), revealing that someone is using the app, though never what | Non-descriptive proxy hostname that does not contain the app name or "brev"; encrypted DNS and Encrypted Client Hello where the platform and iOS version allow (verify per host); never a hostname per sender or per letter type | medium (platform-dependent) |
| L30 | TestFlight feedback screenshots | Testers can attach screenshots to TestFlight feedback, which goes to App Store Connect | TestFlight instructions tell testers to scan only the synthetic eval letters, never a real letter; feedback screenshots are reviewed and deleted after triage | high for our process, low for tester behaviour |
| L31 | Data detectors and Live Text | A UIKit text renderer with data detectors on makes addresses and numbers tappable (address → Maps hand-off, number → call sheet); an image view with `ImageAnalysisInteraction` offers Live Text, copy and look-up on the page photo | `dataDetectorTypes` empty on every text renderer in the Original Text Panel and Full text viewer; no `ImageAnalysisInteraction` on any page image; both enforced in `SensitiveText` and the viewer's image component; a release-checklist tap test confirms no detector menus appear | high |
| L32 | HTTP redirect from the proxy or an impostor | A 307/308 makes `URLSession` re-send the POST with the redacted text to another host | The session delegate refuses every redirect; a redirect is a service failure and is never followed or decoded (ruling R34). A login question is refused too, because answering it sends the body again | high |

Least certain controls, for the privacy-reviewer: L14 (snapshot timing,
including the slow swipe-up case), L21 (VisionKit temporaries), L22
(Vision on-device, evidenced per R-27 rather than by an API option), L12
(backup attribute inheritance), L29 (encrypted DNS depends on platform
and iOS version), L27 (memory residual).

---

## 6. Localisation and RTL

- **String Catalogs** (`.xcstrings`), one per module (app strings in the
  app; `PrivacyUI` has its own small catalog for the chip label and cover
  text). Development language English (the placeholders in screens.md),
  localisations so, nb, en. Every copy slot name in `design/screens.md`
  becomes a key. Plural variants are declared per language in the catalog
  (F-8, Somali plural categories to be confirmed with the founder; CLDR
  lists Somali with one/other, verify that Foundation applies it).
- **In-app language override.** The user picks the language inside the
  app, so the system locale is not the source of truth. A
  `LocalizationController` holds the choice, loads the matching `.lproj`
  bundle and injects `locale`, `layoutDirection` and the bundle into the
  SwiftUI environment; every string lookup goes through it. The iOS
  per-app language setting (which would send the user into iOS Settings)
  is not used, and the undocumented `AppleLanguages` defaults override is
  not used. Whether `String(localized:bundle:locale:)` resolves plurals
  and String Catalog variations correctly for a non-system locale is to be
  verified early in the implementation plan; if not, the fallback is a
  per-language table lookup in the controller.
- **Dates and numbers** are formatted with Foundation formatters using the
  chosen locale ("12 December 2026" / "12. desember 2026" / Somali form,
  P5-8). Somali locale data quality in CLDR is to be reviewed by the
  founder (section 10). Phone numbers are rendered as printed in the
  letter.
- **Direction.** `layoutDirection` derives from the chosen language via
  `Locale.Language.characterDirection`. All three MVP languages are LTR;
  the environment value is still set explicitly so that adding Arabic is
  a catalog change. Layouts use leading/trailing only; asymmetric glyphs
  (chevrons, "opens outside") are declared mirroring, symmetric ones
  (camera, phone, shield) are not.
- **Mixed direction.** The Source Quote Block, the Original Text Panel and
  the Norwegian letter-type word in parentheses are always rendered with
  `layoutDirection` forced to left-to-right and, when inline, wrapped in
  Unicode isolate characters (FSI/PDI) so a future RTL sentence does not
  reorder them. Dates and digits are isolated runs. The Redaction Chip
  inside Norwegian text carries the UI language and will be an RTL island
  inside an LTR island when Arabic arrives (P5-3); `PrivacyUI` owns that
  rendering so it is solved once.
- **Language attributes for speech.** Quoted Norwegian runs carry a
  Norwegian language attribute so VoiceOver switches voice (screens.md
  2.6, 2.9). The mechanism (an `AttributedString` language attribute versus
  a per-view accessibility language) is to be verified in SwiftUI on iOS
  17; if SwiftUI does not honour it, the quote block uses a UIKit label
  with the speech-language attribute.
- **Bundled privacy policy** in three languages as plain text resources
  rendered with `Text`, no web view, reachable from Privacy Promise and
  Settings (S6).

---

## 7. Accessibility architecture

- **Dynamic Type everywhere.** Only text styles, never point sizes.
  Spacing and icon sizes use scaled metrics. Minimum control heights (56
  pt primary, 44 pt others) are minimums that grow with text. Layouts that
  stack at accessibility sizes (Language Switcher to Option Rows,
  Thumbnail Strip to a vertical list, Icon Row icon above text) switch on
  the `dynamicTypeSize` environment at the accessibility range, not on
  measured widths. Nothing uses `lineLimit` with truncation.
- **VoiceOver grouping.** Deadline Banner plus Source Quote Block is one
  accessibility element with a combined label ("Deadline, 23 January 2027.
  From the letter: …") and the quote portion attributed Norwegian. Contact
  Block is a container whose button is the actionable child and whose quote
  is a static child. Each what-the-letter-says row with its badge is one
  element. Option Rows expose selected state and "n of total". Redaction
  Chips are separate elements with the UI language. The AI Disclosure Line
  is the first element on every result screen; Camera Primer's quiet links
  are sorted after the primary action.
- **Announcements and focus.** Blur Banner (if it exists, see P5-1), the
  Processing reassurance line, the Error Card and "Stopped. Nothing was
  saved." are posted as accessibility announcements; the Error Card also
  moves focus to its heading. No transition happens on a timer (screens.md
  rule 4).
- **Reduce Motion.** The Processing indicator keeps moving when Reduce
  Motion is on, very slowly and evenly, one crossing in about 4 s: a still bar
  looks stuck (P71, design-system 6.18). Sheet transitions follow the system.
- **Privacy Cover and VoiceOver.** The cover is a single element labelled
  with the app name; on return focus is restored to the element that had
  it, so a VoiceOver user does not lose their place after an interruption.
- **System UI.** The VisionKit scanner, the camera permission dialog, the
  `tel:` confirmation and `SFSafariViewController` bring their own
  accessibility; the app does not try to restyle them.

---

## 8. Backend proxy sketch

One page; the provider is chosen by the founder from
`docs/provider-comparison.md`. The proxy is provider-agnostic by design so
the provider can be switched behind it (PRD risk 6). What it does not check yet,
and the app does, is listed in pipeline 9.1.

- **Shape.** A single stateless HTTPS function, `POST /v1/explain`, in an
  EU/EEA region (a Norwegian host qualifies pending DPIA question 17).
  Candidate hosts: a serverless function in an EU/EEA region of a major
  cloud, or a small container on an EU/EEA or Norwegian host. The chosen
  host and any edge in front of it are processors (DPIA section 2, R-4).
- **Rules.** The proxy implements `docs/ai-pipeline.md` section 9, rules
  P1 to P17, verbatim. The bullets below restate the ones that shape the
  architecture; where this text and section 9 differ, section 9 wins.
- **Request handling (P8, P10).** Accept only `schema_version` `"1.0"`,
  `text` of 1 to 40 000 characters and `page_count` 1 to 10; a body over
  48 KB is rejected with 413 before parsing; anything else malformed with
  400; unknown fields rejected. Build the provider request from the system
  prompt and schema in pipeline sections 4 and 5, with the provider's
  zero-retention or no-logging flag set where offered and the EU/EEA
  endpoint pinned with no fallback region (P9). Do not forward any client
  header or the client IP: no `X-Forwarded-For`, `Forwarded`, `Via` or
  `True-Client-IP`, and strip any such header that arrives from a load
  balancer (P4, R-1). On the way back: parse (reject fences), validate
  against 4.1, one regeneration on failure, then a minimal valid
  low-confidence object with `schema_invalid` (never a 502 for a bad
  provider body, never the broken object); drop unknown properties; run
  section 7 verification; forbidden-pattern and URL scans; allowlist
  pairing; enforce `low ⇒ needs_human_help`. Provider responses over 64 KB
  are `schema_invalid`.
- **Response headers (P10 i, P12).** `Content-Type: application/json`,
  `Cache-Control: no-store`, `Pragma: no-cache`; no `Set-Cookie`, no
  `ETag`, nothing the client would send back.
- **Timeouts (P6).** Client total 60 s. Proxy-to-provider 45 s, one
  attempt, no retry on timeout; on provider 429 or 5xx one retry after
  1 s, then 502. Every path returns a status inside the client's window,
  so the client normally sees a code rather than its own timeout.
- **Rate limiting without device identifiers (P5).** Token bucket per
  client IP in process memory, keyed by `HMAC(salt, ip)` where the salt is
  random, generated at process start, rotated every 24 hours and never
  written down, so even the in-memory table holds no raw IP. Proposed 6
  per minute and 40 per hour (founder to adjust after TestFlight; shared
  NAT on community Wi-Fi is the known cost); 429 with `Retry-After`.
  Serverless instances do not share memory, so this is a soft limit. If a
  platform limiter is used instead, it must not persist IPs; if it cannot
  be configured that way, its retention is documented under DPIA R-3 and
  the preference is to turn its logs off rather than accept them. No
  attestation, no install token (decision 2026-12-20).
- **Idempotency and retries (P7).** None. A client "Try again" is a second
  provider call; the proxy holds nothing that could dedupe them, which is
  correct because deduping would need state. Cost of duplicates is
  accepted and watched via the request counter.
- **Logging (P2, P3, verbatim).** One structured line per request with
  exactly these fields: UTC timestamp, HTTP status, latency ms, request
  size bucket (1 KB steps), response size bucket, provider status code,
  provider latency, rate-limit decision, verification outcome counts (how
  many quotes failed, as integers), a random per-request ID generated by
  the proxy. Nothing else. **No IP address in any persisted log, raw,
  truncated or hashed** (P4-2, DPIA R-24); no headers, no body, no
  provider error text, no metric label or trace span containing any of
  them. Framework request logging is disabled explicitly, not left at
  default; error handlers log status code and byte size only. Raw logs are
  kept at most 7 days (R-3, founder to confirm); with P3 enforced they
  contain no personal data.
- **Test that proves it (P2, R-2).** In CI against a staging deployment
  with production logging configuration: send a request whose text
  contains a unique canary string and an 11-digit-like run built from one
  of the invalid test prefixes, through every path (success, provider 5xx,
  provider timeout, schema failure with a mocked provider that echoes the
  prompt in its error, rate-limited, oversized); search every log sink,
  trace store, error tracker and any CDN or WAF access log for the canary
  and the digit run. Zero hits or the release is blocked. Section 9.6.
- **Edge (P13).** Any CDN, WAF or load balancer: body inspection and body
  logging off, access logs limited to the P3 field list or disabled, EU/EEA
  region, covered by the canary test (R-4).
- **Secrets and transport (P11, P14, P16).** Provider key in the host's
  secret store, never in the image, the repository or any error path;
  rotation is a deploy. TLS 1.2 or higher, HSTS, no HTTP listener. Health
  endpoint returns status only. Certificate pinning is not proposed for
  MVP (section 10).
- **Metrics.** Request count, error rate, latency percentiles, rate-limit
  hits, verification-failure counts by reason, as aggregates only (PRD
  "Backend health"). Nothing else.
- **Change control (P17).** Any change to the prompt, schema, allowlist or
  verification code re-runs the full eval set and the canary test before
  release; the release checklist re-verifies P2 and P3 after every proxy
  change (DPIA risk R4).

---

## 9. Testing strategy

### 9.1 Redaction (unit, `Redaction` target)

Fixtures are generated at test time from the algorithm in pipeline 2.3
(random digits d1 to d9, check digits computed; prefixes whose k1 is 10
are discarded), so no literal valid number is ever checked into the
repository (decision 2026-12-20 on example ID numbers; F12;
`evals/README.md` 6.1). The 30-string recall set in `evals/README.md`
section 6 is the authority and must be covered in full; it includes at
least:

- Plain 11 digits; 6+5 with space, NBSP, narrow NBSP, tab, hyphen, en
  dash, full stop, slash, colon; 2+2+2+5; split across a line break with
  indentation on the next line; inside a sentence; two numbers on one
  line; number at the very start or end of a page; a candidate that would
  cross a page marker (must not match).
- D-numbers and H-numbers, which must pass with no special casing because
  there is no day or month range check.
- OCR confusions from the pipeline 2.2 table (O, o, Q, D for 0; I, l, |, !,
  í, ì for 1; S, s for 5; B for 8; Z, z for 2; G for 6), one to three
  substitutions, and the 8-of-11 true-digit rule, with a word such as
  "SOSIALHJELP" as a negative.
- Label rule (pipeline 2.4): 10, 11 and 12 digit-like runs that fail the
  checksum within the 40-character window on the same or previous line;
  every label in the list, with ø as o, 0 and ö; a labelled run outside
  the window stays; "KID-nummer:" does not count as a label (word
  boundary, negative control N11).
- Negatives that must not be redacted: KID numbers, 11-digit bank account
  numbers that fail the double mod-11 (eval letter L08), phone numbers with
  country code, case numbers, amounts, six-digit dates alone, unlabelled
  11-digit runs that fail mod-11 (L07).
- Invariants: the output contains no 11-digit-like run that validates; the
  count equals the number of tokens; every span points at a token, never at
  digits; the token never appears in input; redaction is idempotent; the
  report exposes only count and spans; `RedactedText` has no public
  initialiser (a compile-time test file that must fail to compile, kept as
  documentation of intent).
- Recall target: set by the founder (PRD section 6); the test fails below
  it. Precision is reported, not gated.

### 9.2 Schema (unit, `Schema` and `LetterSchema`)

Round-trip of every fixture response in `docs/ai-pipeline.md` (high,
medium, low, needs_human_help, missing deadline, non-allowlisted link,
unknown letter_type, extra fields, old schema_version); unknown enum
values fail closed and route to Low Confidence; `Validated` rejects a
deadline without a quote; history records written by the current version
decode after a schema bump via the versioned decoder.

### 9.3 Quote guard (unit, `LetterSchema`)

Driven by the shared vector file `evals/quote-normalisation-vectors.json`
(section 3.7), which the proxy repository's CI runs too. Cases: match
across a line break; a quote containing a page marker fails; typographic
versus straight quotes; en dash versus hyphen; soft hyphen and zero-width
characters removed; NFC versus NFD; case differences pass (case folding);
a quote shorter than 8 normalised characters fails; a quote that differs
by one character fails; a quote spanning a redaction token fails; a word
hyphenated across a line break fails (safe side); an absolute-deadline
quote whose parsed date does not equal `deadline` is nulled; an anchored
relative deadline recomputes from `letter_date` and is nulled unless the
letter names its own date as the start (`evals/deadline-anchor-vectors.json`); contact digits must
appear in the contact quote; an absolute deadline must be a time limit of the letter
(`evals/deadline-limit-vectors.json`); the lengths in the AI's own texts
(`evals/explanation-length-vectors.json`). The same quote vectors serve every `*_source_quote`
field.

### 9.4 No disk write on the default path (integration, on device and simulator)

With history off: snapshot the app container (every file path, size and
modification date, plus `URLCache.shared.currentDiskUsage`); run the full
pipeline on fixture pages through a mocked proxy returning a fixture
response; render Result; tap Done; snapshot again and assert the only
differences are the expected `UserDefaults` keys. Run once on a real
device after a real VisionKit scan to catch system temporaries (L21).
Repeat with the explain task cancelled mid-flight and with a service
error.

### 9.5 Storage attributes (unit, `SecureStore`)

After saving one record: the directory and every file report
`isExcludedFromBackup` true and `protectionKey` complete; the index holds
only the list-row fields; `deleteAll` leaves no directory; after
`purgeEverything` the container contains no app-written files and the
`UserDefaults` domain is empty.

### 9.6 No body in proxy logs (CI, proxy repository)

As described in section 8: canary string and an invalid 11-digit run in the
request; success and error paths; assert absence in all captured output.
Runs on every proxy change.

### 9.7 No content in app logs (integration)

Run the pipeline on fixtures with a canary string in the recognised text
while collecting the process's `OSLogStore` entries; assert the canary and
the fixture's redacted number appear in no entry. Run in release
configuration.

The results of UI tests no longer keep the texts of the screen: the app's log is off
in every UI test that starts the app through `XCUIApplication.brevhjelp(...)`, and
`tools/app-tests.sh` collects no diagnostics after a failure (Task 19-2).

### 9.8 Manual release checklist (device)

Privacy Cover visible in the app switcher from every covered screen,
including after an incoming call and after Control Centre; no letter text
in Spotlight after saving a record; History folder absent from the Files
app; airplane-mode OCR succeeds; a scan leaves tmp/ empty; the Camera
Denied deep link opens the app's Settings page; the `tel:` confirmation
shows the number; the official link opens in `SFSafariViewController`.

---

## 10. Open questions for the founder

1. **Minimum iOS version (PRD Q21, risk 16).** This document assumes iOS 17
   (the architecture brief says 17+), which covers iPhone XS/XR (2018) and
   later. Supporting iOS 16 (iPhone 8/X) is feasible at modest cost: a
   different observation API and a different announcement API, nothing in
   the core. Do you know what phones your first users carry?
2. **iPad.** Non-goal 19 excludes an iPad-specific version. Should the app
   be iPhone-only in the App Store, or run on iPad in iPhone-compatibility
   mode? Recommendation: iPhone-only for MVP, so no layout is untested.
3. **Core package location.** Same repository as the app as a local
   package, extracted to its own repository when Egenkontroll starts
   (recommended), or a separate repository from day one?
4. **Package working name.** `DocumentCore` is proposed so Egenkontroll
   does not import a Brevhjelp-branded module. Any preference?
5. **H-numbers.** They are removed automatically because the checksum has
   no day or month range check (pipeline 2.1); nothing to add. The
   remaining question is DPIA legal question 20: does the Privacy Promise
   sentence "ID numbers are removed on your phone" still describe D- and
   H-numbers and the label rule? The privacy reviewer thinks yes.
6. **R-18 label rule.** The pipeline adopts removal of any labelled 10 to
   12 digit run that fails the checksum as a working assumption (its
   question 1). **Confirmed by the founder, 2026-12-21.**
7. **Face ID gate on History (R-19).** Wanted in MVP?
8. **Official links.** This document proposes `SFSafariViewController`
   (the user stays anchored, "Done" returns) over handing off to Safari.
   Both satisfy the privacy review. Agree?
9. **Somali locale data.** Foundation's Somali date and number formats come
   from CLDR; you should review how a date renders before Phase 6 locks the
   format (P5-8).
10. **Certificate pinning.** Not proposed for MVP (it adds an operational
    failure mode when certificates rotate and ATS already enforces TLS).
    Confirm, or ask for it.

### Items for the Gate 6 implementation plan

- Verify list from section 12 as the first sprint's spike tasks, each with
  a device test and a fallback already named here.
- Decide project handling for the frozen template (regenerate versus
  adapt); the SwiftData model is not reused either way.
- Package manifest encoding the dependency graph in section 2.1, with a
  CI check that `ExplainClient` and `SecureStore` link neither Vision nor
  VisionKit.
- Build-phase grep for `print(` and direct `Logger` use in core targets.
- Swift 6 language mode with strict concurrency for the package.
- Allowlist data format and the per-sender contact field (Q18).
- Test targets per section 9 and the device checklist in 9.8.
- Proxy repository skeleton with the canary test before any provider code.
- String Catalog keys generated from the copy-slot tables in
  `design/screens.md`.

---

## 11. Items defined in `docs/ai-pipeline.md` that this architecture implements

The pipeline document is the specification for each item below; this
document follows it and is corrected if the two ever differ (decision
2026-12-20).

| Item | Where specified | Used by |
|---|---|---|
| Request | pipeline 3.2: `{schema_version: "1.0", text (1 to 40 000 chars), page_count (1 to 10)}`; headers `Accept-Language: *`, `User-Agent: Brevhjelp/1`; `ui_language` removed (3.1); client limits and "too little text" thresholds | `ExplainClient`, `Recognition`, `Capture`, proxy |
| Response schema | pipeline 4.1 (JSON Schema draft 2020-12): per-field source quotes, `deadline_basis`, `what_to_do[]` with three-language text and quotes, `uncertain_fields`, `confidence_reasons`, `needs_human_help`, `schema_version` | `LetterSchema` |
| Redaction algorithm and token | pipeline 2: candidates and confusables 2.2, mod-11 2.3, label rule 2.4, token `[ID number removed]` and the `{redacted_text, count, spans}` output 2.5, accepted limits 2.6 | `Redaction`, `PrivacyUI` |
| Page-marker literal | pipeline 3.2 (`— Page n —`); never crossed by a candidate (2.2); never inside a quote (7.2) | `Recognition`, `QuoteGuard` |
| Quote normalisation and verification, schema-failure behaviour | pipeline 7.1, 7.2, 7.3; shared vectors in `evals/quote-normalisation-vectors.json` (to be created) | `LetterSchema.QuoteGuard`, `ExplainClient` |
| Confidence routing | pipeline 8 | `LetterSchema.ResultRouting` |
| Proxy rules | pipeline 9, P1 to P17 | proxy (section 8) |
| Allowlist shape and sender pairing | pipeline 6 | `LetterSchema.AllowlistGuard` |
| Fixture set | `evals/README.md`; `evals/letters/` L01 to L20; recall set in README section 6 | sections 9.1 to 9.4 |
| Provider | `docs/provider-comparison.md`, verified per DPIA V1 to V11; model IDs pinned to the non-retention class and retention mode `none` (P4-8, DPIA R-21) | proxy, Privacy Promise copy |

---

## 12. "Verify" list

Apple behaviours this document relies on and has not confirmed on a
device. Each becomes a spike in the implementation plan.

| # | Claim | If false |
|---|---|---|
| V-A | `VNDocumentCameraViewController` allows no custom overlay and no per-capture callback; it returns all pages at once (P5-1). This document assumes it is true and adopts the single post-scan Multi-page prompt. | Restore the per-capture prompt and Blur Banner from screens.md 2.5 |
| V-B | VisionKit's document camera writes nothing to Photos or to the app container | Purge on launch and Delete all data; update L20/L21 |
| V-C | `VNRecognizeTextRequest` is on-device only, with no cloud option and no network use (R-5); evidenced per DPIA R-27: documentation citation, airplane-mode OCR test, network-observation run, repeated per supported iOS major at each release | Reconsider OCR; this would be a blocker for G1 |
| V-D | Vision supports Norwegian bokmål; whether nynorsk is a separate supported recognition language | Rely on bokmål plus language correction; evals include a nynorsk sample |
| V-E | `isExcludedFromBackup` on a directory covers files created later inside it | Set it per file (already planned) |
| V-F | A Privacy Cover applied on `scenePhase == .inactive` is in place before iOS captures the switcher snapshot, in all interruption cases | Use a UIKit `willResignActive` hook and an overlay window; add `ignoreSnapshotOnNextApplicationLaunch` |
| V-G | `URLSessionTask.countOfBytesSent` is 0 for every failure before transmission and non-zero once any body byte has left, so it can be the criterion for the offline sentence (3.6, DPIA R-26) | If the counter proves unreliable on a supported iOS version, the offline sentence is not shown at all and every failure uses the service sentence |
| V-H | String Catalogs resolve plurals and variations for an in-app locale override via `String(localized:bundle:locale:)` | Per-language lookup table in `LocalizationController` |
| V-I | Foundation applies Somali (so) plural rules and date formats | Hand-written plural handling for Somali; founder-approved date format string |
| V-J | SwiftUI honours a language attribute on a text run for VoiceOver pronunciation | UIKit label with the speech-language attribute for quote blocks |
| V-K | iOS does not page app memory to disk | Record as accepted residual; no further control available |
| V-L | `Logger` treats interpolated dynamic values as private by default in release builds | Facade already prevents interpolation; confirm nothing marks them public |
| V-M | `openSettingsURLString` opens the app's own Settings page on the minimum supported iOS version | Camera Denied manual-steps variant (already specified) |
