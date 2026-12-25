# Brevhjelp — project rules for Claude Code

## Status: BUILD. Gate 6 passed 2026-12-20 ("APPROVED — START BUILD").
Current phase: 10 (app screens): Tasks 1–20 code complete on branch phase-10 (not pushed); per-task reviews, whole-app privacy, accessibility and Somali reviews, final code reviews and one fix wave done; last run green on b368142 (app 786 tests, pictures 145, package 565, UI 26, Release; proxy 319 and 2 skipped until Part B, evals 89, tools 215). STOP at Gate 10: the founder's answers are asked for in docs/verification/phase-10-founder.md, the evidence is in docs/verification/phase-10-{claims,review,verification}.md.
Phase 9: Part A (mocks only) is on main. Part B (Tasks 15–18: staging deploy, live canary, V-G recheck, first eval on Claude via Bedrock EU, Gate 9) waits on the founder's checklist docs/verification/phase-9-founder.md items 1–9 and on Claude's own list in docs/ai-pipeline.md 9.1. No real provider call until the DPA is in force and DPIA V1–V11 are answered (proxy/config/approval.json).
Gate 8 passed 2026-12-21 on simulator evidence; the phone checklist docs/verification/phase-8-device.md (with "Added in Phase 10") is done at the start of Phase 11, and no real letter is scanned until its item 1 (V-C) passes on a phone.

## What we are building
Brevhjelp is a Somali-first iOS app that explains official Norwegian letters
(NAV, Skatteetaten, kommune, UDI, Helfo, banks/debt collection). The user
photographs a letter and gets: who sent it, what it means, any deadline with
the exact source sentence, what to do next, contact details, and an official
link. Languages in MVP: Somali (default), simple Norwegian bokmål, English.
Arabic and Tigrinya later: keep layouts RTL-ready.

Primary users: Somali-speaking adults in Norway with limited Norwegian and
often low digital confidence.

**Core principle: the app EXPLAINS, it never ADVISES.** No "you should appeal",
no predicted outcomes, no legal or medical advice.

## Non-negotiable guardrails (apply in every phase and every artifact)
1. Privacy first. OCR on device (VisionKit + Vision). Norwegian fødselsnummer
   (11 digits, mod-11 checksum) and D-numbers are removed on device before
   anything leaves it. No storage by default; history is opt-in and device-only.
   No analytics on letter content.
2. AI provider: EU-region processing, signed DPA, no training on user data, no
   logging of letter text on our backend. Backend is a thin proxy that keeps
   API keys off the device.
3. Every deadline shown includes `deadline_source_quote`, the exact sentence
   from the letter, displayed beside the explanation.
4. Always show the original recognised text alongside the explanation.
5. Low confidence → safe fallback: "We're not sure — contact [sender]" with an
   official link and phone number taken from the letter.
6. Links only from an allowlist of official domains. Never generate other URLs.
7. Clear AI disclosure on the result screen, in the user's language.
8. Reusable core: capture → on-device OCR → redaction → AI → structured JSON →
   render is a separate module. A second app, Egenkontroll (photo + voice →
   checklist → PDF for plumbers), will reuse it.

## Working rules
- No Swift, backend or production code until the founder replies
  "APPROVED — START BUILD" after Gate 6. Even then: implementation plan first.
- The existing Xcode template (brevhjelp/, brevhjelp.xcodeproj, *Tests/) is a
  FROZEN placeholder. Do not edit, build or extend it before Gate 6.
- Every phase ends with a summary, open questions, and a STOP. Continue only on
  "APPROVED" (or requested changes).
- Ask the founder instead of guessing on legal, privacy or Somali-language matters.
- The founder (a fluent Somali speaker) gives final approval of all Somali copy.
  `somali-language-reviewer` flags; it never approves.
- All artifacts are markdown under docs/, research/, design/, evals/,
  .claude/agents/. Record every decision in docs/decisions.md and update this
  file when decisions change.
- Small, reviewable outputs. No lorem ipsum: use realistic but fake Norwegian
  letter examples. Never real personal data, real ID numbers or real names.
- Mobbin research: describe patterns, never copy branding, layout or assets.
  Look at images, not metadata alone. Cite `mobbin_url` for every pattern.
- Design tone: calm, trustworthy, official-but-friendly. Never imitate NAV,
  Skatteetaten or any government visual identity.

## Output contract
Schema 1.0 is defined in docs/ai-pipeline.md section 4 and is the single
source of truth. Headline shape: sender + sender_key + source quote;
letter_type + source quote; letter_date + source quote; summary_so /
summary_nb_easy / summary_en; deadline (YYYY-MM-DD | null) + deadline_source_quote
+ deadline_basis; what_to_do[] of trilingual items each with its own source
quote; contact {phone, email, source_quote}; official_link {domain (allowlist
key), url (filled by proxy)}; confidence + confidence_reasons[]; uncertain_fields[];
needs_human_help; original_language_detected; schema_version.
Request payload is exactly {schema_version, text, page_count}; no device
identifier, no UI language; Accept-Language and User-Agent headers pinned.

## Phases and gates
| Phase | Output | Gate |
|---|---|---|
| 0 Plan | brief restated, assumptions, risks, questions, repo layout, CLAUDE.md, decisions.md | 0 |
| 1 Agent team | .claude/agents/*.md (8 agents) | 1 |
| 2 Research | research/mobbin-<topic>.md ×10, research/summary.md | 2 |
| 3 Product & flows | docs/prd.md, docs/user-flows.md, design/screens.md, docs/dpia-draft.md | 3 |
| 4 AI pipeline | docs/ai-pipeline.md, evals/README.md, provider comparison | 4 |
| 5 Design system | design/design-system.md | 5 |
| 6 UI screens | design/mockups/ (10 screens, Somali + one NB + one EN) | 6 FINAL (passed 2026-12-20) |
| 7 Foundations + device spikes | project, DocumentCore skeleton, CI checks, spikes V-A to V-M | 7 (passed 2026-12-20) |
| 8 DocumentCore pipeline | on-device capture → OCR → redaction → schema → store | 8 (passed 2026-12-21, simulator evidence) |
| 9 Proxy + provider + evals | POST /v1/explain (P1–P17), canary test, eval harness | 9 (Part A on main, Part B waits) |
| 10 App screens | SwiftUI screens vs mock proxy, snapshots | 10 (code complete, waits for the founder) |
| 11 Integration + privacy | leak audit, network observation, DPIA traceability | 11 |
| 12 Quality | evals, Somali approval, accessibility | 12 |
| 13 TestFlight | moderated sessions, synthetic letters only | 13 |
| 14 Release readiness | privacy labels, DPIA, production proxy | 14 ("APPROVED — SUBMIT") |

Agents: product-planner, ux-researcher, ui-designer, privacy-reviewer (can
block a phase), ios-architect, ai-pipeline-designer, accessibility-reviewer,
somali-language-reviewer.
