# Phase 6 verification record

Date: 2026-12-20. Measured by the lead in the Claude browser pane on macOS
(system font = SF Pro), on the HTML mockups in `design/mockups/`. Positions
are CSS px inside the 390×844 phone frame; the visible scroll area is 797 px.
Word breaks were found with `Range.getClientRects()`: a word whose characters
sit on more than one line is broken.

## Mechanical sweep (all 43 files)

| Check | Result |
|---|---|
| Every file linked from `index.html`, every link resolves | 43 / 43 |
| Every Somali text element carries `lang="so" data-so-review="pending"` | pass (the only unmarked `lang="so"` is the `<html>` root) |
| Somali draft banner on every page with Somali | pass |
| External requests or `http(s)` references | none |
| 11-digit numbers in visible text | none |
| Advice patterns (bør, burde, you should, we recommend, waa inaad, anbefaler) | none |
| Unanchored running example ("innen 6 uker.") | none |
| Physical direction properties in CSS (left/right/float) | none |

## Before and after the Phase 6 fix pass

| What | Before | After | Target |
|---|---|---|---|
| ax-08 Jump to Send top, AX5 | 1196 | 567 | < 700 (a11y major 1) |
| ax-07 Stop and go back top, AX5 | 844 (below the fold) | 437 (bottom 664) | < 600 (a11y major 2) |
| ax-07 Stop top, default size | 177 | 111 | on first screen |
| ax-01 Error Unreadable at AX5 | one scroller, buttons at end | unchanged | Phase 5 blocker fix holds |
| Deadline date at AX5 | broke inside digits ("23.01.20" / "27") | wraps only at the dot: "23.01." / "2027"; quoted "12.12." / "2026" | a11y blocker |
| "Check this" badge contrast, rendered (06b) | not mocked | 7.10 : 1 (`#6A4800` on `#FAEDCB`) | ≥ 4.5 : 1 |

## Mid-word breaks at AX5

Before the fix (ax-11, ax-02): Lambarka, aqoonsiga, sharraxaadda (×2),
Warqadda, Taariikhda, warqadda:, Luqadda, Soomaali, Qoraalka, warqadda,
23.01.2027, Fødselsnummer:.

After the fix:

| Word | Where | Status |
|---|---|---|
| sharraxaadda | Settings row label; Language Switcher row label | Founder question Q-B1: shorter form or accept the break |
| Fødselsnummer: | Norwegian letter text | Norwegian; ios-architect to enable system hyphenation for `nb` text |
| Klagefristen | Norwegian quote text (new anchored example sentence) | Norwegian; same hyphenation item |

ax-04a (AX1): no Somali word breaks; the reference "SAK-2026-TEST-01" wraps
at its hyphen ("SAK-2026-" / "TEST-01"), which is acceptable.

## Not verified here

- Real iOS rendering. Browser text layout approximates Dynamic Type; Phase 7
  must repeat the AX5 checks on device.
- VoiceOver behaviour, including the Somali voice fallback (iOS ships no
  Somali voice).
- Dark mode and Increase Contrast were not screenshotted; their token pairs
  pass the Phase 5 contrast check.

## Figma copy

All 42 screens were imported into the Figma file "Brevhjelp — UI mockups
(Phase 6)" (key `LahLIw3nnbtC8IWQJEDCnA`), page "Phase 6 mockups — Somali
drafts pending founder review", in index order, rows of ten, each frame with
its header strip and the Somali-draft banner.

Figma-only changes made to a copy of each file (the HTML in `design/mockups/`
is unchanged and remains the source of truth):

- Shared CSS inlined, cross-file links removed.
- The phone grows to full content height instead of scrolling, so every
  screen is reviewable in one frame. Above-the-fold positions are therefore
  only valid in the HTML (see the measurements above).
- Attribute-only inline wrappers (`lang`, `.nb-run`, `.num`, `<wbr>`, word
  joiners) unwrapped, because the importer rendered them with stray gaps.
  Kept on the RTL mock, where they carry direction.
- Letter-text line breaks converted to `<br>` so addresses keep their lines.

Known import artefacts: on the RTL mock, small gaps beside isolated numbers
and mirrored parentheses on the sender line. Three earlier test imports sit on
a separate page "Import tests (safe to delete)".
