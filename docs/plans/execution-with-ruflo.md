# Remaining work, run with Ruflo

Status: APPROVED by the founder 2026-12-23. Section 8 approved and carried out the same day. Section 6 started the same day at the founder's request; its drafts are in `docs/preparation/`. Made by three read-only planners (Phase 10, later phases, Ruflo audit).
This plan sets order and staffing. Scope and gates stay as in `docs/implementation-plan.md` and `docs/archive/plan-phase-10.md`.

## 1. Who decides what

1. The founder, `CLAUDE.md` and `docs/decisions.md` come first: privacy guardrails, gates, only the founder pushes and deploys, no new dependencies or downloads without a yes.
2. Ruflo decides how agents work together, within those rules.
3. Where the two differ, the project rule wins and the difference stands in section 2.

## 2. Ruflo rules we follow

| Ruflo rule | Here |
|---|---|
| Swarm only for work that needs 3 or more agents | Followed. Small edits and questions are done directly |
| Hierarchical, at most 8 agents, specialized roles | Followed. 8 is a ceiling: one Mac, one simulator queue |
| Named agents, started together in one message, in the background | Followed when tasks are independent |
| One git worktree for each builder | Followed (`.worktrees/`) |
| Agents message each other; the lead waits for results | Followed. No agent approves for the founder |
| Search memory before, store after a task | Technical lessons only. Never letter text, ID numbers or personal data |
| Hooks before and after a task | Optional; installed version only, never `@latest` |
| Automatic agent choice | A hint only: it matches keywords |
| Default models | Chosen for each task: strongest for privacy, design and final review |
| Hierarchical-mesh with 15 agents | Not used: meant for 10 or more agents |
| ADR files in `docs/adr` | Not used: `docs/decisions.md` is the record |
| Auto-commit and checkpoint scripts | Never run: they commit everything or reset work |

The project's own agents (privacy-reviewer, accessibility-reviewer, somali-language-reviewer and so on) lead where the phase plan names them. Ruflo's agents add planning and architecture.

## 3. Phase 10, the rest

At most three builders at a time, each with an independent reviewer. Merge one branch at a time; after each merge run the unit and snapshot suites.

| Step | Tasks | Starts after |
|---|---|---|
| 1 | T11 app shell, 9d ID numbers | running |
| 2 | T14 (letter viewer first), T15 result, T13 scanner | T11, 9d. T15 connects the viewer when T14's part is merged |
| 3 | 17a storage, then T12 onboarding | T11 and a free place; T12 also after T13 |
| 4 | T16 uncertain result | T13, T14, T15 |
| 5 | 17b saved letters | 17a, T14, T16 |
| 6 | T18 settings, delete all | 17b, T12 |
| 7 | T19 whole-app flows | all of the above |
| 8 | Whole-branch, design, accessibility, privacy and Somali reviews | T19 |
| 9 | One fix round, documents, final evidence, **STOP: Gate 10** | step 8 |

privacy-reviewer reads the changes of T13, 17a and T18 at their task review, not only at the end.

## 4. After Phase 10

Phase 9 Part B can run before Gate 10 when the founder's items are done. Phase 11 needs Gates 9 and 10.

| Phase | Agents | Founder | Ends with |
|---|---|---|---|
| 9B real AI | ai-pipeline-designer, privacy-reviewer: checks, eval run, fixes | AWS, DPA, V1–V11, Somali items, deploy, scores | Canary green, 0 safety failures, Gate 9 |
| 11 Integration | privacy-reviewer (can block), ios-architect: wiring, leak audit, traceability | Phone checks, printed test letters | Privacy sign-off, Gate 11 |
| 12 Quality | accessibility-reviewer, ai-pipeline-designer, somali-language-reviewer (flags only) | Approves all Somali, VoiceOver on a phone | No blocker, Gate 12 |
| 13 TestFlight | product-planner, ux-researcher: guide, findings, fixes | Recruits, uploads, leads sessions | No open P1, Gate 13 |
| 14 Release | privacy-reviewer, ios-architect, product-planner: labels, listing, runbook | Legal, production deploy, submission | "APPROVED — SUBMIT" |

Each phase gets its own task plan when it starts, and ends with a summary, open questions and a STOP.

## 5. What the founder can start now

1. AWS account, Region, model access, Lambda quota of at least 21; save the terms and DPA.
2. Privacy answers V1–V11.
3. Five Somali items for the AI's instructions (`docs/verification/phase-9-founder.md`, item 5).
4. Phone checks 1–6, V-C first (`docs/verification/phase-8-device.md`).
5. Somali app copy, in batches.
6. Finding test users. Synthetic letters only.
7. Picture volume (about 50–85 MB) before the first push of `phase-10`.

## 6. Preparation agents may do early, if the founder says yes

No provider call and no gate claimed: draft V1–V11 (marked unconfirmed), traceability table, leak-audit script, longer phone checklist, session guide, incident runbook, drafts of the privacy policy and App Store labels.

## 7. Gaps to close

- **Before any real AI call:** DPIA R-21 requires the provider's retention mode `none`. The founder checklist and the Phase 9 plan lack the step.
- The checklist says Claude never calls AWS; Phase 9 Task 15 plans read-only calls. Until decided: never.
- Privacy policy text and the maker's name come in Phase 14, after Somali approval in Phase 12. Move them before Gate 12.
- `docs/implementation-plan.md` section 4 still puts app tests in CI; they run on the Mac.
- Phase 11's network capture must not make the proxy log letters. Proposal: a local capture server with synthetic letters.

## 8. Ruflo settings (changed 2026-12-23; the console update check is still on)

| Change | Why |
|---|---|
| Turn off the learning log and compaction snapshots | They save parts of prompts on this Mac, with no filter for ID numbers |
| Replace the permission for all Ruflo tools with a short list (memory, swarm, task status); remove the two `npx` permissions | The full set includes running commands, web requests and publishing |
| Turn off Ruflo's message fetch and update checks | They contact outside servers at start; the audit found no prompt content in the message fetch |
| Ignore `.claude-flow/` in git except `config.yaml` | Runtime data could be committed |
| `hierarchical`, 8 agents, no automatic ADRs | Matches section 2 |
| Correct hook timeouts to seconds | The documentation says seconds; `5000` meant 83 minutes |

Not verified: network traffic was read from code, not captured. Three builders instead of five is a judgement, not a measurement.
