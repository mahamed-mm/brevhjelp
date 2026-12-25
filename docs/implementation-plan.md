# Brevhjelp — Implementation, testing and verification plan (Phases 7–14)

**Status: PROPOSED. Nothing in this document starts until the founder replies
"APPROVED — START BUILD" after Gate 6** (CLAUDE.md working rules). Gate 6
(final design approval) is still open: the Figma design is NOT YET APPROVED
(`docs/archive/figma-verification-pass3.md`). This plan is the "implementation plan
first" that CLAUDE.md requires before any code.

Date: 2026-12-20. Sources: `docs/architecture.md` (modules, tests, verify
list), `docs/ai-pipeline.md` (schema, prompt, proxy rules P1–P17),
`evals/README.md` (letters L01–L20, recall set, pass criteria),
`docs/prd.md` (MVP scope, success measures), `docs/dpia-draft.md`
(requirements register, provider checks V1–V11),
`docs/provider-comparison.md`, `design/screens.md`,
`design/design-system.md`, the Figma file (pages 01 and 02).

---

## 1. The plan, restated

**What gets built.** The MVP in `docs/prd.md` section 4 (features 1–23):

- **App:** an iPhone app in SwiftUI.
- **Shared Swift package (`DocumentCore`):** reused later by Egenkontroll.
- **Proxy:** one stateless EU/EEA backend that holds the AI key.
- **Eval harness:** runs the 20 synthetic letters.

**In what order.** Risk first:

1. Prove the Apple behaviours the privacy promises rest on (on-device OCR, no disk writes, snapshot cover).
2. Build the on-device core with tests, then the proxy.
3. Build the screens against a mock proxy, then join everything.
4. Measure everything (evals, privacy, accessibility, Somali).
5. Then TestFlight, then release.

**How we know it is right.** The same three roles as the design work:

- **Creator** builds.
- **Reviewer** finds concrete issues independently.
- **Verifier** checks the findings and the work against fixed criteria, and reports passed / failed / not verifiable.

Every phase ends with a written verification report, a summary, open questions and a STOP until the founder replies "APPROVED".

**What does not change.** The eight guardrails, "explain, never advise", Schema 1.0, the request payload `{schema_version, text, page_count}`, the allowlist, and the founder's sole approval of Somali copy.

---

## 2. Assumptions (correct me where wrong)

1. **Platform.** iOS 17+, iPhone only (architecture Q1, Q2), SwiftUI, Swift 6 language mode with strict concurrency in the package.
2. **Repository.** One repository: the app, `DocumentCore` as a local Swift package, `proxy/`, and `evals/` tooling. The core is extracted to its own repository only when Egenkontroll starts (architecture Q3).
3. **Xcode template.** The frozen template is **regenerated**, not adapted. The SwiftData model is not reused (architecture "Items for the Gate 6 plan"). The old files stay in git history.
4. **Provider is a blocker.** Phase 9 cannot start until the founder chooses a provider route and signs its DPA (decision log 2026-12-20, "Provider NOT yet chosen"). Phases 7, 8 and 10 run against a mock.
5. **Proxy host.** A serverless function or small container in an EU/EEA (or Norwegian) region; chosen in Phase 9 with the provider.
6. **Dependencies.** No third-party code in `DocumentCore` or the app unless a gate approves it (smaller audit surface, no analytics SDKs). Test-only dependencies, such as a snapshot-testing library, are proposed in Phase 7 and need founder approval.
7. **CI.** GitHub Actions on macOS runners for app and package tests, and Linux for the proxy. No secrets in the repository; the provider key lives only in the proxy host's secret store.
8. **Git.** Claude stages and commits at the end of each coherent step and writes the messages. The founder pushes, because Claude's push is denied in the founder's settings.
9. **Design source.** Figma pages 01 and 02 plus `design/screens.md` are the UI contract. Screens are implemented with the Figma MCP design-to-code tools. Components are mapped to SwiftUI views with Code Connect, so a design change shows which view to touch.

---

## 3. Phases and gates

```mermaid
flowchart LR
    G6{{Gate 6<br/>design approved<br/>+ START BUILD}} --> P7
    P7[7 Foundations<br/>+ device spikes] --> P8[8 DocumentCore<br/>on-device pipeline]
    P7 --> P10[10 App screens<br/>vs mock proxy]
    PROV{{Founder: provider<br/>chosen + DPA signed}} --> P9
    P8 --> P9[9 Proxy + provider<br/>+ eval harness]
    P8 --> P11
    P9 --> P11[11 Integration +<br/>privacy verification]
    P10 --> P11
    P11 --> P12[12 Quality: evals,<br/>Somali, accessibility]
    P12 --> P13[13 TestFlight beta<br/>moderated sessions]
    P13 --> P14[14 Release readiness]
    P14 --> G14{{Gate 14<br/>APPROVED — SUBMIT}}
```

Phases 8 and 10 can run in parallel once Phase 7 passes; they share only the
types frozen in Phase 7.

### Phase 7 — Foundations and device spikes (Gate 7)

**Goal:** a building skeleton, and evidence for every Apple behaviour the
privacy promises depend on, before anything else depends on them.

- **Project:**
  - Regenerate the Xcode project (iPhone, iOS 17).
  - Create the `DocumentCore` package with the targets in architecture 2.1. The manifest must encode the dependency graph.
  - Add a CI check that `ExplainClient` and `SecureStore` link neither Vision nor VisionKit.
  - Add a build-phase check banning `print(` and direct `Logger` use in core targets.
- **CI:**
  - Lint.
  - Unit test jobs.
  - A job that fails if any file outside `proxy/` mentions a provider key name.
- **Spikes V-A to V-M** (architecture section 12):
  - Each is a small throwaway build on a real iPhone, with a written result and the fallback applied if it is false.
  - Priority: V-C (OCR fully on device, airplane-mode test, network observation), V-B (VisionKit writes nothing), V-F (Privacy Cover before the snapshot), V-G (bytes-sent counter for the offline sentence).
- **Shared contracts:**
  - `RedactedText`, the `LetterExplanation` Codable types generated from schema 4.1.
  - The page-marker literal.
  - `evals/quote-normalisation-vectors.json` (the shared normalisation vectors).
- **Strings:** a String Catalog generated from the copy-slot tables in `design/screens.md` (so / nb / en), every Somali entry marked "needs founder review".
- **Agents:** ios-architect (lead), privacy-reviewer (spikes V-B, V-C, V-F, V-K, V-L).
- **Gate 7 passes when:**
  - The project builds in CI.
  - The dependency-graph check is green.
  - All 13 spikes are written up with device evidence.
  - Every false spike has its fallback recorded in `docs/decisions.md`.
  - The founder has answered the Phase 7 questions (section 8).

### Phase 8 — DocumentCore: the on-device pipeline (Gate 8)

**Goal:** capture → OCR → review → redaction → schema → quote guard →
routing → secure store, working and tested on device, with no network.

- **Target order (each test-first):**
  1. `Redaction` (`NorwegianIDRule`, pipeline section 2).
  2. `Schema` and `LetterSchema` (strict decoding, `QuoteGuard`, `AllowlistGuard`, `ResultRouting`).
  3. `Recognition` and `Capture` (wrappers, page markers, quality check).
  4. `LetterReview` (read-back matchers).
  5. `SecureStore` (Data Protection Complete, backup exclusion, delete all).
  6. `PrivacyUI` (Privacy Cover, redaction chip renderer, `SensitiveText`).
  7. `ExplainClient` against a local mock server (ephemeral session, no cache, error classification, cancel, one retry held in memory).
- **Tests:** architecture 9.1–9.7, plus the redaction recall set (evals section 6, 30 strings, both modes) and the quote vectors.
- **Agents:** ios-architect (lead), privacy-reviewer (review of `Redaction`, `ExplainClient`, `SecureStore`), ai-pipeline-designer (`QuoteGuard`, routing).
- **Gate 8 passes when:**
  - Redaction recall meets the founder's target (evals 6.4) and all negative controls are untouched.
  - The quote guard passes every vector.
  - No disk write on the default path is proven on device (9.4).
  - Storage attributes are proven (9.5).
  - **V-C (blocking, from Gate 7):** an airplane-mode OCR run and a whole-device network capture on a phone show nothing leaves it. Until this passes, no real letter is scanned anywhere, TestFlight included.
  - **V-A (from Gate 7):** the first capture on a phone confirms one whole-scan callback and no per-capture overlay; if not, restore the per-capture prompt (architecture 12).
  - The Gate 7 fallbacks are built: scan folders cleared at launch and on Delete all data (V-B), UIKit cover window plus `ignoreSnapshotOnNextApplicationLaunch` (V-F), no offline sentence (V-G), facade-only logging of counts and fixed codes (V-L).
  - Package code coverage is reported. No target number is set; the founder decides whether it is enough.

### Phase 9 — Proxy, provider and eval harness (Gate 9)

**Prerequisite (founder):** a provider route chosen from
`docs/provider-comparison.md`, all of DPIA V1–V11 confirmed in writing,
the DPA signed, and the model ID pinned to the non-retention class.

- **Proxy:**
  - Implement `POST /v1/explain` to `docs/ai-pipeline.md` section 9, rules P1–P17, verbatim. Highlights:
    - strict request validation
    - no client headers or IP forwarded
    - EU endpoint pinned with no fallback region
    - one regeneration on a schema failure, then a minimal low-confidence object
    - quote verification, URL scan and digit scan
    - allowlist pairing
    - `Cache-Control: no-store`
    - IP-free logging with exactly the fields listed
  - Rate limiting by HMAC of the IP with a rotating in-memory salt.
  - Re-check spike V-G (`countOfBytesSent` as the offline criterion) over HTTPS, HTTP/2 and HTTP/3 against the real staging proxy, with a letter-sized (40 000 character) body and a mid-upload network drop (phase-7 review I2).
- **Canary test (R-2) in CI against staging:**
  - Send a unique string and an ID-like run through every path: success, provider 5xx, timeout, schema failure with an echoing mock, rate-limited, oversized.
  - Then search every log sink: zero hits required.
- **Eval harness:**
  - The manual procedure in `evals/README.md` section 1, scripted.
  - Automatic scoring of A, B, C and E; D stays the founder's.
  - Runs only the 20 synthetic letters.
- **First eval run:**
  - Full set against the chosen model.
  - The Somali fields go to the founder in one batch for dimension D and the Somali safety check.
- **Agents:** ai-pipeline-designer (lead), privacy-reviewer (proxy logging, transfers, DPIA register), somali-language-reviewer (flags only).
- **Gate 9 passes when:**
  - The canary test is green on every path.
  - All 8 hard requirements in evals section 4 are met.
  - The founder has scored D and set targets for the reported metrics.

### Phase 10 — App screens against a mock proxy (Gate 10)

**Goal:** every screen and state in Figma page 02, built from the design-system components, navigable end to end against a mock proxy that returns the L01–L20 expected outputs.

- **Design system in code:**
  - Colour, spacing, radius and type tokens from Figma variables and styles. Dark mode comes from the Light/Dark colour modes.
  - SwiftUI components mirroring the Figma components, Code Connect mapped: Button, Option Row, Settings Row, Source Quote, Deadline Banner, Letter Item, Sheet, Error Card, etc.
- **Screens and flow:**
  - The 13 screens, the sheets and every state in screens.md and Figma, including the founder decisions of 2026-12-20 (402 × 874 reference, Apple icon-only back with the VoiceOver label, toolbar titles, numbered AI sheet, Understanding Prompt).
  - `ScanSession` as the only owner of letter data.
  - `LocalizationController` (in-app language, RTL-ready).
- **Tests:**
  - Snapshot tests per screen × three languages × Light/Dark × default and AX5 text size.
  - XCUITest flows for the user flows in `docs/user-flows.md`.
- **Agents:** ui-designer (lead, design fidelity), accessibility-reviewer, somali-language-reviewer (flags).
- **Gate 10 passes when:**
  - Every Figma screen and state has a matching snapshot, reviewed side by side.
  - The flows run in XCUITest.
  - No hard-coded colour, spacing or string outside the token and catalog files.
  - The accessibility reviewer reports no blocker.

### Phase 11 — Integration and privacy verification (Gate 11)

**Goal:** the real app, the real proxy and the real model together, proven to keep every privacy promise.

- **Gate 8 carry-over (first, before wiring):** the founder runs `docs/verification/phase-8-device.md` items 1–6 on the phone. Item 1 (V-C) blocks every real letter and TestFlight; items 4 and 5 prove no disk write and the storage attributes (9.4, 9.5) on a phone.
- **Wiring:** join app + core + staging proxy; end-to-end runs on device with synthetic letters printed on paper (L01–L20), never real ones.
- **Leak audit** (architecture section 5): on device, inspect the app container, tmp, caches, Spotlight, backups (iCloud and Finder) and the app-switcher snapshot after every flow, with history off and on.
- **Network observation:** a proxy-side capture of what leaves the phone. Only the three fields and the two pinned headers may appear.
- **Traceability:** every DPIA requirement (R-1 … R-28) and every guardrail G1–G8 mapped to a test or a manual check with its evidence (section 6).
- **Release checklist 9.8** run on device.
- **Agents:** privacy-reviewer (lead, can block), ios-architect.
- **Gate 11 passes when:** the privacy reviewer signs off with no open blocker; every requirement row has evidence or an explicit, founder-accepted residual.

### Phase 12 — Quality: evals, Somali, accessibility (Gate 12)

- **Evals:**
  - The full set on the integrated build, through the real client guard and routing.
  - Hard requirements again.
  - Calibration table.
  - Prompt or schema changes only via the comparison rule in evals section 4.
- **Somali:**
  - All UI copy and all generated Somali fields reviewed by the founder.
  - The somali-language-reviewer flags; the founder approves.
  - The "needs founder review" marks are cleared only by the founder.
- **Accessibility:**
  - VoiceOver walkthrough of every flow.
  - V-J (from Gate 7), on a device: does VoiceOver switch to Norwegian for a quote block marked with a language attribute? If not, swap in the UIKit speech-language label.
  - Dynamic Type up to AX5 (the 11 mocks in `docs/archive/a11y-review-phase6.md` as acceptance references).
  - Contrast spot checks.
  - Switch Control and Full Keyboard Access focus order.
  - An RTL pseudo-locale run.
- **Small points left by earlier reviews,** each to be done or dropped with a reason:
  - `docs/archive/phase-8-review.md`: M11 and every row marked "Defer to Phase 12". T5a, T5b and T5d, on the removal of ID numbers, come first.
  - `docs/archive/phase-10-review.md`: core minors 3 to 7 and app minors m5, m6 and m10. Number 4 is a test that proves nothing.
- **Agents:** accessibility-reviewer, somali-language-reviewer, ai-pipeline-designer.
- **Gate 12 passes when:**
  - Evals: 0 safety failures, 0 unverifiable deadlines, 0 non-allowlisted links.
  - The founder approves the Somali copy.
  - No accessibility blocker remains.

### Phase 13 — TestFlight beta, moderated (Gate 13)

- **Who:** a small group of Somali-speaking adults, recruited by the founder.
- **How:** moderated sessions using synthetic printed letters only, and no real letters in any session (`docs/dpia-draft.md`; PRD section 6).
- **What we read:** the on-device counters (PRD section 6) during the sessions, plus interviews. Nothing leaves the device.
- **Fixes:** P1 issues are fixed in-phase; others are logged for after release.
- **Agents:** product-planner (lead, session guide and synthesis), ux-researcher (patterns behind problems found).
- **Gate 13 passes when:**
  - The founder has seen the session findings.
  - Task completion and self-reported understanding are acceptable to the founder.
  - No P1 issue is open.

### Phase 14 — Release readiness (Gate 14: "APPROVED — SUBMIT")

- **App Store:**
  - Privacy nutrition labels that match the leak audit.
  - Age rating.
  - In-app privacy policy in three languages.
  - Support URL.
  - The "not an official service" wording in the listing, with no government look-alike assets.
- **Legal:**
  - DPIA finalised (controller identity, legal basis, transfer assessment).
  - Processor list.
  - The maker named in `about.body`.
- **Ops:**
  - Proxy production deploy in the chosen EU/EEA region.
  - Log retention set (at most 7 days, R-3).
  - Rate limits set from TestFlight data.
  - An incident runbook covering provider outage, a key leak and a model deprecation.
- **Final regression:** evals, privacy checklist 9.8, snapshot suite, XCUITest.
- **Gate 14 passes when** the founder replies "APPROVED — SUBMIT". Claude does not submit to the App Store.

---

## 4. Testing strategy

| Layer | What | Tool | Where it runs | Phase |
|---|---|---|---|---|
| Unit | Redaction rules and recall set; schema decoding; quote guard vectors; allowlist; routing; storage attributes | Swift Testing | CI (macOS) | 8 |
| Device integration | OCR on device (airplane mode); no disk write on the default path; Privacy Cover before snapshot; bytes-sent counter | XCTest on a real iPhone, scripted where possible | Developer device, results in the phase report | 7, 8, 11 |
| Snapshot | Every screen and state × so/nb/en × Light/Dark × default/AX5 | Snapshot library (founder to approve, assumption 6) | CI | 10, 12 |
| UI flow | User flows 1–7 in `docs/user-flows.md` against the mock proxy | XCUITest | CI | 10, 11 |
| Proxy | Request validation, P1–P17, the canary log test on every path | Proxy test framework | CI (Linux) + staging | 9 |
| Evals | L01–L20; hard requirements; calibration; D by the founder | Eval harness script | Manual trigger, results in `evals/runs/` | 9, 12, 14 |
| Privacy audit | Leak audit, network observation, release checklist 9.8 | Manual, device | Device, written report | 11, 14 |
| Accessibility | VoiceOver, Dynamic Type AX1–AX5, contrast, focus order, RTL pseudo-locale | Manual + Accessibility Inspector + snapshots | Device and CI | 10, 12 |
| Usability | Moderated sessions with synthetic letters | Session guide | In person | 13 |

**Rules for every test.**

- Synthetic data only. Never real personal data, real ID numbers or real names.
- Fixtures are the committed L01–L20 and the recall set.
- A failing test is reported with its output, never hidden.
- A guardrail test can be changed only with a `docs/decisions.md` entry.

---

## 5. Verification plan

**Per phase, the same three roles as the design work.** From Phase 11 on they write into one file, `docs/verification/phase-<N>.md`, with one part for each role (decision 2026-12-25).

1. **Creator** (the lead agent for the phase) builds and writes its claims.
2. **Reviewer** (an independent agent with read access only) reviews the code and the evidence against the phase's sources of truth and writes the review.
3. **Verifier** (a fresh agent, read-only) checks the reviewer's findings and the creator's claims against the code, the tests and the device evidence, marking each item passed / failed / not verifiable.
4. Fixes go round once more. Anything that needs a founder decision is listed as unresolved, never guessed.
5. The phase ends with a summary, open questions and a STOP until "APPROVED".

**Evidence standard.**

- A claim counts as verified only with evidence: a test run (name, result, commit), a device screenshot, a log search output, or a measurement.
- "It should work" is not evidence.
- Device-only checks name the device model and iOS version.

**Definition of done for any task.**

- Builds in CI.
- Its tests are written and green.
- No new warning in strict concurrency.
- No hard-coded string, colour or spacing.
- No log of letter content.
- Committed with a message that names the requirement it serves.

---

## 6. Guardrail traceability (filled in during Phase 11)

| Guardrail | Implemented in | Proven by |
|---|---|---|
| G1 Privacy first (on-device OCR, ID removal, no storage by default, opt-in device-only history, no content analytics) | `Recognition`, `Redaction`, `ScanSession`, `SecureStore`, `PrivacyUI`, `UsageCounters` | V-B/V-C spikes; 9.1, 9.4, 9.5, 9.7; recall set; leak audit; network observation |
| G2 EU provider, DPA, no training, no logging; thin proxy | Proxy, provider configuration | DPIA V1–V11 written answers; canary test 9.6; config review |
| G3 Deadline with its source quote | `QuoteGuard`, `ResultRouting`, Deadline Banner | Quote vectors 9.3; eval hard requirement 2; snapshot of all three banner states |
| G4 Original text alongside | Original Text Pill / Panel, Full text sheet | Snapshots; XCUITest opens the pill on every Result variant |
| G5 Low confidence → safe fallback | `ResultRouting`, Low Confidence A/B, Error Card | Evals L20 and the calibration table; UI flow tests |
| G6 Allowlisted links only | `AllowlistGuard`, proxy URL scan | Eval hard requirement 3; unit tests; proxy tests |
| G7 AI disclosure in the user's language | AI Disclosure Line, AI sheet | Snapshots × 3 languages; VoiceOver walkthrough |
| G8 Reusable core | `DocumentCore` dependency graph | CI dependency check; a sample target importing only generic targets |

---

## 7. Risks for the build phases

| # | Risk | Mitigation |
|---|---|---|
| B1 | A spike fails (e.g. Vision uses the network, or VisionKit writes to disk) | Spikes come first (Phase 7); each has a named fallback; V-C false is a blocker for G1 and goes to the founder |
| B2 | No provider signed in time | Phases 7, 8 and 10 run on a mock; Phase 9 waits; the provider stays switchable behind the proxy |
| B3 | Somali quality from the chosen model is poor | Phase 9 first eval run with founder D scores before UI polish; comparison rule allows switching routes |
| B4 | Design drift between Figma and code | Code Connect mapping; snapshot review against Figma; the ui-designer owns fidelity |
| B5 | Accessibility regressions at AX sizes | AX5 snapshots in CI from Phase 10, not only at the end |
| B6 | Privacy leak via logs, caches or snapshots | Build-time log ban; ephemeral session; leak audit and canary test as gates, not as advice |
| B7 | Scope creep (Support screen payments, Egenkontroll needs) | Support screen stays a placeholder unless the founder decides; Egenkontroll targets are not built in this plan |
| B8 | App Store review flags official-service confusion | "Not a public office" copy in About and the listing; no government colours or crests (design rule) |

---

## 8. Founder decisions needed (and when)

**Before Phase 7 starts**

1. Gate 6: final design approval, then "APPROVED — START BUILD".
2. ~~Minimum iOS version and iPhone-only~~ **Decided 2026-12-20: iOS 17+, iPhone only.**
3. ~~Package name and location~~ **Decided 2026-12-20: `DocumentCore`, local package in this repository.**
4. ~~Test-only dependencies~~ **Decided 2026-12-20: allowed in test targets only.**
5. ~~Apple Developer account owner~~ **Decided 2026-12-20: the founder, as an individual** (the App Store shows the founder's name as seller; see question 8 on the data controller).

**Before Phase 9 starts**

6. Provider route and the signed DPA; all of DPIA V1–V11 confirmed in writing.
7. Proxy host and region (EU/EEA or Norwegian).
8. Data controller identity (person or company, org number) for the DPIA and the privacy policy.

**During Phases 8–12**

9. Redaction label rule: 10 to 12 digits, or exactly 11 (architecture Q6).
10. Face ID gate on History (Q7). Official links in the in-app browser (`SFSafariViewController`, Q8). Certificate pinning (Q10).
11. Redaction recall target, and targets for the reported eval metrics (after the first run).
12. Somali copy approval (all UI strings plus generated-output samples).

**Before Phase 14**

13. The maker named in `about.body`; payment method for "Support the app", or keep it a placeholder.
14. Log retention period (7 days proposed, R-3).

---

## 9. Repository layout once the build starts

```
brevhjelp/
├── CLAUDE.md, docs/, design/, research/, evals/, .claude/agents/   # unchanged
├── Brevhjelp.xcodeproj               # regenerated in Phase 7 (iPhone, iOS 17)
├── App/                              # SwiftUI screens, ScanSession, LocalizationController
│   └── Resources/Localizable.xcstrings
├── DocumentCore/                     # local Swift package
│   ├── Sources/{Capture,Recognition,Redaction,Schema,ExplainClient,SecureStore,PrivacyUI}
│   ├── Sources/{LetterSchema,LetterReview}
│   └── Tests/…
├── AppTests/, AppUITests/, SnapshotTests/
├── proxy/                            # POST /v1/explain, tests, canary job
├── evals/                            # letters (exist), harness script, runs/
├── docs/verification/                # phase-N claims, review, verification
└── .github/workflows/                # app, package, proxy, dependency-graph check
```

---

## 10. What happens next

1. The founder reviews this plan and answers the "before Phase 7" questions.
2. Gate 6 closes when the founder approves the design and replies "APPROVED — START BUILD".
3. Phase 7 begins with a task-level breakdown of Phase 7 only, written into `docs/archive/plan-phase-7.md` and committed. Later phases get their task-level plan when they start, so each one reflects what the previous phase learned.
4. CLAUDE.md is updated with the Phase 7–14 table only once this plan is approved.
