# Where everything is

**Which file wins:** `docs/decisions.md`, latest row. Then `docs/dpia-draft.md` for privacy, `docs/ai-pipeline.md` for the answer of the AI and its checks, `docs/architecture.md` for the code, `design/screens.md` for the screens.

| You want to know | File |
|---|---|
| Where the project stands | `CLAUDE.md`, "Status" |
| What was decided, and why | `docs/decisions.md` |
| What needs the founder's answer | `docs/verification/phase-10-founder.md` (the app), `docs/verification/phase-9-founder.md` (AWS and the AI) |
| What comes next | `docs/implementation-plan.md` (all phases), `docs/plans/` (task by task) |
| What the app is for, and for whom | `docs/prd.md`, `docs/user-flows.md` |
| How the app is built, where data lives, what could leak | `docs/architecture.md` |
| What the AI gets and returns, removal of ID numbers, checks | `docs/ai-pipeline.md`, `evals/README.md` |
| Privacy and law | `docs/dpia-draft.md`, `docs/privacy-review-phase10.md` |
| Screens, colours, words | `design/screens.md`, `design/design-system.md`, `design/mockups/strings.md` |
| Which pictures of the screens exist | `design/snapshot-coverage.md`, `design/code-map.md` |
| Somali | `docs/somali-review-phase10.md` (open questions), `docs/somali-review-terms.md` (terms) |
| Accessibility | `docs/a11y-review-phase10.md` |
| Tests on a phone | `docs/verification/phase-8-device.md`, `docs/preparation/phone-checklist-phase-11.md` |
| Which AI and which translation were compared | `docs/provider-comparison.md`, `docs/translation-api.md` |
| How other apps do it | `research/summary.md` |
| Drafts for later phases | `docs/preparation/` |
| How finished phases went | `docs/archive/` |

`docs/archive/` holds what is finished: plans, claims, reviews and checks of Phases 3 to 8 and 10. Nobody needs to read it to work on the app, and nothing there is brought up to date. What is still true stands in the files above.

`python3 tools/check_links.py` fails when a file named in a document does not exist.
