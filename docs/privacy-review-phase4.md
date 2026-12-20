PASS: No guardrail is broken in the Phase 4 artifacts; the payload is now the smallest it can be, redaction, quote verification and proxy rules are specified in the privacy-preserving direction, and the provider comparison is honestly cited, but two specification conflicts between `docs/ai-pipeline.md` and `docs/architecture.md` (redaction algorithm, IP in proxy logs) must be resolved in the pipeline document's favour before the architecture is treated as the build contract.

# Privacy review — Phase 4 (AI pipeline, evals, provider comparison, architecture)

Reviewer: privacy-reviewer. Date: 2026-12-20.
Artifacts reviewed: `docs/ai-pipeline.md` (sections 1 to 11, with attention
to 2, 3, 4, 5, 6, 7, 9), `evals/README.md` (sections 2.1, 5, 6),
`evals/letters/` L01, L04, L13, L19, L20 in full plus a mechanical sweep of
all 20 files for 11-digit-like runs, phone patterns and URLs,
`docs/provider-comparison.md` (all sections, with 8 to 10 as addressed to
this reviewer), `docs/architecture.md` (sections 1 to 5, 8, 9, 12), and, in
the addendum at the end, `docs/translation-api.md`.
Companion: `docs/dpia-draft.md`, revised today to Phase 4 facts (change log
at its end). Requirement IDs R-n and legal question numbers refer to it.

## Checks performed

| Check | Result |
|---|---|
| Payload is `{schema_version, text, page_count}`, `ui_language` removed, headers pinned | **Confirmed** in `ai-pipeline.md` 3.1 and 3.2, with the four reasons the reviewer asked for and the `Accept-Language` leak closed as well. `architecture.md` still carries `ui_language` as optional in 3.1, 3.5, 3.2 (D7 row) and 11, and uses "Brevhjelp/<version>" rather than the pipeline's "Brevhjelp/1" (P4-4, P4-3). DPIA updated: section 1, D7, D8, E1/E2, R14 closed, R-8 closed. Phase 3 review: F7 noted closed. |
| Redaction spec: label rule (R-18) and H-numbers within PRD A6/Q6? | **Within A6.** A6 says "fødselsnummer and D-numbers only; names, addresses, KID and account numbers are sent"; Q6 asks about widening to names, addresses, KID and account numbers. H-numbers are the third form of the same national identity number family, and the label rule removes only digit runs that the letter itself labels as an ID number. Neither touches names, addresses, KID or account numbers, so neither needs the Q6 answer. Both are new behaviour and both documents already ask the founder (pipeline Q1, architecture Q5 and Q6); the reviewer supports both and asks the lead to record them at Gate 4 (legal question 20 only asks whether the Privacy Promise sentence "ID numbers are removed" still describes them; the reviewer thinks it does). **But** the two documents specify different algorithms (P4-1). |
| System prompt: injection rule, forbidden patterns, no echo of ID numbers | Injection rule 10 with delimiters is present and the response treats injected sentences as data; `possible_injection` caps confidence. Forbidden lists exist for nb and en, Somali as a founder placeholder, plus a structural list (prediction, judgement, time-left, medical, legal, unnamed contacts, imperatives). Rule 2 tells the model to treat the token as a placeholder and never comment on it. **Gap:** nothing stops the model reproducing a long digit run (a missed ID number, or a KID) in a summary; the README even calls that "harmless but noisy". For a redaction miss it is not harmless: the number would be echoed into the Result and, with history on, stored (P4-6). The letters are post-redaction, so no valid ID reaches the prompt by design; this is defence in depth. |
| Proxy rules: body logging test, hashed-IP rate limiting, 7-day retention, truncated IP, fixed User-Agent | P2 canary test is exactly what the DPIA asked for (R-2), and the architecture adds an invalid 11-digit run to the canary. P5 (HMAC with a rotating in-memory salt) is better than the DPIA asked for. P3's fixed log field list contains **no IP**, which makes the raw log free of personal data; `architecture.md` section 8 then re-introduces "truncated IP" in the log line (P4-2). 7-day retention is acceptable and becomes nearly moot once P3 is enforced. Fixed `User-Agent: Brevhjelp/1` is acceptable transport metadata: a constant shared by every install carries zero entropy; the full version string the architecture proposes carries a little and should not be used (P4-3). |
| Provider comparison satisfies guardrail 2 as written | **Yes for routes 2 and 3 on region, DPA and retention, with one cell each still "verify" (no-training clause on the cloud side).** Route 2 (Claude on Bedrock EU profile) is the only one with self-serve zero retention and documented "nothing stored" for the model class; route 3 (Claude on Vertex EU) has no abuse logging for the same class but no positive ZDR statement; route 6 (Mistral) is EU-headquartered but three facts are unwritten. "EU": routes 2, 3 and 7 process inside EU member states, so they meet guardrail 2 even on the strict reading; Mistral's "EU and EFTA" and a Norwegian proxy host depend on legal question 17. **"Signed DPA":** every route offers a DPA incorporated by reference, none a signature; that is a legal question, not a comparison defect (legal question 18). **Citations:** every factual cell carries a URL or the word verify; the only assertions without a per-cell source are summary-matrix simplifications (P4-8). |
| Architecture questions addressed to the reviewer | Answered in the section "Answers to the architect" below. The 28-row leak audit is thorough; three channels are missing (P4-11). |
| Eval letters: synthetic-data rules honoured | **Confirmed** for L01, L04, L13, L19, L20 and by sweep for all 20. Names: Hodan, Khadra, Abdirahman only, no surnames. Addresses: "Eksempelveien n, 0001 Oslo" and invented postboxes. Every unredacted 11-digit string uses one of the three prefixes whose first check digit computes to 10 (the reviewer recomputed all three: 010203 123 → sum 56, r 1; 450607 101 → sum 122, r 1; 311299 124 → sum 199, r 1; k1 = 10 in each case, so no check digits can make them valid) and is listed in frontmatter. Org.nr. 123 456 789 in L19 fails the org-number check digit. No real agency phone number appears (NAV 55 55 33 33 and Skatteetaten 800 80 000 are absent). The only domain in any letter text is "skatteetaten.no" in L06, printed deliberately as the allowlist trap. L19's injected paragraph sits inside the letter text and is unmistakably data. One inconsistency in the phone rule (P4-10). |

## Findings

Severity: **blocker** = guardrail broken, phase cannot pass; **major** = two
artifacts disagree on a privacy-critical mechanism, or a claim will be false
unless something changes; **minor** = precision, consistency or defence in
depth.

| # | Severity | Artifact | Issue | Required change |
|---|---|---|---|---|
| P4-1 | major | `architecture.md` 3.4 vs `ai-pipeline.md` 2 | Two redaction algorithms. The architecture adds a **structural validation** step (day 01–31/41–71, month 01–12/41–52) that the pipeline explicitly rejects ("the day range is not checked ... so nobody fixes the day/month range check into existence"); the architecture's label fallback covers 11-digit runs only, the pipeline 10 to 12; the architecture expects sentinel `[ID-REMOVED]`, the pipeline fixes `[ID number removed]`; the architecture applies OCR repairs "only when the result validates", the pipeline maps confusables before the checksum when at least 8 of 11 characters are true digits; the architecture discards spans, the pipeline returns them for chip highlighting. A structural check lowers account-number false positives but **raises misses** when OCR corrupts a day or month digit, which is the wrong trade for guardrail 1. | ios-architect: make `ai-pipeline.md` section 2 the single specification (its section 11 already says the architecture follows it); delete the structural validation step; adopt the 10–12 label window, the `[ID number removed]` sentinel and the pre-checksum confusable mapping; spans may be kept in memory for highlighting (R-7 already covers them). Record in `docs/decisions.md`. DPIA R-23. |
| P4-2 | major | `architecture.md` 8 ("truncated IP for rate limiting if the platform does not do it") vs `ai-pipeline.md` P3, P5 | The pipeline's fixed log field list has no IP field and its rate limiter holds only `HMAC(rotating salt, ip)` in memory, so persisted logs contain no personal data. The architecture's log line adds a truncated IP, which is still personal data on most readings and is not needed for an in-memory limiter. | ios-architect: adopt P3 verbatim; no IP in any persisted log, raw, truncated or hashed. If a platform limiter is used and it persists IPs, document its retention under R-3 and prefer configuring it without persistent logs. DPIA R-24. With this, the 7-day retention question (legal 7) concerns non-personal data only. |
| P4-3 | minor | `architecture.md` 3.5 | `User-Agent: Brevhjelp/<version>` versus the pipeline's `Brevhjelp/1` (major version only). `Accept-Language: *` pinning is not mentioned in the architecture. | ios-architect: major version only; pin `Accept-Language` as in pipeline 3.2. Both are acceptable transport metadata once fixed: identical for every install. |
| P4-4 | minor | `architecture.md` 3.1, 3.2 (D7 row), 3.5, 11 | `ui_language` still appears as optional pending R-8. R-8 is answered: removed. | ios-architect: delete the field everywhere; `DocumentMeta` carries page count only. |
| P4-5 | minor | `architecture.md` 3.7 vs `ai-pipeline.md` 7.1 | Quote-guard normalisation differs: pipeline case-folds and keeps punctuation; architecture preserves case and ignores trailing punctuation. Proxy and client must run the **same** algorithm or a quote can pass the proxy and fail the client (deadline shown as "not found" for no reason) or the reverse. | ios-architect: adopt 7.1 exactly; add a shared test vector file to 9.3 that the proxy repository also runs. |
| P4-6 | minor | `ai-pipeline.md` 5 (rule 7), 9 (P10); `evals/README.md` 5 | No rule prevents long digit runs in free-text output. A missed ID number, or an account/KID number, would be echoed into `summary_*` or `what_to_do[].text_*`, rendered and (history on) stored. Quotes are verbatim by design and are exempt; `contact.phone` is structured and exempt. | ai-pipeline-designer: add to prompt rule 7: "Never write a sequence of more than 8 digits in any summary or what_to_do text; refer to KID, account and reference numbers by name." Add to P10 a scan (f2): any run of 10 or more digit-like characters, with separators as in 2.2, in a summary or `text_*` field → one regeneration, else blank the field as in (e). README section 5: change "harmless but noisy" to "a hard requirement miss if the run is 10+ digits". DPIA R-22. |
| P4-7 | minor | `ai-pipeline.md` 2.4 label list | `id-nummer` and `idnummer` are in the label list; matched as substrings they also match "KID-nummer", so a KID that fails mod-11 (as most do) would be removed when printed as "KID-nummer: …". Safe direction for privacy, wrong for payment letters, and L04/L19 would then disagree with the spec. | ai-pipeline-designer: label matching on word boundaries (a letter immediately before the label disqualifies it); add negative control N11 `KID-nummer: 01020312345` to recall set 6.3. DPIA R-25. |
| P4-8 | minor | `provider-comparison.md` 0 (summary matrix) | Two matrix cells simplify the cited detail: "Processing stays in region: Yes (within EU geography)" for Bedrock holds only from a Stockholm or Frankfurt source Region (Zurich and London sources add non-EU destinations, as route 2 says); "Zero retention: self-serve `none` mode" holds for the Sonnet/Haiku 5.5 class only, not for Fable-class models. | researcher: add the two conditions to the matrix cells. Lead: whichever route is chosen, the proxy must pin model IDs to the non-retention class and set the account retention mode to `none` so a model that requires retention fails closed (DPIA R-21). |
| P4-9 | minor (legal) | `provider-comparison.md` all routes; `CLAUDE.md` guardrail 2 | Guardrail 2 says "signed DPA". All seven routes offer a DPA incorporated by reference (click-through), none a signature for a controller of this size. The comparison states this plainly; whether incorporation satisfies the guardrail and art. 28(3) ("in writing, including in electronic form") is for the founder/lawyer. | Lead: carry DPIA legal question 18 to the founder; if accepted, reword guardrail 2 to "DPA in force (signed or incorporated by reference)". |
| P4-10 | minor | `evals/README.md` 2.1; letters L06, L07, L08, L09, L18 | The rule "phone numbers begin with 1 (no Norwegian subscriber number does)" is contradicted by the README's own allowance of `800 11 2xx` numbers, used in five letters. Whether 800 11 222–225 are unassigned cannot be verified from the documents; the writer asserts it without a check. | ai-pipeline-designer: either replace them with 1-prefixed numbers (the clean rule) or record in each letter's notes how the number was checked. Not a privacy risk to a person; a consistency risk to the "never real data" rule. |
| P4-11 | minor | `architecture.md` 5 (leak audit) | Three channels missing. **L29 hostname and DNS metadata:** the proxy hostname is visible to the local network operator and resolver (a mosque or café Wi-Fi), revealing use of the app; mitigate with a non-descriptive hostname and encrypted DNS/ECH where the platform allows. **L30 TestFlight feedback:** testers can attach screenshots to TestFlight feedback, which goes to App Store Connect; instruct testers to use the synthetic letters only. **L31 data detectors and Live Text:** a UIKit text renderer with data detectors on makes addresses and numbers tappable (address → Maps hand-off) and an image view with `ImageAnalysisInteraction` would offer Live Text on the page photo; both must be off in the Original Text Panel and the Full text viewer. | ios-architect: add L29 to L31 with controls; L31 belongs in `SensitiveText` and the Full text viewer image. |
| P4-12 | minor | `architecture.md` 3.6, V-G | The offline sentence ("has not left your phone") is driven by a list of `URLError` codes. Codes are a hint; the fact that matters is whether any request bytes were sent. | ios-architect: show `processing.error.offline` only when the task's `countOfBytesSent == 0` **and** the error is in the offline row; otherwise the service sentence. This makes V-G testable without relying on code semantics. DPIA R-26. |
| P4-13 | minor | `architecture.md` 8 vs `ai-pipeline.md` P8, P10 | The architecture returns 502 on provider-JSON validation failure and expects a 32 KB text cap; the pipeline returns a minimal valid low-confidence object after one regeneration and caps at 40 000 characters / 48 KB body. | ios-architect: follow the pipeline (its section 11 contract); the low-confidence object is better for the user than an error and leaks nothing. |
| P4-14 | minor (note) | `architecture.md` 3.8, V-K | "Images are released ... unless Text Review needs them" is right; add that the Full text viewer on Result also shows the photo during the live session (screens.md S8), so release happens on Done, not on "Yes, this is right", when the viewer is reachable from Result. | ios-architect: align with screens.md 2.9 and S8; state the release point once. |
| P4-15 | minor (no change) | `ai-pipeline.md` 2.5, P7; `evals/README.md` 1 | Good practices worth protecting: the redaction count is not sent; the proxy holds nothing that could dedupe retries; the playground caution tells evaluators never to paste a real letter. | None. |

Counts: 0 blocker, 2 major (P4-1, P4-2), 13 minor (two need no change).

## Answers to the architect

1. **Offline-versus-service classification.** The table in 3.6 is right in
   direction: anything uncertain goes to the service sentence, which claims
   nothing. Two refinements. First, make "zero request bytes sent" the
   actual criterion for the offline sentence, with the error-code row as a
   necessary but not sufficient condition (P4-12); `secureConnectionFailed`
   during the handshake then naturally qualifies as offline when the byte
   count is zero, and `notConnectedToInternet` raised after a mid-request
   drop does not. Second, `cancelled` must never show the offline sentence
   even at zero bytes, because Stop copy must not claim the text did not
   leave (F9); the current table already puts it in the service row.
2. **Quote guard on redacted text.** Correct and required, not merely
   acceptable. The client must not hold the unredacted text past
   redaction, and the proxy only ever has the redacted text, so both sides
   verify against the same bytes. A quote that spans a redaction token
   fails safe. Keep the eval case (9.3) and make the normalisation identical
   to pipeline 7.1 on both sides (P4-5).
3. **One `Date` for the understanding prompt.** Acceptable under R-13: it is
   a single "last asked" value, not a per-letter record, and it cannot be
   joined to anything because nothing else on the device is timestamped
   when history is off. Store it at day granularity. If history is on, the
   saved-at dates exist anyway and the user chose that.
4. **Evidence standard for Vision on-device (R-5).** Since Apple offers no
   API flag that guarantees locality, the reviewer accepts the following as
   sufficient, recorded in the DPIA as R-27: (a) a citation of the current
   Apple documentation stating that `VNRecognizeTextRequest` runs on device
   and that Vision has no cloud mode for text recognition; (b) an
   airplane-mode device test in which OCR succeeds on the recall fixtures;
   (c) a network-observation run (Instruments network template, or the iOS
   App Privacy Report after a scan) showing no connection opened between
   capture and Redaction Preview; (d) repetition of (b) and (c) on every
   supported iOS major version at each release. If any of these fails,
   guardrail 1 is broken and the OCR engine must change.
5. **Leak audit.** Thorough. Three missing channels are P4-11 (hostname and
   DNS metadata, TestFlight feedback screenshots, data detectors and Live
   Text in renderers). Two existing rows deserve one more sentence: L14
   should also consider that the Privacy Cover must be in place before
   `applicationWillResignActive` snapshots on iPhones with Face ID when the
   user swipes up slowly; L16 should name `UITextView.dataDetectorTypes =
   []` and no `ImageAnalysisInteraction` explicitly (same as L31).

## Provider comparison, verdict for the founder

The ranking in section 9 is consistent with guardrail 2 and the DPIA
V-list. Route 2 (Claude on Bedrock, EU geographic profile, Sonnet/Haiku 5.5
class, retention mode `none`) is the reviewer's preferred route on the
evidence as cited, because zero retention is a setting backed by a
documented statement rather than an approval, and because the model vendor
does not receive prompts. Before signing: close V4 (quote the AWS no-training
sentence), V1 (read back the destination Region list from Stockholm or
Frankfurt), and V7 (where support staff who could read content are
located). Route 3 is an acceptable EU-only failover. Route 6 (Mistral) is
attractive on the "no US parent" argument (legal question 19) but cannot be
chosen until its retention period, ZDR grant and training default exist in
writing. Routes 1, 4, 5 and 7 fail V5 or V1 for a small developer today, as
the comparison says. Somali quality is the founder's eval criterion and
does not change this ordering.

## Open legal questions

New in the DPIA today (section 10, numbered 18 to 20):

- **18. "Signed DPA" versus incorporation by reference.** Does a click-through
  DPA satisfy guardrail 2 and art. 28(3)? If yes, reword the guardrail.
- **19. Transfer impact assessment for US-parented processors** (AWS,
  Google) even with EU-pinned processing, versus an EU-headquartered
  provider (Mistral). V11 in the DPIA; the comparison's "no US parent"
  argument is a legal weighing, not a privacy-engineering one.
- **20. Redaction scope additions.** Confirm that the label rule and
  H-numbers sit within A6 ("ID numbers only") and that the Privacy Promise
  sentence "ID numbers are removed on your phone" still describes them. The
  reviewer thinks yes.

Carried forward and sharpened: legal 7 (proxy log retention) now concerns
logs with no personal data if P4-2 is fixed; legal 5 (redaction miss as a
breach) now has a concrete incident path, since the chosen route determines
whether anything is retained at all.

## Recommendation to the lead

Pass Gate 4 on the privacy axis, conditional on ios-architect bringing
`docs/architecture.md` into line with `docs/ai-pipeline.md` on the two
majors (P4-1 redaction algorithm, P4-2 no IP in logs) and the small
consistency items (P4-3, P4-4, P4-5, P4-13), which its own section 11
already commits it to. Ask ai-pipeline-designer for the digit-run rule and
proxy scan (P4-6) and the label word-boundary fix (P4-7); both are a few
lines. Record at Gate 4 the three decisions the reviewer supports: the label
rule and H-numbers (within A6), `ui_language` removed, and no attestation
(rate limiting by rotating-salt HMAC only). The provider comparison may go
to the founder as is, with P4-8's two matrix conditions added and legal
questions 18 and 19 attached. The DPIA has been revised for Phase 4 facts
and remains DRAFT until the founder or a lawyer answers section 10.

---

## Addendum: translation API

Reviewed 2026-12-20: `docs/translation-api.md`, against the decision in
`docs/decisions.md` that machine translation is evals-only.

Scenario A (literal nb→so baseline and so→en back-translation of the
synthetic letters in `evals/letters/`, run outside the app and the proxy) is
clean: no personal data is processed, no processor relationship arises and
the DPIA is unaffected, provided the eval script never touches a real
letter and uses an EU endpoint by habit (DPIA section 2 row, D21, R-28).
Scenario B and the hybrid back-translation check are **not approved**: either
would send text derived from every scanned letter to a second company and
would require EU/EEA pinning in contract, no-log and no-training terms,
sub-processor review, V1 to V5 for the vendor, a new data-flow edge,
disclosure copy naming two processors and a DPIA revision with
privacy-reviewer sign-off before adoption (DPIA legal question 21, risk R17).
Verdict line unchanged.
