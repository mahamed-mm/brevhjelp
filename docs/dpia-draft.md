# Brevhjelp — Data protection impact assessment (DPIA)

**DRAFT — legal conclusions to be confirmed by the founder / a lawyer.**

Status: Phase 10 revision, 2026-12-24, after the privacy review of the app
(`docs/privacy-review-phase10.md`); Phase 4 revision 2026-12-20, first draft Phase
3. The app has no address to send to and the proxy is not deployed, so no real
letter has been processed.
Owner: privacy-reviewer. Nothing in this document is legal advice. Every
statement about what the law requires is a candidate reading that the
founder or a lawyer must confirm or reject; those statements are marked
"founder/legal to confirm". Items marked **R-n** are requirements this
assessment places on later phases so the assessment stays true. The change
log at the end lists what Phase 4 changed.

Inputs: `CLAUDE.md` (guardrails 1 to 8), `docs/decisions.md`, `docs/prd.md`
(sections 4, 5, 6, 8, 9), `docs/user-flows.md` (the "Every ⇢ marker" table
and Flow 6), `design/screens.md`, and from Phase 4 `docs/ai-pipeline.md`
(sections 2, 3, 5, 7, 9), `docs/architecture.md` (sections 3 to 5, 8),
`docs/provider-comparison.md`, `docs/translation-api.md`, `evals/README.md`.

---

## 1. Scope and description of the processing

Brevhjelp is an iOS app for Somali-speaking adults in Norway who receive
official letters on paper (NAV, Skatteetaten, kommune, UDI, Helfo, banks and
debt collectors) and cannot read them with confidence. The user photographs
the letter with the system document scanner; the text is recognised on the
device; Norwegian fødselsnummer, D-numbers and H-numbers are detected and
removed on the device (by checksum, and by label when the checksum fails);
the user sees exactly the text that will leave the phone and confirms; the
redacted text and the page count, with a schema version, are sent over TLS
with fixed, non-identifying headers to a thin stateless proxy operated by the
controller, which calls an AI provider in the EU/EEA with its own access role and
forwards the text to it; the provider returns a structured JSON explanation
(sender, letter type, summaries in Somali, simple Norwegian and English, any
deadline with the exact source sentence, what the letter says in three
languages, contact details with their source sentence, an allowlist key for
an official link, a confidence level); the proxy and then the app verify
every quote against the redacted text and drop any claim that does not
verify (the app also checks that the dates and lengths in the explanation stand in
the letter; the proxy does not yet, `ai-pipeline.md` 9.1); the app renders the result beside the original recognised text with
an AI disclosure. The photo never leaves the device. No UI language, device
identifier, attestation token or account is sent. Nothing is stored on any
server. On the device nothing is stored by default; the user can opt in to a
device-only history that keeps the explanation and the redacted text, never
the photo. The app explains letters; it never advises.

---

## 2. Controller and processors

| Role | Who | Notes |
|---|---|---|
| Data controller | **The founder, as an individual** (decision 2026-12-21; PRD Q4). The contact address for the policy is still open. | The AWS account, the accepted DPA and this DPIA are in the founder's name. A later change to a company would change the privacy policy, the App Store listing and who accepts the DPA. The supervisory authority for a controller established in Norway is Datatilsynet (founder/legal to confirm). |
| Processor 1 | AI provider: **Claude on Amazon Bedrock, EU geographic inference profile** (route 2 of `docs/provider-comparison.md`, decision 2026-12-21). The DPA is not recorded as in force and V1 to V11 are not answered in writing, so no real provider is called (`proxy/config/approval.json`). The shortlist it was chosen from: (2) Claude on Amazon Bedrock, EU geographic inference profile, Sonnet/Haiku 5.5 class, retention mode `none`; (3) Claude on Google Vertex AI, `eu` multi-region; (6) Mistral La Plateforme, EU endpoint. Must process in the EU/EEA, have an art. 28 DPA in force, contractually exclude training on user data, and retain no request content. | Section 9 lists what remains to verify per route. On routes 2 and 3 the cloud platform is the processor and the model vendor does not receive prompts (cited in the comparison). The provider sees the redacted letter text and the page count; it never sees the user's IP address, UI language or any identifier, because the proxy originates the request with only the headers the provider API requires (R-1). **All routes offer the DPA by incorporation, not signature; see legal question 18.** |
| Processor 2 | Proxy host: **AWS Lambda with a Function URL, in the same EU Region as the Bedrock profile** (decision 2026-12-21; `eu-north-1` or `eu-central-1`), so the same company as Processor 1. Not deployed yet. No API gateway, CDN or WAF in front of it. | Holds no API key: it calls the provider with its own access role. Sees the client IP address and TLS metadata in transit; keeps no request or response bodies (R-2, with the canary test in `ai-pipeline.md` P2); writes only the fixed log field list in P3, which contains no IP address (R-24); rate-limits with an in-memory HMAC of the IP under a rotating salt (P5). Any CDN, WAF or load balancer in front of the proxy is also a processor and must have body logging off (R-4). |
| Not a processor (evaluation only) | Machine-translation provider used for eval baselines (`docs/translation-api.md` scenario A; ranked first: Google Cloud Translation Advanced, NMT model, `translate-eu.googleapis.com`; Amazon Translate `eu-north-1` as the no-code fallback). Decision 2026-12-20: MT is evals-only. | Used only to produce a literal nb→so baseline and a so→en back-translation of the **synthetic** letters in `evals/letters/`, which contain no personal data (single fictional first names, invented addresses, mod-11-failing test numbers, phone numbers no subscriber can hold). No personal data is processed, so no processor relationship arises and this DPIA is not affected. Conditions that keep it that way (R-28): never a real or user letter, never from the app or the proxy, EU endpoint by habit so the eval setup matches anything scenario B would be judged on, and awareness that Amazon Translate uses submitted text for service improvement unless an Organizations opt-out is set (acceptable for synthetic text only, and a conscious choice). **Any production use is a different matter.** Scenario B (MT of `summary_nb_easy` into `summary_so`) and the hybrid variant (MT back-translation of `summary_so` to gate confidence) would send text derived from every scanned letter, which routinely carries sender, amounts, dates, case references and sometimes a name or address. That makes the MT vendor a **new processor**: EU/EEA pinning evidenced in contract (not only documentation), no-log and no-training terms, sub-processor review, V1 to V5 of section 9 answered for the vendor, data-flow diagram and AI-disclosure copy updated to name two processors, and a revision of this DPIA with privacy-reviewer sign-off before adoption. Amazon Translate would fail guardrail 2 until the opt-out is in place and the residual "provide and maintain" retention is answered in writing. **Scenario B is not approved; see legal question 21.** |
| Not a processor | Apple, for on-device OCR | VisionKit (`VNDocumentCameraViewController`) and Vision (`VNRecognizeTextRequest`) run on the device. Apple does not receive the image or the text. Evidence standard in R-27 (R-5). Apple **is** a party to the user's own iCloud backup; see risk R9 and requirement R-6 (history store excluded from backups). |
| Not a processor | Official sender sites (nav.no, skatteetaten.no, etc.) | Reached only when the user taps an allowlisted link, which opens Safari or `SFSafariViewController` (never `WKWebView`). The letter is not sent to them. Their own privacy terms apply from that point. |
| Open | Payment provider for "Support the app" (PRD Q14) | If App Store in-app purchase is used, Apple handles identity and payment and the controller receives no personal data. A third-party provider (e.g. Vipps) would be a new processor that identifies the user by name and phone number. **Recommendation: App Store IAP or nothing in MVP, because it adds no new processor and no identity.** |

---

## 3. Data inventory

Category key: **ordinary** = GDPR art. 6 personal data; **special** = may
contain art. 9 special-category data (health, and depending on content,
ethnic origin, religion or sexual life); **national ID** = national
identification number under GDPR art. 87 and the Norwegian
personopplysningsloven (founder/legal to confirm the exact provision);
**system** = not personal data on its own.

An important point for the whole table: **letter content can reveal special-
category data even after ID redaction.** A Helfo letter or a NAV letter about
sykepenger or AAP reveals health information. A UDI letter reveals immigration
status, which is not an art. 9 category itself but is highly sensitive and can
reveal ethnic origin indirectly. Skatteetaten and debt-collection letters
reveal finances. The redactor removes ID numbers only (PRD A6); names,
addresses, amounts, case numbers, KID and account numbers remain in the text
that is sent.

| # | Data item | Where it arises | Category | Leaves device? | Stored? Where | Retention |
|---|---|---|---|---|---|---|
| D1 | Camera image of each page (and the thumbnails shown on the multi-page prompt, Text Review and the live-session Full text viewer) | Scanner (VisionKit), on device | special (image of the whole letter, including ID numbers and addressee) | **No. Never.** | No. Memory only. Not written to Photos or to the app container. The type is not `Codable` and no networking target can name it (`architecture.md` C-1). | Discarded when the letter ends: Done, "No, scan again", Start over, Cancel, "Delete all data", or the app terminates. A replaced or removed page goes at once. **There is no time limit:** a letter that is left open stays in memory, photos included, until iOS ends the app, and whoever opens the app on the unlocked phone sees it (P10-5; the founder decides whether it ends after a time in the background). **Open until a phone test:** whether Apple's scanner writes page pictures to the app's temporary folder (V-B). So the app empties the temporary folder and the scanner's own folder, `Caches/com.apple.DocumentCamera/Scans`, when a letter ends, on "No, scan again" and on "Start over" (P215); after the only page was removed they are emptied when that letter ends. At the start and with "Delete all data" all working folders are emptied. Apple does not document the name of the scanner's folder, so a picture somewhere else in Caches would stay until the next start (Phase 11, on a phone). |
| D2 | Recognised text, unredacted | On-device OCR (Vision) | special + national ID | **No.** | No. Memory only. Not `Codable` (C-2). | As soon as there is a result, which is earlier than Done; without a result as D1. |
| D3 | Detected ID numbers (fødselsnummer, D-number, H-number; labelled runs that fail the checksum) and their positions | On-device redactor (`ai-pipeline.md` section 2, the single specification, R-23) | national ID | **No. Never.** | No. Memory only; replaced by the fixed token "[ID number removed]"; the count is shown to the user and is not sent. | The matches go when the text has been prepared, before it is sent; the count as D1. R-7: the redactor never logs, caches or persists matches in any build configuration. |
| D4 | On-device read-back fields on Text Review (sender string, letter date, date-bearing sentence) | On-device pattern matching | ordinary to special | No. | No. Memory only. | As D2. |
| D5 | Redacted recognised text, with page markers "— Page n —" and redaction tokens, NFC-normalised | On-device redactor | special (content), ordinary (names, addresses, amounts, KID, account and case numbers) | **Yes**, once, when the user taps "Send for explanation"; the identical bytes again only on a user-tapped "Try again". | Not by us. Proxy keeps no body (R-2). Provider retention per route (section 9). On device only if history is on (D11). | In transit only. Provider: zero retention on the shortlisted routes for the chosen model class (R-21). |
| D6 | Page count (1 to 10) | Multi-page capture | system | Yes, with D5. | Not by us. | As D5. Derivable from the page markers; kept so the proxy can sanity-check them. |
| D7 | UI language code (so / nb / en) | Language Select setting | ordinary; weak indicator of language community | **No. Not sent (Phase 4 decision, `ai-pipeline.md` 3.1).** All three summaries return regardless, so the code has no purpose in the request. | Device only, as a setting (D12). | Until "Delete all data". R-8 closed; risk R14 closed. |
| D8 | Transport metadata: client IP address, TLS handshake data, timestamp, request size; HTTP headers | Any HTTPS request to the proxy | ordinary (IP address is personal data; founder/legal to confirm reading) | Yes, to the proxy only. The provider sees the proxy's IP (R-1). **Headers are pinned to constants** (`User-Agent: Brevhjelp/1`, `Accept-Language: *`), so no device locale, OS version or device family travels; an ephemeral session means no cookies can be set (R-10). | Proxy: IP is used in memory for rate limiting as `HMAC(rotating salt, ip)` and **does not appear in any persisted log** (R-24). Log fields are the fixed P3 list (timestamp, status, latency, size buckets, provider status, verification counts, a proxy-generated random request ID). Any CDN/WAF: R-4, R-3. | Raw logs at most 7 days (legal question 7); with R-24 they contain no personal data. |
| D9 | Device attestation token / App Attest key ID | **Not adopted (decision 2026-12-20).** Abuse control is in-memory rate limiting only (`ai-pipeline.md` P5). | — | No. | No. | Row kept so that any future proposal re-opens this assessment and finding F1. |
| D10 | AI response JSON (`ai-pipeline.md` 4.1: sender, sender_key, letter_type, letter_date, three summaries, deadline, deadline_source_quote, deadline_basis, what_to_do[] in three languages with quotes, contact{phone, email, source_quote}, official_link{domain, url}, confidence, confidence_reasons, uncertain_fields, needs_human_help, original_language_detected, all with source quotes) | Provider → proxy → device | special (it restates letter content) | Arrives on device. Not sent anywhere afterwards. **Not sent to any machine-translation service (R-28).** | Device, **only if history is on**, with D5 and dates. R-10: ephemeral `URLSession`, no `URLCache`, `Cache-Control: no-store`. R-22: no digit run of 10+ in any free-text field, so a redaction miss is not echoed into the result. | History: until the user deletes one, deletes all, turns history off, or taps "Delete all data". Off: memory only, as D1. |
| D11 | Opt-in history entry: a record version, an id, the saved-at time, the text that was sent (D5) and the checked explanation (D10). The list row beside it: sender and letter type (each only when a sentence of the letter proves it), letter date, saved-at time, "not sure" flag. Never the photo, never the text with ID numbers. An ID number that the redactor missed is in it (R1) | Result, when history is on | special | **No.** | Device, Application Support/History/, one JSON file per record plus an index holding only list-row fields. R-11: Data Protection Complete. R-6: excluded from iCloud and Finder backup. R-12: not indexed, not donated, no share sheet, no file-sharing entitlement. A letter that cannot be written because the phone is locked waits in memory only and is written when the app is next in front; it is lost if the app ends first. | User-controlled, see above. A deletion that fails is tried again each time the app comes to the front, and "Saved letters" stays visible, **but the user is not told yet** (P10-4; the sentence is the founder's). |
| D12 | Settings: UI language, history toggle, promise-seen flag, first-result-sheet-seen flag, settings version, and `deletionAsked`: stored when "Delete all data" begins, so that a deletion that was cut short goes on at the next start, and gone when the data is wiped | Onboarding and Settings | system | No. | Device (`UserDefaults`). Backed up by iOS; holds no content. | Until "Delete all data". |
| D13 | Usage counters: integer totals (screens reached, retakes, unreadable, confidence enum, letter_type enum, missing deadlines, switch target, original-text-viewed, letters saved and deleted, contact taps), one time-to-first-result value, three understanding-question counts, **one** last-asked date | On-device events. The totals for confidence, letter type and missing deadlines come from the AI's answer | system on their own; the totals for each letter type say what kinds of letters this phone's user gets (category: founder/legal to confirm, question 13) | **Not to us, in MVP.** Like all settings they go into the user's own iCloud or Finder backup. PRD Q17 decides whether aggregated counts may ever be sent. | Device (`UserDefaults`). R-13 satisfied: totals only, one date, no event list. **Who reads them: nobody today.** No screen shows them and nothing sends them. The privacy review advises leaving the six letter-type totals out until the moderated sessions need them (P10-6; founder decides). | Until "Delete all data"; a copy in a backup as long as the user keeps that backup. |
| D14 | App switcher snapshot | iOS takes a screenshot of the foreground screen when the app is backgrounded | special (shows the Result or the letter text) | No, but visible to anyone who opens the app switcher on an unlocked phone; also written to disk by iOS inside the app's sandbox. | iOS, app sandbox. R-14: Privacy Cover on scene inactive (`architecture.md` C-12, screens.md S9). **One exception:** the cover stays away while the system's camera question stands over the start screen, because the user has to see the hint beside it; no letter can be on the screen then. | iOS-managed. |
| D15 | Clipboard | Only if a copy action exists | special | Could leave via Universal Clipboard to the user's other Apple devices | Pasteboard | R-15: no copy action; `SensitiveText` disables selection, context menus and data detectors (R-25 companion in P4-11 L31). |
| D16 | Crash reports and `OSLog` output | iOS crash reporter (opt-in to Apple and to the developer), developer logging | could become special if a log line includes text | Apple crash reports go to Apple and, if the user opted in, to the developer; no letter text unless we put it there. | Apple, developer. R-16: no third-party SDK; one logging facade accepting static messages and numbers only (`architecture.md` C-9); sensitive types describe themselves as counts. | Apple's policy. |
| D17 | Safari visit to an allowlisted site; phone call to the sender | User taps the link or the number | ordinary; not processed by us | Leaves the app, not the letter. | Not ours. **Website data** (cookies and the like) of a site opened in the page inside the app is kept by iOS for our app, apart from Safari (Apple's own header for `SFSafariViewController.DataStore` speaks of data "accrued from browsing activity within your app"). | Not ours. "Delete all data" asks iOS to clear this website data (P10-3). The app does not learn whether it worked; only a phone can confirm it (open for Phase 11). Until the user deletes everything, on a shared phone the next person could meet a site that remembers the last one. |
| D18 | Payment data for "Support the app" | Settings, if shipped | ordinary | To Apple (IAP) or a payment provider | Not ours if IAP. | Not ours if IAP. Q14. |
| D19 | Hostname and DNS metadata: the proxy hostname is visible to the local network operator and the DNS resolver | Any request | ordinary (reveals use of the app to whoever runs the Wi-Fi, e.g. a mosque or café) | To the network path, not to us. | Not ours. | Mitigation: non-descriptive hostname; encrypted DNS where the platform allows (`architecture.md` L29, added by P4-11). |
| D20 | TestFlight feedback screenshots | Testers may attach screenshots to feedback in TestFlight | special if a tester screenshots a real letter | To Apple and the developer. | App Store Connect. | Testers are instructed to use synthetic letters only (`architecture.md` L30). |
| D21 | Synthetic eval letters and their summaries sent to a machine-translation API (`docs/translation-api.md` scenario A) | Eval runs on the founder's machine | **not personal data** (synthetic) | Leaves the founder's machine, never the user's device or the proxy. | MT provider per its terms; Amazon stores and uses for improvement unless opted out. | No DPIA impact while synthetic only (R-28). |

---

## 4. Data-flow diagram

Everything inside the Device subgraph stays there unless an edge leaves it.
The camera image (D1), the unredacted text (D2) and the detected ID numbers
(D3) have no edge out of the Device. The only edge carrying letter content
out of the device is **E1**, triggered solely by "Send for explanation" on
Redaction Preview (decision 2026-12-20, `docs/decisions.md`), or by the
user-tapped "Try again" re-sending the identical bytes. No machine-translation
service appears in this diagram because none is in the production path (R-28).

```mermaid
flowchart LR
    subgraph Device["Device (user's iPhone)"]
        CAM["Camera image D1<br/>memory only"]
        OCR["On-device OCR (Vision)<br/>unredacted text D2"]
        RED["On-device redactor<br/>ID numbers D3 removed<br/>(checksum + label rule)"]
        PREV["Redaction Preview<br/>user confirms"]
        VER["Client verification<br/>schema, quotes, dates, lengths,<br/>allowlist guard"]
        RES["Result screen<br/>JSON D10 + redacted text D5<br/>+ AI disclosure"]
        HIST[("Opt-in history D11<br/>device only, encrypted,<br/>excluded from backup")]
        CNT[("Counters D13<br/>totals + one date")]
        SET[("Settings D12<br/>incl. UI language D7, never sent")]
        CAM -->|image, never leaves| OCR
        OCR -->|text| RED
        RED -->|redacted text D5| PREV
        VER -->|verified JSON| RES
        RES -->|only if history ON: D10 + D5 + dates| HIST
        RES -->|screen reached, enums, one-tap answer: totals only| CNT
    end

    subgraph Proxy["Our proxy (AWS Lambda, EU Region, stateless; not deployed yet)"]
        PX["Thin proxy<br/>own access role, validates schema,<br/>verifies quotes, scans output<br/>no body logging (canary test)"]
        LOG[("Operational log D8<br/>timestamp, status, latency, size buckets<br/>no bodies, NO IP, ≤7 days")]
        RL(("Rate limiter<br/>HMAC(rotating salt, IP)<br/>memory only"))
        PX -.->|counts only| LOG
        PX -.->|in memory| RL
    end

    subgraph Provider["AI provider (Claude on Amazon Bedrock, EU profile)"]
        AI["Model endpoint<br/>required before the first call: DPA in force,<br/>no training, zero retention (R-21)"]
    end

    subgraph Official["Official sites (allowlist, ai-pipeline.md 6)"]
        WEB["nav.no, skatteetaten.no, udi.no, helfo.no,<br/>helsenorge.no, politiet.no, lanekassen.no,<br/>husbanken.no, altinn.no (+ regjeringen.no reserved)"]
    end

    PREV ==>|"E1 HTTPS POST /v1/explain<br/>{schema_version, text D5, page_count D6}<br/>headers fixed: Brevhjelp/1, Accept-Language: *<br/>IP D8 as transport only"| PX
    PX ==>|"E2 HTTPS: system prompt + D5 + D6 as data<br/>only headers the provider API requires<br/>proxy IP, never client IP"| AI
    AI ==>|"E3 structured JSON D10"| PX
    PX ==>|"E4 verified JSON D10<br/>Cache-Control: no-store, no cookies"| VER
    RES -.->|"E5 user taps allowlisted link:<br/>Safari or SFSafariViewController;<br/>URL from shipped allowlist only, letter not sent"| WEB
    RES -.->|"E6 user taps phone number:<br/>opens Phone app with the number"| PHONE["Phone app"]

    BACKUP["iCloud / Finder backup<br/>(user's own Apple account)"]
    HIST x-.-x|"MUST NOT flow: R-6 excludes the history store from backup"| BACKUP
```

Boundary notes:

- **E1** exists once per letter and only after the user has seen the text on
  Redaction Preview; "Try again" on the Processing error card re-sends the
  same bytes (`ai-pipeline.md` 3.2, P7). "Stop" cancels the request, but if
  the request has already reached the proxy or the provider, the text has
  left; the Stop and timeout copy must not claim otherwise
  (`privacy-review-phase3.md` F9, S3).
- **E2** carries no client IP, no device identifier, no account, no name,
  no UI language. The provider cannot tell two letters from the same user
  apart, which is a real privacy benefit of the proxy design and must be
  preserved (R-1).
- **The proxy log holds no personal data** once R-24 is implemented: the
  field list is counts and statuses; the IP exists only in memory inside a
  keyed hash whose salt is never written down.
- **E5** and **E6** leave the app; the app does not learn what the user does
  in Safari or on the call. The model never emits a URL; it emits an
  allowlist key, the proxy resolves it, and the client renders the link only
  if the resolved URL equals the canonical URL in its shipped copy.
- The dashed edge to **backup** is drawn because it is the default iOS
  behaviour for files in the app container; the design promise "Saved
  letters stay on this phone only" is only true if R-6 is implemented.
- **No second content edge from the proxy exists.** If scenario B of
  `docs/translation-api.md` were ever adopted, a new edge PX → MT provider
  carrying `summary_nb_easy` (and, in the hybrid, `summary_so`) would have to
  be drawn here first, with the vendor added to section 2 and section 9.

---

## 5. Legal basis candidates (not conclusions)

The purpose of the processing is to give the user an explanation of their own
official letter in a language they read. Each step below lists the candidate
legal bases and the question the founder or a lawyer must answer. No basis is
selected here.

| Step | Data | Candidate bases | Question for founder/legal |
|---|---|---|---|
| L1. On-device OCR, redaction, Text Review, Redaction Preview | D1 to D4 | Possibly outside the controller's processing altogether: the software runs on the user's device and the controller has no access to the data. Alternatively art. 6(1)(b) as part of the service. | Q-L1: Is the app developer a controller for purely on-device processing it never receives? If yes, what basis and what does the privacy policy need to say about it? |
| L2. Sending redacted text to the proxy and provider; receiving the explanation | D5, D6, D8, D10 | Art. 6(1)(b) performance of a contract (the user asks for the explanation); art. 6(1)(a) consent (the "Send for explanation" tap after seeing the text); art. 6(1)(f) legitimate interest. For the **special-category** content that letters often carry: art. 9(2)(a) explicit consent is the realistic candidate; the other art. 9(2) grounds do not obviously fit a private app. | Q-L2a: Which art. 6 basis, and is there a Norwegian preference between contract and consent for a free app? Q-L2b: Is the "Send for explanation" tap, after the Privacy Promise and the Redaction Preview, sufficient as **explicit** consent under art. 9(2)(a), and does it need its own wording in Somali? Q-L2c: Does the withdrawal of consent have any practical meaning when nothing is stored server-side? |
| L3. Residual national ID numbers that the redactor misses | part of D5 | Art. 87 lets member states set conditions for national ID numbers; Norway's personopplysningsloven does so (founder/legal to confirm the section). The design intent is that no ID number is ever processed by us; a miss is an incident, not a basis question. | Q-L3: What does a redaction miss mean legally: a personal data breach under art. 33/34 that must be assessed and possibly notified to Datatilsynet within 72 hours, or an accepted residual risk documented here? On a zero-retention route, is there anything to delete at the provider? |
| L4. Proxy operational logs and rate limiting | D8 | Art. 6(1)(f) legitimate interest: security, abuse prevention, cost control. Requires a documented balancing test. With R-24 the persisted log holds no personal data; the IP is processed transiently in memory. | Q-L4: Confirm legitimate interest for the transient IP processing and the log retention period (7 days proposed). |
| L5. Opt-in device-only history | D11 | As L1: on the user's device, no controller access. The user is, in substance, storing their own document. | Q-L5: Same as Q-L1. Does the controller carry any art. 32 security obligation for data it never receives, or is R-11 (encryption at rest) a product-quality choice rather than a legal one? |
| L6. On-device counters | D13 | As L1 in MVP. If PRD Q17 ever allows sending aggregated counts, that is new processing: art. 6(1)(f) or 6(1)(a). | Q-L6: If counts are ever sent, do aggregated content-free counts need consent, and what must change in the Privacy Promise? |
| L7. Personal data of third parties inside the letter (addressee if not the user, case worker name, employer, landlord) | part of D5 | The user, not the controller, decides to send it; the controller's basis for forwarding it is the same as L2 (contract or legitimate interest), but the third party has not consented and cannot be informed by us. | Q-L7: Is scanning a spouse's or parent's letter an accepted use (PRD Q19)? Does the app need the user to confirm "this letter is mine or I am helping the person it is addressed to"? What does art. 14 (information to data subjects whose data we did not get from them) require, and does the art. 14(5)(b) disproportionate-effort exception apply? |
| L8. Children | all | The Privacy Promise says the app is for adults (PRD A8, Q8). | Q-L8: Is a statement enough, or is any age mechanism expected given the audience includes teenagers who help parents? |
| L9. Is this DPIA itself mandatory? | all | Art. 35(3)(b) (large-scale processing of special categories) and Datatilsynet's list of processing that always requires a DPIA (founder/legal to confirm whether "vulnerable data subjects" and "new technology" entries apply). | Q-L9: Is a formal DPIA mandatory, and is prior consultation with Datatilsynet (art. 36) needed? Who signs it off? |
| L10. Transparency language | all | Art. 12 requires information in clear and plain language. The audience reads Somali. | Q-L10: Must the privacy policy and the Privacy Promise exist in Somali (and simple Norwegian and English) for the processing to be transparent to this audience? Our recommendation is yes regardless of the legal answer. |
| L11. Processor contract form | D5, D10 at the provider | Art. 28(3) requires a contract "in writing, including in electronic form". Every shortlisted provider offers a DPA incorporated by reference into click-through terms; none offers a signature to a controller of this size. | Q-L12: Does incorporation by reference satisfy art. 28(3) and guardrail 2's "signed DPA"? (Legal question 18.) |
| L12. A second processor for machine translation (not adopted) | D10 fields `summary_nb_easy`, `summary_so`, if scenario B were adopted | Same bases as L2 would have to extend to a second recipient; art. 28 contract with the MT vendor; transparency text naming two processors. | Q-L13: Does scenario B require a new art. 28 assessment and a privacy-policy change? (Legal question 21.) |

---

## 6. Necessity and proportionality

Each design choice below reduces the data processed to what the purpose needs.
These are the reasons the privacy-reviewer prefers the current design and
would object to loosening it.

**Why text only, never the image (PRD A7, non-goal 16).** The image contains
everything on the page: the ID number, the addressee's full name and address,
handwriting, stamps, and anything lying next to the letter on the kitchen
table. Text extracted on the device can be inspected and redacted before it
leaves; an image cannot be redacted reliably on a phone. The explanation
needs the words, not the picture. Sending the image would also make the AI
provider a processor of the ID number in every letter, which guardrail 1
forbids. Cost: OCR errors reduce explanation quality. That cost is paid for
with Text Review and the low-confidence path, not with more data.

**Why redaction before sending, on the device.** The fødselsnummer is the one
field that uniquely identifies the person across every Norwegian register. It
is not needed to explain a letter. Removing it on the device, before any
network step, means no system we operate or rent ever handles it. Showing the
result on Redaction Preview means the removal is visible to the user, not a
promise. The redactor is deliberately narrow (ID numbers only) because a
broader redactor that strips names and amounts would also strip the sentences
the explanation depends on (PRD Q6 asks the founder whether to widen it).
Phase 4 chose **recall over precision** inside that narrow scope: confusable
letters are mapped before the checksum, separators and line breaks are
tolerated, a labelled run is removed even when the checksum fails, and no
structural day/month check is applied, because a missed ID number is worse
than a lost account number (`ai-pipeline.md` 2.6). The accepted residual is
that roughly 1 in 121 bank account numbers passes the fødselsnummer checksum
and is removed; the user still has it on paper. Phase 10 widened the removal to the
forms that Norwegian paper forms print (two boxes, one box for each digit, a sign
in the middle, headings between the parts, the last five digits alone). It is not
complete: risk R1 names what is still missed.

**Why no storage by default (guardrail 1, PRD non-goal 5, feature 18).** The
purpose is served the moment the user has read the explanation. Any copy kept
after that is a liability: on a shared or stolen phone, in a backup, or in a
breach. Default-off history means the common case leaves no trace. Opt-in
history exists only because JTBD 8 names a real need, and even then it is
device-only, excludes the photo, is encrypted at rest (R-11), is excluded from
backup (R-6), and is deleted in full when history is turned off.

**Why no server-side storage at all.** The proxy keeps no bodies (R-2) and,
after Phase 4, no IP addresses in its logs either (R-24). This removes an
entire class of risk (breach of a letter database) and means the controller
cannot be compelled or tempted to use letters for any other purpose. It also
makes most data subject rights trivially satisfied (section 8).

**Why no analytics on content (guardrail 1, PRD non-goal 10, section 6).**
Product metrics are counted on the device from screen events and enums. No
recognised text, summary, sender name, date or amount is ever counted, even
locally. Counts do not leave the device in MVP; PRD Q17 asks the founder
whether aggregated counts ever may. The reviewer's position: the "nothing
leaves your phone except the text you approved" promise is worth more to this
audience than any dashboard, and if counts are ever sent they must be
aggregated, content-free, opt-in, and the Privacy Promise must change first.

**Why the proxy exists.** It keeps the API key off the device and, as a
side-effect worth protecting, it hides the user's IP address from the AI
provider (R-1). Without it, the provider could correlate letters by IP. It
also verifies quotes and scans output before anything reaches the phone, so
a bad model response degrades to "we're not sure" rather than to a wrong
deadline.

**Why no account and no attestation (PRD non-goal 4; decision 2026-12-20).**
Nothing identifies the user or the install to us. Abuse control is a
per-IP token bucket in memory under a rotating salt, the lightest control
that works; attestation would have added a per-install identifier and was
rejected.

**Why the UI language is not sent (Phase 4, `ai-pipeline.md` 3.1).** All
three summaries and all three texts of every "what the letter says" item
come back in one response, so the language code had no purpose in the
request, and "Somali" plus a UDI letter is a stronger ethnicity-adjacent
signal than either alone. The same decision pinned the `Accept-Language` and
`User-Agent` headers to constants, closing the leak that would otherwise
have made removing the field pointless. R-8 and risk R14 are closed.

**Why the model never emits a URL.** It chooses a key from a closed list;
the proxy resolves the key; the client renders the link only if the URL
equals the canonical URL in its shipped allowlist. Deep links are excluded
because choosing a path is choosing a URL by another name (guardrail 6).

**Why one processor, not two (decision 2026-12-20, MT evals-only).** A
machine-translation API in the production path would send a summary of every
letter to a second company for a gain the Phase 4 evals have not yet shown
to exist. The same quality question can be asked of the EU LLM route already
in use, which adds no processor. Until the evals show that the LLM's Somali
drifts in ways only an independent engine can catch, the privacy cost is
not justified (R-28).

---

## 7. Risks to data subjects

Likelihood and severity are the reviewer's judgement before mitigation;
residual is after the listed mitigations. Scale: low / medium / high.

| # | Risk | Likelihood | Severity | Mitigation | Residual |
|---|---|---|---|---|---|
| R1 | **Redaction miss.** OCR splits or misreads a digit, inserts a space or line break, or the number is printed in a form the redactor does not know, so the ID number is sent. | medium | high | Specified in `ai-pipeline.md` section 2 (R-23 makes it the single spec). **Covered now:** separators and line breaks, confusables mapped before the checksum (R-17), labelled runs of 10 to 12 digit-like characters also when the checksum fails (R-18), H-numbers, numbers in two boxes, one box for each digit from nine digits on, boxes with a sign in the middle, a heading between the parts, typed numbers with blanks beside their signs (`dd. mm. yy - nnnnn`), twelve more labels and labels behind `|` or `:` (P201), and the last five digits alone beside their label or a labelled date of birth. Redaction Preview shows exactly the text that is sent. 30-string recall set in a valid-substitution mode with generated numbers that are never written down (`evals/README.md` 6), 30 of 30 required; provider zero retention for the pinned model class (R-21) so a miss is not retained; no digit run of 10+ in free-text output so a miss is not echoed into the result (R-22); incident procedure (Q-L3), not written yet. | **Letters in type: low-medium. Forms with one box for each digit: not low.** Still missed, with the figures of `ai-pipeline.md` 2.6 (test pictures, not real letters): one box for each digit, 46 of 360 with narrow boxes and 136 of 360 with wide ones; a misread digit without a label near it; a date of birth with a four-digit year and five digits without a label (the last five are sent); boxes with a sign that stands twice or with `/` or `:`; a boxed number with one more boxed digit behind it, about 3.6 % of one shape; a typed number with seven blanks or more and no sign, or where signs and pairs are mixed with single digits; a misread number behind a label that is not on the list ("ID.nr.", "F-nummer"). **Removed too much near an ID label** (safe for the number, but a deadline can be lost): an appointment with a short year (`05. 12. 26 - 12:00`), a period with short years (`01.01.27 - 31.01.27`), two phone numbers on one line. **What the user is told:** the app shows the text and the count, but does not say yet that a number can have been missed or what to do then, and it says "Sent without your ID number", which can be false (P10-1; the words are the founder's). A missed number is also kept in a saved letter. |
| R2 | **Third-party letters.** The user scans a spouse's, parent's or child's letter. That person's name, address, finances or health leave the device without their knowledge (PRD Q19). | medium | medium | Privacy Promise states the app is for the user's own letters (pending Q19); nothing stored by default; ID number removed regardless of whose it is. | medium. This is a legal and ethical question (Q-L7), not one the design can close. Helpers are a named secondary user, so the use is foreseeable. |
| R3 | **Special-category inference by the AI provider.** The provider receives text that reveals health, immigration status or debt and could, in theory, retain, train on, or have staff read it. | low (with a shortlisted route) | high | EU/EEA region pinned without fallback (V1), DPA in force, contractual no-training clause (V4, still "verify" on the cloud side for routes 2 and 3), zero retention for the pinned model class (V5, R-21), no human review of content, model vendor without access to prompts on routes 2 and 3; proxy strips IP and sends no identifier so letters cannot be linked to a person; no account. | low, once V4 and V7 are closed in writing for the chosen route. |
| R4 | **Proxy logging by mistake.** A default framework logger, a debug flag left on, a CDN/WAF with body inspection, or an error handler that dumps the request writes letter text to a log. | medium | high | P2 canary test on every path including error paths and the provider's echoed error body, in CI against production logging configuration, release blocked on any hit (R-2); fixed log field list (P3, R-24); CDN/WAF body logging off (R-4); provider error bodies never returned to the client (`architecture.md` L23); change control re-runs the test (P17). | low; the test makes the control repeatable rather than a one-time review. |
| R5 | **Device theft or shoulder-surfing with history on.** Saved explanations and letter text are readable by whoever holds the unlocked phone, or by forensic tools on a locked one. | medium | high | History off by default; History list shows sender, type and dates only, no summary text; plain-file store with Data Protection Complete per file (R-11); "Delete all" and "Delete all data" one tap from Settings; Privacy Cover (R-14). A letter left open is a second way in: see D1 (P10-5). Optional: Face ID / passcode to open History (R-19, founder to decide). | medium. An unlocked phone in the wrong hands exposes history; that is the user's trade-off, made explicit on the history explanation sheet. |
| R6 | **Screenshots and clipboard.** The user screenshots a Result and shares it (their choice), or a copy action or data detector puts letter text on the pasteboard or hands an address to Maps. | medium (screenshots), low (clipboard) | medium | No copy action, no share sheet, data detectors and Live Text off in renderers (R-15, P4-11 L31); the Result contains redaction tokens, so a screenshot never carries the ID number; Privacy Cover (R-14). User-initiated screenshots cannot and should not be blocked. | low to medium; what remains is the user's own choice. |
| R7 | **Crash reports or logs containing text.** A crash during OCR or rendering captures the string being processed, or a developer log line includes the recognised text. | low | high | No third-party SDK (R-16); one logging facade with static messages only, `print` banned by build phase, sensitive types describe as counts (`architecture.md` C-9, 3.3); `OSLogStore` test with a canary (9.7); Apple crash reports contain stack traces, not heap strings, in the normal case. | low. |
| R8 | **Backend abuse exposing cost.** Scripted use of the free proxy drives up provider cost. | medium | medium (cost to controller) | Per-IP token bucket in memory keyed by `HMAC(rotating salt, ip)`, proposed 6/min and 40/h (founder to tune for shared Wi-Fi); size caps; no attestation and no install token (decision 2026-12-20), so no per-install identifier exists anywhere. | low for privacy (closed: no identifiers); cost residual accepted and watched via the request counter. |
| R9 | **iCloud / Finder backup of the history store.** Default iOS behaviour backs up the app container, so saved letters would exist in the user's iCloud account, contradicting "stays on this phone only". | high (if not addressed) | medium | R-6: `isExcludedFromBackup` on the directory and every file; attribute asserted by test (9.5); History sheet copy says saved letters are not included in backup (S2). | low. |
| R10 | **Response cached on disk by iOS.** `URLSession` writes HTTP responses to `URLCache` by default, so the JSON explanation (letter content) could sit on disk even with history off. | high (if not addressed) | medium | R-10: ephemeral session, `urlCache` nil, `Cache-Control: no-store`, no background session; no-disk-write test (9.4); `removeAllCachedResponses` on Delete all data. | low. |
| R11 | **Over-trust and harm from a wrong explanation.** A hallucinated or missed deadline costs a right to appeal. | medium | high | Verbatim quote required for every claim, verified on the proxy and again on the client (guardrail 3); unanchored relative deadlines never computed; the deadline date must be derivable from the quoted sentence, and an absolute one must be a time limit of the letter; every date and every number of days, weeks or months in the explanation must stand in the letter, otherwise no explanation is shown (these three only in the app until `ai-pipeline.md` 9.1 is done); original text always shown (guardrail 4); low-confidence fallback (guardrail 5); disclosure on every result screen (guardrail 7); advice-pattern scan with regeneration; eval hard requirements (0 unverifiable deadlines, 0 advice hits) block release. | medium; this is the product's central quality risk and is owned by the AI pipeline evals. The known false deadlines and lengths that still pass, and the right ones that are lost, are listed in `ai-pipeline.md` 7.2. |
| R12 | **Misidentification as an official service.** A user believes the explanation is NAV's own position and acts, or shares documents, on that basis. | medium | medium | Design tone rule; "Made by [founder/company]"; "not legal advice" on the first-result sheet; About row denies affiliation by name (screens.md); founder question F-7 and finding F11. | low to medium. |
| R13 | **Privacy copy that is not true at ship time.** The Privacy Promise says "Nothing is stored, nothing is used for training" before a provider is chosen. | medium | medium | Copy marked conditional (F2, S1); every promise mapped to a verified contract clause or a code path before Gate 6; for the shortlisted routes the retention statement can be made true by choosing the pinned model class and `none` mode (R-21). **Waiting for the DPA today:** "not used for training" (`privacy.row3`) and the policy page that repeats it. "Privacy policy" in Settings opens only the four promise lines: no controller, provider, rights or counters (P10-8). **Not fully true for another reason:** "ID numbers are removed" and "Sent without your ID number" (R1, P10-1), and "Nothing is saved" as long as Apple's scanner is not tested (D1). | low if the mapping is done; it is not done. |
| R14 | **UI language as an ethnicity signal to the provider.** | — | — | **Closed.** The field is not sent and the headers are pinned (`ai-pipeline.md` 3.1, 3.2). | none. |
| R15 | **Prompt injection via the letter.** A letter (or a fraudulent letter) contains text addressed to the model that tries to hide a deadline or change the output. | low | high | System prompt rule 10 treats delimited letter text as data; `possible_injection` caps confidence at medium; schema and quote verification mean an injected claim without a verbatim quote is dropped; eval L19 is a hard requirement. | low. |
| R16 | **Use of the app revealed by network metadata.** The proxy hostname is visible to the local network and resolver (D19). | medium | low | Non-descriptive hostname; encrypted DNS where available (`architecture.md` L29). | low. |
| R17 | **A second processor added without reassessment.** Convenience leads to a machine-translation call in the proxy (scenario B or hybrid) before the vendor is pinned, contracted and this DPIA revised; or an eval script is pointed at a real letter. | low | high | Decision 2026-12-20 (MT evals-only); R-28; the eval script lives outside the app and proxy and reads only `evals/letters/`; any production MT call requires the section 2 conditions and privacy-reviewer sign-off (the reviewer may block). | low. |

### 7.1 Before a real letter

From the privacy review of Phase 10, section 5. What is built says so; the rest is open.

1. **Before a real letter is scanned, also without sending it:** V-C on a phone (R-27);
   the look into the temporary folder and the scanner's folder after Done, before the
   next start (P10-2: the emptying is built, D1); file protection on a locked phone.
2. **Before a real letter is sent:** the DPA in force and V1 to V11 answered; retention
   mode `none` (R-21, still missing in the founder's checklist); the words of P10-1; a
   decision on each form in R1 that is still sent, after a test on a phone with made-up
   forms; a plan for a number that got through (legal question 5); a real privacy policy
   (P10-8); a label on the line above a phone number, such as "Faks:", is seen, so that
   nobody calls a wrong number about their letter (P10-9).
3. **Before TestFlight:** P10-4 (a word when a deletion fails), P10-5 (a letter left
   open) and P10-6 (the letter-type totals), all three the founder's. P10-3 (website data)
   and P10-7 (rules against new ways out) are built; P10-3 needs the phone.

---

## 8. Data subject rights

Nothing is stored server-side, and nothing identifies a user to the
controller. This has two consequences that the founder/legal must confirm:

1. **Access, rectification, erasure, restriction, portability (art. 15 to
   20) at the controller.** The controller holds no personal data about any
   identifiable user after a request completes. With R-24 the proxy's
   operational log holds no IP address at all. The reviewer's candidate
   reading: art. 11 (processing which does not require identification)
   applies, so the controller may respond to a rights request by explaining
   that it holds nothing it can attribute to the requester. **Founder/legal
   to confirm (Q-L11).** The privacy policy must say this plainly, in the
   user's language.
2. **Rights exercised on the device.** The practical way a user accesses,
   exports or erases their data is the app itself, because that is the only
   place it exists:
   - **Access and portability:** the saved Result shows everything stored for
     that letter (JSON rendered, redacted text, saved date). There is no
     export in MVP (no share sheet, R-15). If the founder wants art. 20
     portability as a feature, a per-letter export to Files would be the
     most privacy-preserving form; it is not needed for compliance if the
     controller holds nothing (Q-L11).
   - **Erasure:** "Delete this", "Delete all saved letters", "Turn off
     history" (which deletes), and "Delete all data".

**What "Delete all data" must cover (R-20).** `architecture.md` 4.5 now
enumerates it: store that a deletion was asked for, so that one that is cut short
goes on at the next start; cancel any in-flight request and drop the session; remove
Application Support/History/ recursively; remove Caches/ and tmp/; purge
`URLCache`; remove the app's `UserDefaults` domain (settings, counters,
flags, last-asked date); remove any Keychain items (none expected); reset
to Language Select. It also asks iOS to clear the website data of the page inside
the app (D17, P10-3); only a phone can confirm that. **One thing is missing:** when a
letter cannot be deleted the app tries again but does not say so (D11, P10-4). The plain-file store means there are no WAL or SHM side
files to chase.

It does not need to cover (and cannot): Apple's crash reports already sent,
the user's own screenshots, Safari history from allowlisted links, the Phone
app's call log, or the iOS app-switcher snapshot (kept neutral by the Privacy
Cover). The confirm sheet says so in one line (`confirm.delete_everything.note`).

**Right to object and to withdraw consent.** With no server-side storage,
withdrawal is effected by not sending the next letter. If consent is the
chosen basis (Q-L2), the privacy policy should say that withdrawing consent
does not affect processing already completed and that no data remains to be
deleted on our side.

**Complaints.** The policy must name Datatilsynet as the authority to complain
to (founder/legal to confirm) and give the controller's contact details
(PRD Q4).

---

## 9. Transfers and the provider verification list

**Requirement: all processing of letter text takes place in the EU/EEA.**
Norway is in the EEA, not the EU, so "EU-region" in the guardrails should be
read as EU/EEA throughout (founder/legal to confirm, legal question 17).
`docs/provider-comparison.md` writes "EU/EEA" and records, per route,
whether processing is inside EU member states (routes 2, 3, 7, which satisfy
even the strict reading), inside "EU and EFTA" (route 6), or inside a region
whose own definition names Norway (route 5).

**Since Gate 4:** route 2 was chosen (2026-12-21), so the notes for routes 3 and 6
are kept as a record only. No written answer to V1 to V11 is recorded yet; the
founder's checklist (`docs/verification/phase-9-founder.md`, item 4) asks for them.

**Status at Gate 4.** The comparison cites a provider page or contract clause
for every factual cell or marks it "verify" (15 verify cells in total, listed
in its section 10). The reviewer found no claim presented as fact without a
source beyond two summary-matrix simplifications (privacy review P4-8). The
V-list below is annotated with what the shortlisted routes have closed and
what remains. **The same V1 to V5 would have to be answered for any
machine-translation vendor before scenario B of `docs/translation-api.md`
could be adopted** (that document's section 10 lists the vendor-specific
points; none is closed).

| # | What to verify | Why | Evidence required | Gate 4 status (routes 2 / 3 / 6) |
|---|---|---|---|---|
| V1 | Processing region can be pinned to the EU/EEA for inference, including any fallback or overflow routing | Transfer rule; a "best effort" EU region is not enough | Documentation page or contract clause naming the region and stating no routing outside it | 2: cited; immutable destination list per source Region; **read back from Stockholm or Frankfurt before signing**. 3: cited, EU multi-region only. 6: cited, EU/EFTA; data centres to be asked. |
| V2 | Sub-processor list, with locations, and a notification mechanism for changes | Art. 28(2) and (4); a US sub-processor with access to content is a transfer | Published sub-processor list, DPA clause | All three cited. 6: map which touch content. |
| V3 | Art. 28 DPA in force for a controller of our size, under EU/EEA law | Guardrail 2 | The DPA document and how it attaches | All three: incorporated by reference, cited. **No signature on any route: legal question 18.** |
| V4 | No training on customer data, contractual, not just a settings toggle | Guardrail 2 | DPA or terms clause, quoted | 2: model vendor's terms cited; **AWS's own sentence still "verify"**. 3: Google's commitment cited for Google models; **partner-model clause "verify"**. 6: **default state "verify"**. |
| V5 | Retention of request and response content: zero retention available, or the exact abuse-monitoring retention (days) and who can access it | Risk R1, R3 | Documentation, quoted; if human review for abuse exists, how to opt out | 2: self-serve `none`, nothing stored for the Sonnet/Haiku 5.5 class, cited. 3: no abuse logging for the same class without CVP, cited; cache applicability "verify". 6: **days "verify"**, ZDR discretionary. **R-21 pins the model class on any route.** |
| V6 | Logging of prompts for debugging or quality, on by default or off | Guardrail 2 | Documentation | 2 and 3: off by default, cited; 3: the optional "30-day logging" must stay off. 6: via ZDR only. |
| V7 | Support and engineering access to content: can staff outside the EU/EEA read request content when handling an incident | That is a transfer and a confidentiality risk | DPA access-control clause | **Open on all routes**; ask before signing. |
| V8 | Whether the provider is the model developer or a reseller, and which party is the processor | Determines who signs the DPA and whose retention applies | Terms | 2 and 3: cloud platform is processor, cited. 6: Mistral is both. |
| V9 | Security certifications and breach notification time to the controller | Art. 28(3)(f), art. 33 | Certificates, DPA clause | Not covered by the comparison; pull from AWS Artifact / Google / Mistral trust pages before signing. |
| V10 | Data residency of the *proxy host*: region, log storage region, CDN edge behaviour | The proxy sees IP addresses in transit | Hosting documentation | Separate decision; `ai-pipeline.md` P13, P15. |
| V11 | If any transfer outside the EU/EEA remains (for example a US parent company with theoretical access), the transfer mechanism and a transfer impact assessment | Chapter V | Founder/legal to assess | **Legal question 19**: routes 2 and 3 have US parents even with EU-pinned processing; route 6 does not. |

Somali output quality is a product criterion, assessed in Phase 4 evals; it
is not a privacy criterion and must not outweigh V1 to V7.

---

## 10. Open legal questions for the founder

Numbered for reference from the privacy reviews and later phases. The
reviewer's recommendation, where it has one, is in brackets; it is a privacy
preference, not legal advice.

1. **Controller identity** (PRD Q4). **Decided by the founder, 2026-12-21: the
   founder as an individual.** Still open: the contact address for the privacy
   policy and for Datatilsynet.
2. **Art. 6 basis for sending the text** (Q-L2a). Contract or consent? [No
   preference; consent wording would need to be in Somali.]
3. **Art. 9 explicit consent** (Q-L2b). Is "Send for explanation", after the
   Privacy Promise and Redaction Preview, sufficient as explicit consent for
   special-category content, or is a dedicated statement needed on
   Redaction Preview? [Recommend one plain line on Redaction Preview: "This
   text may contain health or money details. Send it only if you want an
   explanation." Founder to judge whether it frightens the primary user.
   screens.md reserves the slot `redact.sensitive_note`.]
4. **On-device processing and controllership** (Q-L1, Q-L5). Is the developer
   a controller for OCR, redaction and history that it never receives? What
   must the policy say about it?
5. **Redaction miss as a breach** (Q-L3). Is a known miss a notifiable
   personal data breach? What is the incident procedure with the provider?
   On a zero-retention route, is there anything to delete?
6. **Third-party letters** (Q-L7, PRD Q19). Accepted use or not? Is a
   confirmation line needed? Does art. 14 apply, and does the
   disproportionate-effort exception cover it? [Recommend accepting the
   helper use, with the Privacy Promise saying "Scan your own letters, or
   letters of someone who has asked you to help."]
7. **Proxy logs** (Q-L4). Confirm legitimate interest for transient IP
   processing in the rate limiter and the 7-day retention of logs that,
   with R-24, hold no personal data.
8. **Device attestation.** **Resolved by decision 2026-12-20: not adopted.**
   Kept so the question is re-asked if abuse forces a change.
9. **Is this DPIA mandatory, and is prior consultation needed** (Q-L9)?
   Who signs it off?
10. **Transparency in Somali** (Q-L10). Must the privacy policy exist in
    Somali? [Recommend yes, in-app, bundled as text, so reading it needs no
    network and no Safari; the architecture now plans exactly this.]
11. **Data subject rights with no server-side data** (Q-L11). Does art. 11
    apply, and is the proposed "we hold nothing we can attribute to you"
    response acceptable?
12. **Children** (Q-L8). Is the adults-only statement sufficient?
13. **Usage counters** (PRD Q17, Q-L6). Never, opt-in, or TestFlight only?
    Any change here changes the Privacy Promise, the App Store privacy label
    and section 3 of this document. Added in Phase 10: the totals for each letter
    type are stored on the phone and go into the user's iCloud backup, although
    nobody reads them. Are they personal data there, and must the policy name them?
14. **Redaction scope** (PRD Q6). ID numbers only, or also names, addresses,
    KID and account numbers? Widening it reduces the data sent and the
    third-party risk, at a cost to explanation quality.
15. **Payment provider** (PRD Q14). App Store IAP, Vipps, both or none? A
    non-Apple provider adds a processor and identifies the user.
16. **App Store privacy label.** With no identifier, no attestation and no IP
    in persisted logs, can the app truthfully claim "Data Not Collected"?
    Founder/legal to check Apple's definitions against the final
    architecture.
17. **"EU" versus "EU/EEA"** in the guardrails. Confirm that a Norwegian host
    or provider satisfies guardrail 2.
18. **"Signed DPA" versus incorporation by reference** (Q-L12). Every
    shortlisted provider offers its DPA by incorporation into click-through
    terms. Does that satisfy art. 28(3) and guardrail 2? [If yes, reword
    guardrail 2 to "DPA in force (signed or incorporated by reference)".]
19. **Transfer impact assessment for US-parented processors** (V11). Routes
    2 and 3 pin processing to the EU but have US parent companies; route 6
    does not. How much weight does this carry against the stronger
    documented retention guarantees of route 2?
20. **Redaction scope additions.** (The founder confirmed the label rule itself on
    2026-12-21; what is left is the wording question.) Confirm that the label rule (remove a
    labelled 10 to 12 digit run even when the checksum fails) and H-numbers
    sit within A6 "ID numbers only", and that the Privacy Promise sentence
    "ID numbers are removed on your phone" still describes them. [Reviewer:
    yes to both.]
21. **Machine translation in production** (Q-L13, `docs/translation-api.md`
    section 8). Does scenario B (sending `summary_nb_easy` to a
    machine-translation API to produce `summary_so`, or the hybrid
    back-translation check on `summary_so`) require a new art. 28
    assessment of the MT vendor and a change to the privacy policy and the
    AI-disclosure copy to name two processors? [Reviewer: yes to both, and
    the DPIA must be revised first; the decision of 2026-12-20 keeps MT
    evals-only, so nothing is needed now. The question is recorded so that
    scenario B cannot be adopted by drift.]
22. **"Are removed", when some are missed** (Phase 10, P10-1). May the Privacy
    Promise and the history sheet say that ID numbers "are removed", and the app
    "Sent without your ID number", when we know that some printed forms are missed
    (R1)? What must the user be told before sending? [Reviewer: say what we know,
    "the ID numbers we found were removed", and tell the user what to do when they
    still see one. The founder writes the words.]

Questions 3 (explicit consent), 5 (a missed number), 6 (other people's letters), 10
(Somali policy) and 18 (DPA by reference) are still open as well. The Phase 10 review
closed none of them.

---

## Requirements register

Status column added at Gate 4; rows that changed in Phase 10 say so. "Specified" means a Phase 4 document states
the requirement in implementable form; "Open" means it still needs a
decision or a document change; "Closed" means no longer applicable.

| ID | Requirement | Owner | Status (Gate 4) |
|---|---|---|---|
| R-1 | Proxy never forwards the client IP or any device identifier to the provider | ios-architect / ai-pipeline-designer | Specified: `ai-pipeline.md` P4 |
| R-2 | Proxy keeps no request or response bodies, with a test that proves it | ios-architect | Specified: P2 canary test; `architecture.md` 9.6 |
| R-3 | Proxy operational log fields and retention stated; at most 7 days | ios-architect | Specified: P3; retention pending legal 7 |
| R-4 | Any CDN/WAF/load balancer has body logging off | ios-architect | Specified: P13 |
| R-5 | Confirm Vision and VisionKit paths used are on-device only | ios-architect | Open: evidence standard in R-27; spike V-C |
| R-6 | History store excluded from iCloud and Finder backup | ios-architect | Specified: `architecture.md` 4.2, test 9.5 |
| R-7 | Redactor never logs, caches or persists matches, in any build configuration | ios-architect | Specified: `ai-pipeline.md` 2, `architecture.md` 3.4 step 7 |
| R-8 | Justify or drop the UI language code in the request payload | ai-pipeline-designer | **Closed: dropped** (`ai-pipeline.md` 3.1) |
| R-9 | If attestation is adopted, the token is never logged beside the request body | ios-architect | **Closed: attestation not adopted** |
| R-10 | Ephemeral URLSession, no URLCache, `Cache-Control: no-store` from the proxy | ios-architect | Specified: `architecture.md` 3.6; P10(i), P12 |
| R-11 | History store uses iOS Data Protection class Complete | ios-architect | Specified: `architecture.md` 4.2 |
| R-12 | No Spotlight indexing, no Siri donation, no share sheet for letter data | ios-architect / ui-designer | Specified: `architecture.md` 4.2, L8 to L11, L17 |
| R-13 | Counters stored as aggregates, not timestamped event logs | ios-architect | Specified: `architecture.md` 4.3 (one last-asked date accepted) |
| R-14 | Privacy Cover so the app switcher snapshot shows nothing | ios-architect / ui-designer | Specified: C-12, L14; spike V-F |
| R-15 | No copy action on letter text or summaries in MVP | ui-designer | Specified: `SensitiveText`, L16 |
| R-16 | No third-party crash or analytics SDK; no letter text in logs or assertions | ios-architect | Specified: C-8, C-9, L1 to L4, test 9.7 |
| R-17 | Redactor tolerates separators, line breaks and common OCR digit confusions before checksum | ios-architect / ai-pipeline-designer | Specified: `ai-pipeline.md` 2.2 |
| R-18 | Remove labelled 10 to 12 digit runs that fail mod-11 | ai-pipeline-designer, founder to confirm | Specified: `ai-pipeline.md` 2.4. **Confirmed by the founder, 2026-12-21** (the wording question stays, legal 20). Phase 10: twelve labels added, and a label may stand directly behind `|` or `:` (P201). A label that is not on the list still finds nothing (R1) |
| R-19 | Optional Face ID / passcode gate on History | founder to decide, ui-designer | Open: `architecture.md` Q7 |
| R-20 | "Delete all data" covers the full list in section 8 | ios-architect | Phase 10: built, and a deletion that was cut short goes on at the next start; website data is cleared too (P10-3, to be confirmed on a phone in Phase 11). Open: a word to the user when it fails (P10-4) |
| R-21 | Proxy pins provider model IDs to the zero-retention class and sets the account retention mode to `none` (or the route's equivalent) so a model that requires retention fails closed; re-verified at every model change | ios-architect / founder | **New** (P4-8). Phase 10: retention `none` is still missing in `docs/verification/phase-9-founder.md` |
| R-22 | No run of 10 or more digit-like characters in any free-text output field (summaries, `what_to_do[].text_*`): prompt rule plus proxy scan with one regeneration, else the field is blanked; quotes and `contact.phone` exempt | ai-pipeline-designer | **New** (P4-6) |
| R-23 | `ai-pipeline.md` section 2 is the single redaction specification; the architecture and tests implement it verbatim; no structural day/month validation; sentinel `[ID number removed]` | ios-architect | **New** (P4-1) |
| R-24 | No IP address, raw, truncated or hashed, in any persisted proxy log; rate-limit state in memory only under a rotating salt; a platform limiter that persists IPs is documented under R-3 | ios-architect | **New** (P4-2) |
| R-25 | ID-label matching on word boundaries; "KID-nummer" is not an ID label; negative control in the recall set | ai-pipeline-designer | **New** (P4-7) |
| R-26 | The offline sentence is shown only when zero request bytes were sent and the error is in the offline class; everything else shows the service sentence | ios-architect | **No longer applicable (V-G fallback, decision 2026-12-20):** there is no offline sentence. Every failure shows the service sentence |
| R-27 | Evidence standard for R-5: Apple documentation citation, airplane-mode OCR test, network-observation run, repeated per supported iOS major version at each release | ios-architect | **New** (architect question 4) |
| R-28 | No machine-translation call carries user letter text or any field derived from it (`summary_*`, `what_to_do[].text_*`, quotes) unless the founder adopts scenario B of `docs/translation-api.md` after a revision of this DPIA with privacy-reviewer sign-off. Evaluation use is limited to the synthetic letters in `evals/letters/`, runs outside the app and the proxy, and uses an EU endpoint | founder / ai-pipeline-designer / ios-architect | **New** (translation-api.md; decision 2026-12-20, MT evals-only) |
| R-29 | The app refuses every redirect and every login question from a server, because answering either sends the letter a second time | ios-architect | **New** (Phase 10). Built: `architecture.md` 3.6, L32 |
| R-30 | A tap does not count right after a screen has come (about half a second), so that a second tap cannot send, consent or delete by mistake; "Turn on history" is locked longer | ios-architect / ui-designer | **New** (Phase 10). Built for the screens, sending, the history sheet, the AI sheet, the page prompt, Error Unreadable, the sender picker and the last buttons of a result (P197, P198, P217, P219). A red button pressed within a second after its question opened deletes nothing and asks again (P189). Not every place has a test of its own; quick double taps are on the phone list of Phase 11 |

---

## Change log

| Date | Change | Source |
|---|---|---|
| 2026-12-20 | First draft (Phase 3). | privacy-review-phase3.md |
| 2026-12-20 | Phase 4 revision: section 1 rewritten for the final payload and verification steps; section 2 processors updated to the shortlist and the incorporation-by-reference point; D3 (label rule, H-numbers, count not sent), D5 (retry bytes), D7 (not sent), D8 (pinned headers, no IP in logs), D9 (attestation not adopted), D10 (full schema, R-22), D11 (plain-file store), D13 (one date), D15, D16 updated; D19, D20 added; diagram redrawn with client verification, rate limiter, no-IP log, E1/E2 relabelled; L11 added to legal bases; section 6 gains redaction recall-over-precision, no attestation, UI language removed, no model URLs; R1, R3, R4, R5, R6, R7, R8, R10, R11, R13 mitigations updated, R14 closed, R15 (injection) and R16 (network metadata) added; section 8 points to the architecture's enumeration; section 9 annotated with Gate 4 status per route; legal questions 8 resolved, 18 to 20 added; requirements register gains a status column and R-21 to R-27. | privacy-review-phase4.md |
| 2026-12-20 | Translation API addition: section 2 row for the machine-translation provider (evals-only, no personal data, no DPIA impact; scenario B and hybrid would add a processor and require a DPIA revision; not approved); D21 added; D10 notes no MT; diagram note that no second content edge exists; L12 added to legal bases; section 6 paragraph "one processor, not two"; risk R17 (second processor by drift); section 9 note that V1 to V5 apply to any MT vendor; legal question 21; requirement R-28. | translation-api.md; decisions.md (MT evals-only); privacy-review-phase4.md addendum |
| 2026-12-24 | Phase 10 revision: section 2 names the controller, the provider and the host that were chosen on 2026-12-21; D1 to D4 say when each goes and that an open letter has no time limit; D11 (what a record holds, waiting for the unlock, a failed deletion), D12 (`deletionAsked`), D13 (letter types, backup, who reads them), D14 (the cover's exception) and D17 (website data) updated; diagram labels; R1 with the forms covered and still missed, R5, R11 and R13 updated; section 7.1 added; section 8 names what is missing; legal question 1 partly decided, 13 and 20 extended, 22 added; register: R-18, R-20, R-21 and R-26 updated, R-29 and R-30 added. | privacy-review-phase10.md section 9; the Phase 10 rulings |

This draft will be revised again before the first real letter, and the word
DRAFT removed only when the founder or a lawyer has answered the questions
in section 10.
