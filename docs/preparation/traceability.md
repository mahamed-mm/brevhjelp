# Traceability: requirements R-1 to R-28 and guardrails G1 to G8

**DRAFT, 2026-12-23.** Preparation for Phase 11 (`docs/implementation-plan.md`, Phase 11 and section 6). Read at commit `6fcb7d6` on branch `phase-10`: Tasks 1 to 10 merged, Task 11 onward not. Uncommitted work was not judged.

**This document claims nothing as passed.**

- **A test that exists is not evidence for the final build.** Each test must run again on the build that goes to Gate 11, with its output kept.
- No test was run for this draft. The tests named without "planned" were read in the source. Planned tests are names from `docs/archive/plan-phase-10.md` and may change.
- The Swift suites do not run in CI (decision 2026-12-22, Linux only). Their only evidence is a local run on the Mac.

## States

Each row has exactly one state. A row with several parts takes the state of the part that still decides it.

| State | Meaning | Rows |
|---|---|---|
| test exists | An automated test checks it in code today | 11 |
| test proves part | An automated test checks some of it. The row says what is missing | 4 |
| planned in Phase 10 (task n) | The deciding test or screen belongs to a later Phase 10 task | 6 |
| manual, phone | Only a real iPhone can decide it | 5 |
| manual, proxy or account | Only the deployed proxy, the AWS account or a signed document can decide it | 2 |
| gap | All or part of it has no implementation, check or decision | 6 |
| requirement out of date | The text no longer describes what was decided | 2 |

Short paths: `DC/` = `DocumentCore/Tests/`, `P/` = `proxy/tests/`. "Phone" items refer to `docs/verification/phase-8-device.md` (**P8**) and `docs/preparation/phone-checklist-phase-11.md` (**P11**).

## DPIA requirements

| ID | Requirement in one line | Implemented in | Test or manual check | State |
|---|---|---|---|---|
| R-1 | The proxy never sends the client IP or a device identifier to the provider | `proxy/brevhjelp_proxy/handler.py`, `providers/bedrock.py` | `P/test_handler.py`: `test_client_headers_never_reach_provider`. `P/test_bedrock.py`: `test_wire_request_has_pinned_region_and_no_client_header` | test exists |
| R-2 | The proxy keeps no request or response body, and a test proves it | `proxy/brevhjelp_proxy/handler.py`, `logline.py` | `P/test_canary.py`: `test_no_canary_on_any_path`, `test_capture_detects_each_sink`. `P/test_bedrock.py`: `test_nothing_on_stdout_stderr_or_warning_logs`. They watch stdout, stderr, logging, warnings, the exception hook, headers and response bodies. **Missing:** file writes, and text kept in memory after the answer. The run against staging (`proxy/canary/run_canary.py`) is also outstanding (Phase 9 Part B) | test proves part |
| R-3 | Log fields are fixed and kept at most 7 days | `logline.py`, deployment template | `P/test_logline.py`: `test_emit_one_line_exact_keys`. `P/test_handler.py`: `test_one_line_per_request_on_every_path`. `P/test_template.py`: `test_logging`. The deployed retention still needs a look in the account | test exists |
| R-4 | No CDN, firewall or load balancer logs bodies | Deployment template: none of them is used | `P/test_template.py`: `test_no_edge_no_state`. That the deployed stack matches the template is an account check | test exists |
| R-5 | The Vision and VisionKit paths run on the device only | `DocumentCore/Sources/Recognition/TextRecognizer.swift`, `Capture` | P8 item 1 (V-C) | manual, phone |
| R-6 | Saved letters are excluded from iCloud and Finder backup | `DocumentCore/Sources/SecureStore/RecordStore.swift` | `DC/SecureStoreTests/RecordStoreTests.swift`: `savedFilesAreExcludedFromBackup`. The app's own store is Task 17; a real backup is P11 check 7 | test exists |
| R-7 | The redactor never logs, caches or stores what it matched | `DocumentCore/Sources/Redaction` | `DC/RedactionTests/RedactedTextTests.swift`: `descriptionsAreCountOnly`. `DC/PipelineTests/NoContentInLogsTests.swift`: `noContentInLogs`. `DC/PipelineTests/NoDiskWriteTests.swift`: `noDiskWriteDefaultPath`. **Missing:** a Release run of these tests ("any build configuration"; no longer in CI), and any test for matches cached in memory | test proves part |
| R-8 | No UI language in the request (closed: dropped) | `DocumentCore/Sources/ExplainClient` | `DC/ExplainClientTests/ExplainClientTests.swift`: `bodyHasExactlyThreeKeys`, `clientSourceNeverReadsLocale` | test exists |
| R-9 | An attestation token is never logged beside the body (closed: attestation not adopted) | Nothing to implement | `headersExact` (same file as R-8) guards the exact header set | requirement out of date |
| R-10 | Ephemeral session, no URL cache, `no-store` from the proxy | `ExplainClient`, `handler.py` | `ExplainClientTests.swift`: `sessionConfiguration`. `P/test_handler.py`: `test_exact_headers_on_every_path` | test exists |
| R-11 | Saved letters use Data Protection class Complete | `RecordStore.swift` | `RecordStoreTests.swift`: `savedFilesHaveCompleteProtection`, skipped on the simulator. It decides only in P8 item 5 | manual, phone |
| R-12 | No Spotlight, Siri donation or share sheet for letter data | By absence: a search of `App/` and `DocumentCore/Sources` found none of these APIs | No automated check bans them. P11 check 6 looks at Spotlight by eye | gap |
| R-13 | Counters are totals, not a log of timed events (one last-asked date accepted) | Task 11: `App/Model/UsageCounters.swift` | Planned: `AppSettingsTests` `onlyKnownKeysAreWritten` and `UsageCountersTests`. **Conflict:** architecture 4.3 lists the key `settingsVersion`, but Task 11's `AppSettings` interface has none, and the test must match the 4.3 list | planned in Phase 10 (task 11) |
| R-14 | The app switcher picture shows nothing | `DocumentCore/Sources/PrivacyUI`; wired into the app in Task 11 | `DC/PrivacyUITests/PrivacyCoverControllerTests.swift`: `controllerShowsCoverOnWillDeactivate` (does not prove real timing). Decided by P8 item 6b and P11 check 8 | manual, phone |
| R-15 | No copy action on letter text or summaries | `SensitiveText` and the letter components | Letter text: `DC/PrivacyUITests/HostedViewTests.swift`: `letterTextOffersNoMenu`; `AppTests/LetterComponentTests.swift`: `nothingCanBeCopied`. Summaries: Task 15 names no such test | gap |
| R-16 | No third-party crash or analytics SDK; no letter text in logs or assertions | `DiagnosticLog`; no package dependency exists today | Logs: `noContentInLogs`; `tools/tests/test_check_architecture.py`: `test_detects_print_and_logger`. SDKs: `check_edges` in `tools/check_architecture.py` already fails when a `DocumentCore` target uses an outside product. **Missing:** packages added in `project.yml`, packages declared but not used, and any check of assertion messages | gap |
| R-17 | The redactor tolerates separators, line breaks and OCR digit confusions | `DocumentCore/Sources/Redaction` | `DC/RedactionTests/CandidateScannerTests.swift`: `confusableMapping`, `separatorsAllowed`, `crlfLineBreak`. `RecallSetTests.swift`: `recallModeV` | test exists |
| R-18 | Labelled runs of 10 to 12 digits are removed even when the checksum fails | `DocumentCore/Sources/Redaction` | `DC/RedactionTests/LabelRuleTests.swift`: `labelCoversTenToTwelveDigits`. `RecallSetTests.swift`: `recallModeI` | test exists |
| R-19 | Optional Face ID lock on saved letters | Not implemented (Phase 10 ruling R6: off) | None. Founder decision Q7 is open | gap |
| R-20 | "Delete all data" removes everything on the list | `ContainerPurge.swift`; `AppModel.deleteEverything` in Task 18 | Building block: `DC/SecureStoreTests/ContainerPurgeTests.swift`: `purgeEverythingLeavesNoHistoryAndEmptyDefaults`. Whole action, planned: `deleteEverythingRunsAllSevenSteps` (despite its name, its description does not check step 6, the Keychain), `lateAnswerAfterDeleteAllSavesNothing`. P11 check 5 repeats it on a phone | planned in Phase 10 (task 18) |
| R-21 | Only zero-retention models, account retention mode `none`, so that a model needing retention fails closed; checked again at every model change | `proxy/brevhjelp_proxy/config.py`, `proxy/config/approval.json` (all fields empty) | Today's code covers only part: `BedrockConfig` refuses model ids that do not start with `eu.` or that contain "fable", and Regions outside the two allowed (`P/test_bedrock.py`: `test_rejected_values`). It does not check retention. **`docs/verification/phase-9-founder.md` never mentions retention mode `none`**, so no manual check exists yet either (gap 7) | manual, proxy or account |
| R-22 | No run of 10 or more digits in free text from the model | `proxy/brevhjelp_proxy/scans.py` | `P/test_scans.py`: `test_eleven_digit_run_in_summary`, `test_item_texts`, `test_unicode_separators_are_caught`. The wording is partly stale, see below | test exists |
| R-23 | Pipeline section 2 is the single redaction specification: fixed token, no day or month check | `DocumentCore/Sources/Redaction` | `RedactedTextTests.swift`: `tokenValue`. `LabelRuleTests.swift`: `everyLabelInList`. `DC/RedactionTests/ChecksumTests.swift`: `noRangeCheck`. **Missing:** `noRangeCheck` uses only plausible D- and H-numbers, so a check that refuses impossible dates such as day 00 or month 99 would still pass it | test proves part |
| R-24 | No IP address in any stored proxy log; limiter in memory with a rotating salt | `proxy/brevhjelp_proxy/ratelimit.py`, `logline.py` | `P/test_ratelimit.py`: `test_rawIpNeverStored`, `test_rotation_empties_table_and_changes_salt`. `test_emit_one_line_exact_keys` | test exists |
| R-25 | ID labels match at word boundaries; "KID-nummer" is not an ID label | `DocumentCore/Sources/Redaction` | `LabelRuleTests.swift`: `idNummerInsideKidNummerIgnored`, `labelInsideWordIgnored`. `NegativeControlTests.swift`: `negativeControls` | test exists |
| R-26 | The offline sentence appears only when zero bytes were sent | Dropped: every send failure shows the service sentence | `ExplainClientTests.swift`: `offlineIsService`. `tools/tests/test_gen_strings.py`: `test_never_shown_keys_have_no_case_but_stay_in_the_catalog` | requirement out of date |
| R-27 | Evidence for R-5: Apple citation, airplane-mode run and network run, per iOS major version | Evidence rule, no code | P8 item 1, repeated per major version. The citation part cannot be met as written, see below | manual, phone |
| R-28 | No machine translation of user letters or anything derived from them, unless the founder adopts scenario B after a DPIA revision with privacy sign-off. Evals: synthetic letters only, outside app and proxy, EU endpoint | By absence: no translation code was found | Partial: `tools/check_app_rules.py` bans `URLSession` in `App/`; the proxy's packages are pinned by hash in `proxy/requirements.txt`; `P/test_template.py`: `test_bedrock_permissions` limits the AWS role. **Missing:** no check names translation, so Apple's on-device framework in the app or a call with Python's own network library in the proxy would pass | gap |

## Guardrails

| ID | Guardrail in one line | Implemented in | Test or manual check | State |
|---|---|---|---|---|
| G1 | Privacy first: OCR and ID removal on the device, nothing stored by default | `Recognition`, `Redaction`, `SecureStore`, `PrivacyUI`, `App` `ScanSession` | `RecallSetTests.swift`; `noDiskWriteDefaultPath`; `AppTests/ScanSessionTests.swift`: `nothingIsSentBeforeSend`, `theLetterHasNoIDNumber`, `startOverDropsEverything`. Planned in Task 17: `offWritesNothing`. Decided by P8 items 1, 4 and 5 and P11 checks 3 to 9 | manual, phone |
| G2 | EU provider, signed DPA, no training, no logging, thin proxy | `proxy/` | `test_no_canary_on_any_path`; `P/test_bedrock.py`: `ApprovalTests`. Decided by the DPA, the V1 to V11 answers and the staging canary | manual, proxy or account |
| G3 | Every deadline shows its exact source sentence | `QuoteGuard`, `ResultRouting`, `DeadlineBanner` | `DC/LetterSchemaTests/ValidationTests.swift`: `deadlineWithoutQuoteInvalid`. `QuoteVectorTests.swift`: `matchVectors`. `DC/LetterPipelineTests/LetterPipelineTests.swift`: `quoteNotInLetterDropsDeadline`. `LetterComponentTests.swift`: `aDateIsNeverShownWithoutItsQuote`. The Result screen's own tests are planned: `foundDeadlineCarriesQuote`, `dateWithoutQuoteIsNeverFound`. **Counted deadlines:** see gap 8 | planned in Phase 10 (task 15) |
| G4 | The recognised letter text is always available beside the explanation | Letter-text pill and full-text view | `LetterComponentTests.swift`: `letterTextIsTheLetter`, `letterTextPillOpensTheLetter`. Planned: the Guardrails UI tests open it on every result variant | planned in Phase 10 (task 19) |
| G5 | Low confidence leads to a safe fallback with the sender's contact | `ResultRouting`, Low Confidence screen | `DC/LetterSchemaTests/ResultRoutingTests.swift`: `row2LowOrHumanHelpIsA` and the other rows. `LetterPipelineTests.swift`: `schemaInvalidIsVariantA`, `lettersRouteAsTheEvalsSay`. Planned: `variantAShowsNoExplanation`, `variantAPrimary` | planned in Phase 10 (task 16) |
| G6 | Links only from the allowlist | `AllowlistGuard`, `LinkRow`, proxy link pairing and URL scan | `DC/LetterSchemaTests/AllowlistTests.swift`: `allowlistMatchesProxy`, `wrongSenderDropsLink`, `nonCanonicalURLDropsLink`. `LetterComponentTests.swift`: `safariViewOpensTheListedAddress`. `P/test_postprocess.py`: `test_domain_not_permitted_for_sender_is_dropped`, `test_model_url_replaced`. **Missing:** nothing stops app code from opening another address. `tools/check_app_rules.py` bans only WebKit views, not `openURL` or a second Safari view | test proves part |
| G7 | AI disclosure on the result screen in the user's language | Disclosure line, AI sheet | `AppTests/FlowComponentTests.swift`: `theDisclosureIsNeverShortened`. Snapshot `disclosureLine` (Somali only). Planned: Guardrails UI tests on every result variant | planned in Phase 10 (task 19) |
| G8 | The core is a separate, reusable module | `DocumentCore/Package.swift`, `tools/check_architecture.py` | `tools/tests/test_check_architecture.py`: `test_detects_forbidden_edge`, `test_closure_rejects_vision_path`. The sample target promised in plan section 6 does not exist | gap |

## Gaps and proposed fixes

Gaps 7 to 9 belong to rows with another state, because each is one missing part of that row.

| # | Row | What is missing | Proposed fix | Who |
|---|---|---|---|---|
| 1 | R-12 | Nothing stops a later change from adding Spotlight, Siri, sharing or the pasteboard | Add rules to `tools/check_app_rules.py`, covering `App/` and `DocumentCore/Sources`: `CoreSpotlight`, `NSUserActivity`, `AppIntents`, `ShareLink`, `UIActivityViewController`, `UIPasteboard`. Also refuse the plist keys `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` | Agent |
| 2 | R-16 | `project.yml` packages, declared but unused packages, and assertion messages are not checked | A check that the only package in `project.yml` is the local `DocumentCore`, that `DocumentCore/Package.swift` declares no external package, and that assertion messages are fixed text | Agent |
| 3 | R-15 | No planned test covers the summary and the "what to do" texts | Add a test to Task 15 that long-press offers no menu and text cannot be selected on them | Phase 10 session |
| 4 | R-28 | The existing checks do not stop translation as such | Ban `import Translation` in `App/` and `DocumentCore/Sources`, and test that the Bedrock provider is the proxy's only network client | Agent |
| 5 | R-19 | No decision on Face ID | Founder answers architecture Q7. If "no", record it as an accepted residual so the row can close | Founder |
| 6 | G8 | The sample target importing only generic targets | Build a very small sample target, or record that the dependency check is enough and remove the sentence from plan section 6 | Founder decides, agent does |
| 7 | R-21 | The founder checklist has no step for retention mode `none` | Add a step to `docs/verification/phase-9-founder.md`: find the route's setting, set it, keep evidence, and repeat at every model change. Confirm first what Bedrock calls this setting | Agent writes, founder does |
| 8 | G3 | **Fixed on branch `fix-deadline-anchor`** (pipeline 7.2 lists the rare wordings that remain). Before: a period with no stated start ("innen 6 uker") that the model labels `relative_anchored`, with correct arithmetic, passes both guards. The user then sees an exact date the letter does not support. A period counted from receipt ("6 uker fra du mottok vedtaket") passes the same way. `proxy/brevhjelp_proxy/verify.py` (`_anchored_ok`) and `QuoteGuard.swift` check the period and the sum, never the stated start. No test covered it. `docs/ai-pipeline.md` section 5 forbids it, but only in the prompt | Require a phrase that names the letter's date as the start, in the quote or the sentence beside it, in both guards; otherwise show no date. Add shared test cases. This changes the specification (pipeline 7.2), so the founder approves it | Founder approved 2026-12-23 ("Close the hole") |
| 9 | R-13, Phase 13 | Nothing shows the usage counters: no screen, setting or debug key in the Phase 10 plan. PRD section 6 and Phase 13 rely on reading them during sessions | Decide how they are read, for example a page in the test build only, and add it to a task before Phase 13 | Founder decides, agent does |

### Weak spots in rows that are not gaps

- **Release build and logs (R-7).** The Gate 11 run must include `noContentInLogs` in Release configuration on the Mac.
- **Other links (G6).** Add a rule that only `SafariView` and `ContactBlock` may open an address.
- **Implausible dates (R-23).** Add checksum-valid numbers with impossible dates to `noRangeCheck`, generated in the test and never written down.
- **Proxy files and memory (R-2).** Add a file-write watch to the canary test. Retained memory is hard to test; the reviewer may accept a code read.
- **`settingsVersion` (R-13).** Task 11 either adds the key or architecture 4.3 drops it.
- **The real app's files.** The disk tests run in the package's test runner, not in the app. P11 checks 3 to 5 are the only look at the real container.
- **Keychain step of "Delete all data".** `ContainerPurge.swift` says tests never reach it. The app is not known to store anything there, so this is low risk. Accept it in writing or make the step testable.
- **Fallback contact (G5).** The guardrail promises a phone number. When the letter has none, the sender picker offers four links and no number (`AllowlistTests.swift`: `pickerOffersFourLinksAndNoPhone`; Q18 is open). The founder should accept this or supply numbers.
- **Redaction residual (R-18, ruling R20).** A labelled number that fails the checksum and stands beside other spaced digits can be missed. Already due for review in Phase 12, before TestFlight.

## Requirements out of date and proposed wording

The first two rows carry the state "requirement out of date". The others are still valid, but part of their text is stale.

| Row | What is stale | Evidence | Proposed text or action |
|---|---|---|---|
| R-26 | It describes an offline sentence that no longer exists | `docs/decisions.md`, 2026-12-20, V-G fallback | "The app never says that the text has not left the phone. Every send failure shows the service sentence." Also clean up `design/screens.md` and the V-G lines in `docs/implementation-plan.md`, which still describe the old behaviour |
| R-9 | Attestation was not adopted | Register status "Closed" | Keep it as closed, "not applicable unless attestation is adopted". No evidence needed at Gate 11 |
| R-27 | It demands an Apple citation that the search did not find | `docs/archive/phase-7-verification.md`: "V-C has no Apple on-device statement" | Founder and privacy-reviewer decide whether the airplane-mode run and the network capture are enough. Suggested: "Apple citation if one exists; otherwise the lack of one is recorded." |
| R-22 | "One regeneration, else blanked" | `docs/ai-pipeline.md` P10 (f2) replaces the digits directly, and the tests do the same | "Replaced in place by `[number removed]`; no regeneration." Also record that two separators in a row break the run (`test_two_separators_in_a_row_break_the_run`) |
| R-18 | "Founder confirmation pending" | Confirmed 2026-12-21 | Update the status |
| Network check (plan, Phase 11) | "Only the three fields and the two pinned headers" | `ExplainClient.swift` also sets `Accept` and `Content-Type`, and iOS adds transport headers | Use the list in P11 check 9 |
| Release checklist 9.8 | It expects the Camera Denied link to open the app's own Settings page | Decision 2026-12-20, V-M fallback: the app shows manual steps and never promises this | Treat it as an observation, not a pass condition |
