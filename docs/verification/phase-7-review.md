# Phase 7 review (independent reviewer, final whole-branch review)

Branch `phase-7`, range `6407044..fd82429` (19 commits). Reviewed against `docs/plans/phase-7.md` (Global Constraints and Review Focus binding), `docs/implementation-plan.md` Phase 7 and sections 4–5, `docs/architecture.md` 2.1, 2.2, 3.3, 3.6, 3.7, 5 (L1, L2, L14), 9, 12, `docs/ai-pipeline.md` 2.5, 3.2, 4.1, 7.1–7.3, the controller ledger (rulings R1–R16) and `docs/verification/phase-7-claims.md`. Read-only. The Swift suites were not rerun (the controller asked me not to); results for those come from the claims.

## Cheap checks I re-ran (2026-12-20, HEAD fd82429)

| Command | Result |
|---|---|
| `python3 -m unittest discover -s tools/tests` | `Ran 31 tests` / `OK` |
| `python3 tools/check_architecture.py` | `architecture OK` |
| `python3 tools/gen_strings.py --check` | exit 0 |
| `python3 tools/sync_fixtures.py --check` | `fixtures in sync (20 files)`; `diff -r evals/letters DocumentCore/Tests/LetterSchemaTests/Letters` is empty |
| `python3 -m unittest evals/tools/test_normalise.py` | `OK` (22 vectors) |
| `xcodegen generate` then `git diff --quiet` | no change: the committed project is exactly what `project.yml` generates |
| Legacy template | all 10 files under `legacy/xcode-template/` have the same blob hashes as at `6407044` (moved, not edited) |
| Data check on `strings.md` (ad-hoc script using `gen_strings.parse_markdown`) | 213 rows → 211 keys; no duplicate keys, no placeholder mismatch between en/nb/so, no `%` in any value, both plural keys have one + other |
| Fixture edge coverage (grep over `evals/letters`) | `domain: null` (L10–L12, L18–L20), `deadline_basis: null` (L05, L09, L17, L18, L20), `relative_unanchored` (L01, L13), `relative_anchored` (L02, L14, L19), `what_to_do: []` and `sender: null` and `confidence: low` (L20), `nn` (L10) all present |

## Strengths

- **Dependency graph is single-sourced and checked.** `DocumentCore/Package.swift` derives products, targets and test targets from one `edges` table that matches architecture 2.1 exactly, and `tools/check_architecture.py` checks missing edges, extra edges, unknown targets and test targets that reach beyond their own target.
- **The import check is stricter than the plan required, and the spec justifies it (R8).** It catches access-modified imports (`public import`), `@_spi(...)` imports, attribute and kind imports, and indented imports, and each form has a test (Review Focus 3).
- **Fail-closed decoding is done properly.** `LetterExplanation` uses `decode(T?.self)` for every required-but-nullable key, so a missing key throws instead of silently becoming nil, and `missingNullableKeyFails` pins this. The explicit-null encoder (R10) means the round trip preserves key presence. `OfficialLink.domain` is optional, which follows schema 4.1 (`domain` is nullable) rather than the plan's looser interface line. That is correct.
- **Fixtures stay single-sourced.** `evals/letters` remains the only source. `sync_fixtures.py --check` runs in CI and catches missing, differing and stale copies.
- **The normaliser follows pipeline 7.1 literally.** It implements the spec exactly, including its awkward step order, and it pins that behaviour with explicit vectors (`zero-width-between-spaces-order`, `zero-width-after-trim-order`) instead of quietly "fixing" the spec. The resulting spec issue is raised as an open item.
- **The catalog generator keeps strings.md as the source and fails loudly.** It refuses unparseable rows, expands shorthand rows (R11) without editing the founder-owned `strings.md`, matches Xcode's JSON formatting, and has a drift check in CI.
- **SpikeLab is isolated.** It is a separate target with no target dependency from `Brevhjelp`. ATS `NSAllowsLocalNetworking` and `NSLocalNetworkUsageDescription` exist only in SpikeLab. Logger appears only in `LoggerSpike.swift` (R14). Scanned images stay in memory. The only disk write is the dummy file in `BackupFlagSpike`. The network spike sends a fixed 1 KB of `x` to an address the founder types in. No real personal data, ID numbers or secrets appear anywhere.
- **The spike document is honest.** It separates simulator observations from device evidence everywhere, and it does not overclaim V-H after the R15 fix round.

## Findings

No Critical findings.

### Important

**I1. The V-B method skips the code path the app will actually use.** `SpikeLab/Spikes/CaptureSpike.swift:16-20` and `:149` (`retainImages` defaults to false, so `scan.imageOfPage(at:)` is never called in S1). `SpikeLab/Spikes/OCRSpike.swift:24, :83` does read the images, but it takes no container snapshot (its `onDismiss` calls `runScanned`, not `dismissed()`).
- *Failure scenario:* VisionKit materialises page images, or caches them under `tmp/` or `Library/Caches`, only when `imageOfPage` or `.cgImage` is called. S1 then shows an empty diff, V-B is recorded as true, and the production flow (which always reads the images, architecture 3.8 and 9.4 / L21) writes letter photos to the container unnoticed.
- *Fix:* Give S1 a second button, "Scan, read every page image, then snapshot". It should construct a `CaptureModel(retainImages: true)`, call `.cgImage` on each image as OCR would, and then run the same immediate and +2 s diffs. Record both variants in V-B and make the images-read variant the decisive one.

**I2. The V-G checklist cannot falsify the safety-critical half of the claim, and it calls the wrong case decisive.** `docs/verification/phase-7-spikes.md:116`; `SpikeLab/Spikes/BytesSentSpike.swift:44` (1 KB body); `tools/spike_server.py:4-7` (no partial-read mode).
- The risky misclassification is this: body bytes left the phone, but `countOfBytesSent == 0` and the error is in the offline list (architecture 3.6), so the app wrongly says "has not left your phone".
- Case (a), airplane mode before connecting, can only confirm the harmless half, 0 bytes when nothing could be sent. Case (c) sends a 1 KB body in the same write as the headers, so it never exercises a partial upload.
- *Failure scenario:* when the network drops mid-upload of a 40 000-character letter (about 80 KB or more), the counter lags or reports 0 with `-1009`. V-G is still recorded as true, and users see the false offline sentence.
- *Fix:*
  - Add a `--mode slow-read` to `spike_server.py`: read 1 KB per second, then close.
  - Add a case (d) with a ≥ 1 MB dummy body, where the founder turns on airplane mode mid-upload. It passes only if `countOfBytesSent > 0` or the error is outside the offline list.
  - Reword line 116: (a) and (d) are both required.
  - Note in V-G that HTTPS, HTTP/2 and HTTP/3 behaviour against the real proxy is re-checked in Phase 9 against staging, and add that to the Phase 9 plan.

**I3. V-I (Somali plural rules) and the plural half of V-H cannot be observed.** `SpikeLab/SpikePlurals.xcstrings` and `App/Resources/Localizable.xcstrings` key `redact.count.some`: the `so` one/other values are identical (`Waxaan saarnay %lld lambar aqoonsi.`), and so are the `nb` values (`Vi fjernet %lld ID-nummer.`). `docs/verification/phase-7-spikes.md:157` already shows identical output for n = 0, 1, 2.
- *Failure scenario:* the founder marks V-I true even though Foundation might be applying the `other` (or the en) rule for Somali. The device run cannot tell the two apart.
- *Fix:* in the spike-only `SpikePlurals.xcstrings`, give `so` and `nb` tagged variants, for example `[one] %lld` and `[other] %lld`. These are test markers, not copy, so no founder approval is involved, and the app catalog stays untouched. Expected per CLDR: `so` uses one for n = 1 and other for 0 and 2. For nb, the existing `multipage.count` (`side` / `sider`) also discriminates. Add both lines to the V-H and V-I checklists.

**I4. The V-F checklist mixes up two different kinds of evidence and leaves out the case the architecture flags as risky.** `docs/verification/phase-7-spikes.md:94-98`; architecture L14.
- The checklist says "for each of … Control Centre, Notification Centre, an incoming call: open the app switcher and screenshot SpikeLab's card". You cannot open the switcher from Control Centre, and once Control Centre closes the app is active again. The card therefore only ever shows the switcher gesture, so three of the five cases produce no evidence of their own.
- The slow swipe-up from the home indicator (L14: resign-active and snapshot in quick succession) is not listed.
- *Fix:* rewrite the checklist case by case:
  - **Home swipe:** from the Home Screen, open the switcher and screenshot the card (this is the snapshot stored on disk).
  - **Slow swipe-up, pausing halfway:** screenshot the card.
  - **Control Centre, Notification Centre, and an incoming-call banner or full-screen call:** take a device screenshot while the overlay is showing (this shows live visibility behind the blur). Then go Home and screenshot the switcher card.
  - **Optional:** relaunch from cold and note whether the stored snapshot flashes (`ignoreSnapshotOnNextApplicationLaunch`).

**I5. V-M has no precondition, so a false verdict is likely for the wrong reason.** `docs/verification/phase-7-spikes.md:206-217`.
- The simulator run (top-level Settings opened) was made before SpikeLab had requested any permission. Whether an app has its own Settings page at that point depends on iOS version and on whether the app has anything to show there. The production case is Camera Denied, where the camera permission has already been asked and refused.
- *Failure scenario:* the founder runs S5 before S1 and sees the top-level list. V-M is recorded false, and the deep link is replaced by the manual-steps variant for no reason.
- *Fix:* add a precondition: run S1 first and deny camera access when asked (or deny it in Settings), then tap the link. Because the claim names the minimum iOS version (17) and the founder's iPhone is probably newer, also run the iOS 17 simulator runtime as secondary evidence, and state which iOS version the verdict covers.

**I6. The founder's device run has no setup section, and the obvious way to sign the app breaks the generated project.** `project.yml:22, :40` (placeholder bundle ids, R2; no `DEVELOPMENT_TEAM`); `docs/verification/phase-7-spikes.md:1-24`.
- Setting the team or bundle id in Xcode's Signing tab edits the generated `project.pbxproj`. The next `xcodegen generate` then wipes the change, and the founder's team id may get committed.
- Xcode 27 will also offer "Update to recommended settings" (`LastUpgradeCheck = 1600`), which changes the generated file further.
- The checklist also never mentions Developer Mode or trusting the developer profile, both required to run a personal-team build on iOS 16 and later.
- *Fix:* add a "Before you start" section to `phase-7-spikes.md` covering:
  - The real bundle id goes in `project.yml`.
  - The team goes in a git-ignored `Signing.xcconfig`, referenced through `configFiles` in `project.yml`.
  - Run `xcodegen generate`.
  - Decline the recommended-settings prompt.
  - Enable Developer Mode on the iPhone, and trust the profile under Settings > General > VPN & Device Management.
  - Do not commit a changed `project.pbxproj` unless it was regenerated.

**I7. Three Apple documentation citations are still missing. They are Claude's job, not the founder's.** `docs/verification/phase-7-spikes.md:57` (V-C part c), `:84` (V-E), `:182` (V-K, which is documentation-only by design).
- Plan Task 9 step 2(c) and Task 11 step 3 assign these to Claude. Gate 7 requires V-E and V-K to have a documented basis, and DPIA R-27 makes the citation one of the three parts of V-C evidence.
- *Fix:* fetch and cite the Apple pages:
  - **V-C:** the Vision text-recognition documentation.
  - **V-E:** `URLResourceValues.isExcludedFromBackup` and the file-system / iCloud backup guidance.
  - **V-K:** the virtual-memory documentation stating that iOS writes no anonymous memory to a backing store.
- For V-K, note the iPadOS exception: memory swap exists on M-series iPads, which matters only if the app can run on iPad (see M8).

**I8. The shared vector file has no quote/text pass/fail pairs, which architecture 3.7 requires, and its format is frozen in a way that leaves no room for them.** `docs/architecture.md:436` ("…plus quote/text pairs with expected pass or fail", P4-5); `evals/tools/test_normalise.py:37` asserts each entry's keys are exactly `{id, input, expected, rule}`, in a top-level list.
- *Failure scenario:* in Phase 8 and Phase 9 the Swift `QuoteGuard` and the proxy agree on normalisation but drift on the 7.2 check itself. Examples: the minimum length of 8, a quote crossing a page marker, a quote spanning `[ID number removed]` (which must fail, per privacy review P4 answer 2), a repaired hyphenated word. Adding the pairs then means changing the frozen file shape in both repositories.
- *Fix (either one):*
  - Add a sibling `evals/quote-check-vectors.json` now (`{id, text, quote, expected: "pass"|"fail", reason}`) with about 8 pairs, plus a `check(text, quote)` reference in `normalise.py` and a test for it.
  - Or record a decision that the check vectors land in Phase 8 in that sibling file, with the format fixed now, so the normalisation file never needs to change shape.

**I9. The frozen `RedactedText` lacks the count-only descriptions that architecture 3.3 requires.** `DocumentCore/Sources/Redaction/RedactedText.swift:3`; `docs/architecture.md:269` (`RedactedText` "implement[s] `CustomStringConvertible` and `CustomDebugStringConvertible` to return counts only"), referenced by leak-audit L1 ("sensitive types describe as counts").
- *Failure scenario:* any `"\(redacted)"`, `String(describing:)`, `dump()` or test-failure message prints `RedactedText(value: "<the whole letter>")`. This is the C-9 mitigation the architecture relies on, and it is missing from a type the phase calls frozen.
- *Fix:* add `CustomStringConvertible`, `CustomDebugStringConvertible` and `CustomReflectable` conformances returning `RedactedText(characters: n)`, plus a test asserting that the description does not contain the value. This is additive, about 15 lines.

### Minor

- **M1. The log check misses several logging forms.** `tools/check_architecture.py:43`: it misses `NSLog(` (named in leak-audit L1, `docs/architecture.md:567`), `debugPrint(`, `dump(`, `print (` with a space, and `Logger.init(`.
  - *Fix:* use `\b(print|debugPrint|dump|NSLog|os_log)\s*\(|\bLogger(\.init)?\s*\(`, plus one test per form.
  - *When:* fix before Gate 7, in the same commit as deferred minor T3-b.
- **M2. The "cannot link Vision" guarantee is enforced by CI, not by the compiler.** The graph gives ExplainClient → Redaction → Recognition → Capture. SwiftPM lets a target import any module in its dependency closure, so the claim in `docs/architecture.md:264` (such an overload "cannot be written without changing the dependency graph") does not hold. What actually stops it is the CI import rule. Also, `implementation-plan.md:91` and `architecture.md:931` ask for a check that ExplainClient "link[s] neither Vision nor VisionKit". Once Phase 8 makes `Recognition` import Vision, that check cannot pass with this graph.
  - *Fix:* record a decision that the import rule is the control. Or move the text model and `PageMarker` into a Vision-free target so that Redaction no longer depends on Recognition.
  - *When:* decide before Phase 8 (ios-architect).
- **M3. The 7.3 client fallback object cannot be represented as a `LetterExplanation`.** Pipeline 7.3 and architecture 3.6 say "every other field null or empty", but `summarySo`, `summaryNbEasy`, `summaryEn`, `senderKey`, `letterType` and `originalLanguageDetected` are non-optional (`LetterExplanation.swift:180-203`), as schema 4.1 requires.
  - *Fix:* model the substitute as a separate outcome case (for example `enum ExplainOutcome { case explained(LetterExplanation), case schemaInvalid }`) and record the spec clarification.
  - *When:* defer to Phase 9.
- **M4. `StrictDecoder` is a plain `JSONDecoder`, so unknown keys are accepted.** Schema 4.1 says `additionalProperties: false` at every level. `schema_version` is decoded as any string. Architecture 9.2 lists an "extra fields" fixture without saying what should happen to it.
  - *Fix:* decide in Phase 9 whether `Validated` rejects unknown keys on the client (the proxy already drops them, architecture 3.5).
  - *When:* defer to Phase 9, together with deferred minor T5-a (the "StrictDecoder" name).
- **M5. The catalog generator silently accepts some bad input** (`tools/gen_strings.py:153-182`):
  - A duplicate non-plural key keeps `rs[0]` and silently drops the other row.
  - Placeholder sets are not compared across en/nb/so, so a Somali `{sendr}` typo becomes an extra positional argument.
  - A plural key with only `(one)` is accepted.
  - Today's data is clean (see the table above).
  - *Fix:* raise an error for each case.
  - *When:* defer to Phase 10.
- **M6. Xcode could rewrite the generated catalog.** `App/Resources/Localizable.xcstrings` is also a SpikeLab resource (`project.yml:33`). If Swift string extraction is on (Xcode's recommended settings turn on `SWIFT_EMIT_LOC_STRINGS`), an IDE build merges `RootView`'s and every SpikeLab `Text("…")` literal into the generated app catalog. `gen_strings.py --check` then fails.
  - *Fix:* set `SWIFT_EMIT_LOC_STRINGS: NO` explicitly for both targets in `project.yml`, and add a CI step `xcodegen generate && git diff --exit-code` (it needs `brew install xcodegen` on the runner).
  - *When:* do the setting with I6 before the device run; the CI step can wait until Phase 10.
- **M7. No shared schemes are committed.** CI relies on `xcodebuild` auto-creating the `Brevhjelp` scheme.
  - *Fix:* add `schemes:` (or `scheme:` on the targets) in `project.yml`.
  - *When:* fix before Gate 7 only if the first CI run fails on the scheme; otherwise Phase 10.
- **M8. The decision "iPhone only, no iPad compatibility mode" (`docs/decisions.md:91`) is not enforced.** `TARGETED_DEVICE_FAMILY = 1` still lets the App Store install the app on iPad in compatibility mode, and on Apple-silicon Macs unless that is turned off in App Store Connect. On those devices, the iPhone-only evidence for V-B, V-F, V-K and the backup behaviour does not carry over.
  - *Fix:* record how the decision is enforced (`UIRequiredDeviceCapabilities` and the App Store Connect "Mac" and "iPad" availability settings).
  - *When:* record the decision now; implement in Phase 13/14.
- **M9. The V-L checklist can produce no evidence at all** (`phase-7-spikes.md:192-197`).
  - Console.app hides `.info` messages unless "Action > Include Info Messages" is on, so the founder may see nothing.
  - "No debugger" should say: launch from the Home Screen after installing.
  - The claim holds for strings and objects only, because `Logger` interpolations of integers and Bools are public by default. Record that, since the facade will log counts.
  - *Fix:* update the checklist, or change the spike to `.notice`.
  - *When:* fix before Gate 7.
- **M10. The V-C network observation only covers the SpikeLab process.** Instruments sees the app process, not system daemons.
  - *Fix:* strengthen the evidence with a whole-device capture (`rvictl -s <UDID>` then `tcpdump -i rvi0` on the Mac during the OCR run), and record whether the OCR text is byte-identical online and in airplane mode.
  - *When:* fix before Gate 7 (checklist text only).
- **M11. The V-J checklist does not check that a Norwegian VoiceOver voice is available** (Settings > Accessibility > VoiceOver > Speech). Without one, "not Norwegian" is ambiguous. If the SDK offers a speech-language attribute in the accessibility attribute scope, test it as a second line before falling back to UIKit.
  - *When:* fix before Gate 7 (checklist).
- **M12. The V-A callback count cannot falsify the claim.** The delegate protocol has three methods, and the controller is dismissed after the first callback, so the count is structurally 1. The real evidence is the SDK surface (no overlay or per-page API) and the founder's look at the camera UI.
  - *Fix:* say so in the V-A method and cite the delegate protocol.
  - *When:* fix before Gate 7 (doc).
- **M13. The two vectors that pin the zero-width order question must be settled before Phase 8 copies them into Swift tests** (`zero-width-between-spaces-order`, `zero-width-after-trim-order`). This is already listed as the open ai-pipeline 7.1 item.
  - *Fix:* the founder and ai-pipeline-designer decide at Gate 7; if 7.1 changes, update both vectors and `normalise.py` in one commit.
  - *When:* decide at Gate 7, before Phase 8.
- **M14. Contract-level rulings are not in `docs/decisions.md`.** CLAUDE.md says "Record every decision". Missing:
  - R10: explicit-null encoding, `Codable` kept for history.
  - R8: import regex widened beyond the plan.
  - `OfficialLink.domain` is optional per 4.1, a deviation from the plan's interface line.
  - *When:* fix before Gate 7 (rows).

## Deferred-minor triage (controller ledger)

| Ledger minor | Triage |
|---|---|
| T3 exemption `tools/tests/` is a prefix | **Fix before Gate 7.** One line (exempt only `tools/tests/test_check_architecture.py`); bundle with M1 |
| T3 `strip_comment` naive on `//` inside strings; `print (` missed | `print (`: **fix before Gate 7** with M1. `//` inside strings: **defer to Phase 8**, when real core code arrives (false negatives need a string literal containing `//` on the same line) |
| T3 ci.yml: read-only permissions, pin Xcode, push + PR double runs | `permissions: contents: read` and pinning Xcode (`maxim-lobanov/setup-xcode` or `xcode-select` to a named version): **fix before Gate 7**, because Gate 7's CI-green criterion depends on a stable runner. Double runs: **defer to Phase 9** (harmless) |
| T3 no tests for Schema ONLY_FOUNDATION, missing-edge, unknown-target branches | **Defer to Phase 8** (Schema gets code then; add the tests first) |
| T3 first CI run with `--strict` lint may surface findings | **Fix before Gate 7** if the founder's push is red; nothing to do otherwise |
| T4 leading zeros / Int overflow in page numbers; `literal(page:)` accepts 0 or negatives | **Defer to Phase 8.** The Recognition joiner should add `precondition(page >= 1)` and a doc comment; with a 10-page hard cap, overflow is unreachable |
| T5 no public memberwise init; StrictDecoder name | Init: **defer to Phase 8, but needed at its start.** Because `init(from:)` is declared in the struct body, there is no implicit memberwise init even inside `LetterSchema`, so `QuoteGuard` cannot build a corrected value without one. Name: **defer to Phase 9** (with M4) |
| T5 round-trip test does not compare encoded keys with the fixture's keys | **Defer to Phase 9 (low value).** The strict decoder already fails on any missing required key in the re-decode, so only extra keys are unchecked |
| T6 Swift QuoteGuard needs full case folding; vectors for ẞ and final sigma | **Defer to Phase 8**, as ruled. Add the vectors `ẞ` (U+1E9E) → `ss` and `ΣΑΣ` → `σασ` at the start of Phase 8 (additive, no format change) |
| T7 `system.ios_allow_word` SO value is an editorial note | **Defer to Phase 10**, as ruled |
| T8 ContainerSnapshot records regular files only; root resolved twice | **Close.** The V-B method text now says directories and symlinks are not recorded; resolving the root twice is harmless in a throwaway spike |
| T8 V-B wording "every regular file (only) under the" | **Fix before Gate 7** (`phase-7-spikes.md:20`; the founder reads it) |
| T9 `onDismiss` re-runs OCR on stale images after cancel; `try?` masks a `supportedRecognitionLanguages` failure as "NO"; simulator iOS version not recorded | **All fix before Gate 7.** They distort the founder's V-C and V-D readings (`OCRSpike.swift:83`, `:182`; `phase-7-spikes.md:71`) |
| T10 spike_server tests cover parsing only | **Defer** (never shipped). Revisit only if I2's `slow-read` mode is added, then add one socket test |
| T10 `<mac-ip>` placeholder gives a DNS error | **Fix before Gate 7.** Default to an empty field and refuse to run (c) or (d) until an address is typed (`BytesSentSpike.swift:38`) |
| T10 SwiftUI cover inside a pushed view leaves the nav title visible | **Defer to Phase 8/10**, as ruled: the real Privacy Cover is root-level |
| T10 V-G case (a) paragraph indentation may break list rendering | **Fix before Gate 7** together with the I2 rewrite of that paragraph |

## Declined to judge

- Somali wording, Somali date format and number grouping: founder only (CLAUDE.md).
- Swift test results (25 Swift Testing tests): not rerun, as instructed; I rely on the claims' run.
- GitHub Actions behaviour (runner Xcode version, scheme auto-creation, `swift format` availability): no run exists until the founder pushes.
- Apple runtime behaviours themselves (V-A to V-M verdicts): need the device.
- Whether Xcode 27 turns on `SWIFT_EMIT_LOC_STRINGS` by default for an XcodeGen project: not verified, so M6 is stated conditionally.
- Whether future SwiftPM toolchains will forbid implicit transitive imports (it would change M2's analysis): uncertain, so not graded.
- DPIA and legal adequacy of the spike evidence standard: privacy-reviewer and founder.

## Verdict

**Yes, with fixes.**

The foundations are sound. The project is reproducibly generated, the graph and import checks work, the frozen schema contract is correct against 4.1, and every Review Focus item is pinned by a test.

Before the founder's device run, and so before Gate 7 verification, the spike methods need these fixes so that each V-item can actually produce decisive evidence:
- I1 (V-B production path)
- I2 (V-G partial-upload case)
- I3 (V-I plural discrimination)
- I4 (V-F per-case evidence)
- I5 (V-M precondition)
- I6 (device setup)

Also before Gate 7:
- I7 (citations)
- I8 (quote-check vectors, or the decision deferring them)
- I9 (`RedactedText` descriptions)
- the "fix before Gate 7" minors above

None of these needs a rewrite of the delivered code.
