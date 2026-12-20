# Phase 6 mockups: conventions

Status: foundation, 2026-12-20. Owner: ui-designer.
Read before building any screen. The CSS in `assets/` and the reference
screen `06-result.so.html` are the contract; copy their patterns, do not
invent parallel ones. If a component is missing something, change the
shared CSS (and say so in your report), never a local `<style>` override.

Inputs: `design/design-system.md` (tokens 2.4, type 3.1, spacing 4,
icons 5, components 6, required mocks 12), `design/screens.md` (blocks and
slots per screen), `strings.md` (all copy), `CLAUDE.md` (guardrails).

## 1. Files and naming

```
design/mockups/
  index.html              every planned file, in flow order
  README.md               this file
  strings.md              the only source of copy (EN | NB | SO draft)
  assets/tokens.css       colour, spacing, radius, target tokens
  assets/type.css         Dynamic Type sizes (default, ax1, ax3, ax5)
  assets/frame.css        page chrome, header strip, 390 x 844 phone frame
  assets/components.css   the 26 components + system-UI depictions
  assets/icons.html       SF Symbol stand-ins: copy SVGs from here
  06-result.so.html       reference implementation (copy its skeleton)
```

Screen files: `NN[b|c]-<slug>.<lang>.html`, e.g. `05b-redaction-preview.so.html`.
`<lang>` is `so`, `nb` or `en`. All main-flow screens are Somali. The exact
names are listed in `index.html`; use them so the links work, and flip the
status there from "to come" to "built" when you finish.

Accessibility mocks: `ax-NN-<slug>.<lang>.html`, numbered as
design-system section 12 (`ax-01-error-unreadable.so.html` …
`ax-11-longest-somali-strings.so.html`). The RTL mock is
`ax-10-deadline-banner-rtl.rtl.html` (see 8).

One state per file. If a screen needs a second state (e.g. AX1 sheet vs
card), it is a second file with its own header strip.

## 2. Page skeleton

Copy the top of `06-result.so.html`. Required pieces:

1. `<html lang="so" dir="ltr" data-theme="light|dark" data-type-size="default|ax1|ax3|ax5">`.
   **Always pin `data-theme`**, so the header strip is true whatever the
   reviewer's OS is set to.
2. The four stylesheets, in this order: `tokens.css`, `type.css`,
   `frame.css`, `components.css`. Nothing else is linked.
3. `<header class="mock-meta" lang="en" dir="ltr">` outside the frame with:
   title, a `<dl class="mock-meta__list">` with **Screen** (name, screens.md
   section, state), **Language**, **Type size** (Default (Large) / AX1 /
   AX3 / AX5), **Theme**; then, on any page with Somali text (that is, every
   page, because the switcher endonym is Somali),
   `<p class="mock-meta__so-draft">Somali text is a draft pending founder review. [SO: needs founder review]</p>`;
   then a nav line back to `index.html`.
4. `<main class="device">` → `<div class="screen" dir="ltr">` → status bar
   → `<div class="screen__scroll">` → `<div class="content">` (your
   blocks) → home indicator. Overlays (Privacy Cover, `.scrim`, `.sheet`,
   `.sheet-dim`, `.camera-view`) are direct children of `.screen`.

The screen area scrolls inside the frame whenever content is taller than
844. At AX sizes that is normal and is exactly what the user sees. Never
shrink text, never clip, never add an ellipsis.

## 3. Language, type size, theme

| Want | Set |
|---|---|
| Type size | `data-type-size` on `<html>`: `default`, `ax1`, `ax3`, `ax5` |
| Dark | `data-theme="dark"` on `<html>` |
| Increase Contrast | `data-contrast="more"` on `<html>` (optional) |
| RTL | `dir="rtl"` on `.screen` (not on `<html>`, so the header strip stays LTR) |
| UI language | `lang` on `<html>` and on every text element (see 4) |

Size-dependent layout switches are already in `components.css` keyed off
`data-type-size` (button symbol above label at AX3+, Icon Row stacks at
AX3+, AI Disclosure stacks at AX3+, decorative heading/empty-state icons
hide at AX3+, Page Marker hairlines drop at AX3+, Understanding Prompt
stacks at AX1+).

**AX3+ symbol rule (Phase 6, one rule for everything):** at AX3 and above
no text shares its line with a symbol. Leading symbols move above the
text; trailing chevrons move below it at the trailing edge; decorative
symbols (`text.quote` on quote labels, Settings Row leading icons,
`character.bubble` on the switcher row) hide. It is one block at the end
of `components.css` and covers the pill, switcher row, Settings rows,
link label, quote labels, card / banner / panel / Error Card headers,
provenance line, `.icon-line`, Redaction Chip (lock above the label inside
the chip), Confidence Badge and the History row card. It also applies
inside `<main class="device" data-type-size="ax5">` for two-size mocks.
Do not work around it locally; if a new component pairs a symbol with
text, add its class to that block.

Two switches are **manual** because the design system
makes them measured rather than size-based; pick the variant class
yourself:

- Language Switcher: segmented below AX1; at AX1 and above use the row
  form (`.language-switcher__row`), and the sheet of `.option-row`s.
- Thumbnail Strip: add `.thumbnail-strip--vertical` at AX1+ and at any size
  where the longest label is wider than 72 px.
- Error Card: `.error-card` inside `.scrim` below AX1; at AX1+ put
  `.error-card.error-card--sheet` inside `.sheet.sheet--full > .sheet__scroll > .content`.

Type sizes: default and AX5 are design-system 3.1. **AX1 and AX3 are filled
in from Apple's table as I recall it and marked VERIFY in `type.css`.** If
ios-architect corrects them, only `type.css` changes.

## 4. Language attributes and the Somali marker rule

- Every element whose text is Somali carries **`lang="so"` and
  `data-so-review="pending"`**, on the innermost element that holds the
  text (the `<span>` inside a button, the `<p>`, the heading `<span>`).
  Yes, even though `<html lang="so">` is set: the attribute is the review
  hook, and a grep for `data-so-review="pending"` must find every Somali
  string.
- Every Norwegian letter quote and the letter text: `lang="nb" dir="ltr"`
  on the `.source-quote__text` / `.original-text-panel__text`.
- A Norwegian word inside UI text (the type word, `dagpenger`):
  `<bdi class="nb-run" lang="nb" dir="ltr">vedtak</bdi>`.
- Dates, phone numbers, amounts, counts: always a `.num` run (monospaced
  digits, isolated, Latin digits). **No-break rule (Phase 6 blocker):** a
  digit group never breaks, and nothing breaks between a last digit and a
  closing guillemet.
  - Amounts and counts never break: `<bdi class="num" dir="ltr">1 180</bdi>`.
  - Phone numbers may wrap only between printed groups:
    `<bdi class="num num--breakable" dir="ltr">12 34 56 78</bdi>`.
  - Numeric dates (Somali UI, and every date inside a Norwegian quote or
    the letter text) may wrap only after a dot, marked with `<wbr>`:
    `<bdi class="num num--breakable" dir="ltr">23.01.<wbr>2027</bdi>` →
    "23.01." / "2027". The same markup goes inside quotes:
    `Dato: <bdi class="num num--breakable" dir="ltr">12.12.<wbr>2026</bdi>`.
    It changes no character of the verbatim text.
  - NB/EN spelled dates ("23. januar 2027") wrap at their spaces; wrap the
    year alone in `.num`.
- Redaction Chip inside Norwegian text carries the **UI** language:
  `lang="so" dir="ltr" data-so-review="pending"` on `.redaction-chip`.
- The header strip outside the frame is English (`lang="en"`), and is the
  only place reviewer notes go. Do not put notes inside the screen.
- The page-level banner line and the `data-so-review` attribute together
  are the Somali marker. Do not remove either; only the founder's approval
  does that (decision 2026-12-20).

## 5. Copy: only from `strings.md`

- Find the slot key from the screens.md block list, copy the cell for your
  language exactly, fill `{placeholders}` from "Running example content".
- If you need a string that has no row, add a row to `strings.md` first,
  marked **new (<your role>)**, with EN, NB and an SO draft, status
  `proposed`. Report it.
- Use the six public-sector Somali terms from the term table; never a
  synonym.
- Never write copy that advises, predicts or reassures about outcomes.
  "The letter says …" restatements only.

## 6. Fictional data only

- The running example in `strings.md`: NAV vedtak about dagpenger,
  "Dato: 12.12.2026", "Klagefristen er 6 uker fra datoen på dette brevet.",
  deadline 23.01.2027 (`relative_anchored`), first name "Hodan",
  "Eksempelveien 1, 0001 Oslo", reference "SAK-2026-TEST-01", phone
  "12 34 56 78".
- No real names, addresses, ID numbers, account or KID numbers, or real
  agency phone numbers. An ID number appears **only** as a Redaction Chip
  (or the literal marker `[ID number removed]` in docs).
- Other senders (Skatteetaten etc.) appear only as names in the sender
  picker; their contact card uses `12 34 56 78` as a placeholder and must
  say so in the header strip.
- History rows: invent sender/type/dates only (e.g. NAV, vedtak,
  12.12.2026, saved 20.12.2026). No summary text in rows.
- Abstract thumbnails and camera views only (`.thumbnail-strip__image`,
  `.camera-view`): no letterheads, logos, crests or anything resembling a
  real agency's paper.

## 7. Components: class names

Names are the design-system component names in kebab-case; parts are
`__part`, variants `--variant`. Markup patterns: see `06-result.so.html`
and the comments in `components.css`.

| # | Component (design-system 6.x) | Class | Key parts / variants |
|---|---|---|---|
| 1 | Primary Button | `.primary-button` | `.is-pressed`, `:disabled` / `.is-disabled` |
| 2 | Secondary Button | `.secondary-button` | `--destructive` (needs `trash`) |
| 3 | Quiet Link | `.quiet-link` | |
| 4 | Large Sentence Heading | `.large-sentence-heading` | `__icon`, `__text`, `__confirm`; `.dialog-word-chip` |
| 5 | Icon Row | `.icon-row` in `.icon-list` | `__marker`, `__step`, `__circle`, `__text`, `__lead` |
| 6 | Option Row | `.option-row` in `.option-list` (role radiogroup) | `__text`, `__label`, `__detail`, `__mark`; selected = `aria-checked="true"` or `--selected` |
| 7 | Card | `.card` | `__header`, `__body`, `__list`, `__item`, `__item-text`; `.readback-row` (`__label`, `__value`); `--history` (`__texts`, `__sender`, `__meta`, `__chevron`) |
| 8 | Deadline Banner | `.deadline-banner` | `--found`, `--not-found`, `--uncertain`; `__label`, `__date`, `__quotes`, `__sentence` |
| 9 | Source Quote Block | `.source-quote` | `--compact`, `--nested`; `__label`, `__text` |
| 10 | Confidence Badge | `.confidence-badge` | `--check`, `--not-sure` |
| 11 | AI Disclosure Line | `.ai-disclosure` | `__text`, `__chevron` |
| 12 | Language Switcher | `.language-switcher` | `__label`, `__segments`, `__segment[aria-checked]`; row form `__row`, `__row-texts`, `__row-label`, `__row-value`, `__chevron` |
| 13 | Redaction Chip | `.redaction-chip` | |
| 14 | Original Text Panel | `.original-text-panel` | `--pill` (`__pill-label`), `--expanded` (`__heading`, `__text`) |
| 15 | Page Marker | `.page-marker` | |
| 16 | Contact Block | `.contact-block` | `__header`, `__call` (on a `.primary-button` or `.secondary-button`), `__provenance`, `__none` |
| 17 | Official Link Row | `.official-link-row` | `__label`, `__note` |
| 18 | Progress/Reassurance | `.progress-reassurance` | `__bar`, `__segment`, `__line`, `__wait`; `--inline` |
| 19 | Error Card | `.error-card` | `__header`, `__sentence`, `__note`; `--sheet`; `.scrim` |
| 20 | Blur Banner | `.blur-banner` | place in `.camera-view__overlay` |
| 21 | Thumbnail Strip | `.thumbnail-strip` | `__cell`, `__image`, `__label`; `--vertical` |
| 22 | Empty State | `.empty-state` | `__icon`, `__text` |
| 23 | Settings Row | `.settings-row` in `.settings-group` | `__main`, `__texts`, `__label`, `__value`, `__chevron`, `__line`, `__action`; `--destructive`, `--static` |
| 24 | Understanding Prompt | `.understanding-prompt` | `__question`, `__buttons`, `__thanks` |
| 25 | Privacy Cover | `.privacy-cover` | `__name` |
| 26 | Confirm Sheet | `.confirm-sheet` | `__body`, `__title`, `__message`, `__action`, `--destructive`, `--cancel` |

Helpers: `.content`, `.button-stack`, `.screen-title`, `.status-line`,
`.sender-line`, `.nb-run`, `.num`, `.text-secondary`, `.t-large-title` …
`.t-body`. System UI depictions: `.nav-bar`, `.sheet` (`--full`,
`__grabber`, `__bar`, `__close`, `__scroll`), `.sheet-dim`, `.camera-view`
(`__page`, `__shutter`, `__overlay`).

Rules the CSS cannot enforce for you:

- **One filled element per screen.** On Result that is Done, so the Call
  button there is `.secondary-button.contact-block__call`. On Result Low
  Confidence and the picker contact card the Call button is
  `.primary-button.contact-block__call` and there is no other primary.
  Processing (sending) has none.
- Every Primary Button carries its rule-5.1 symbol (`checkmark.circle`,
  `paperplane`, `doc.viewfinder`, `phone.fill`, `gearshape`).
- Buttons stacked in `.button-stack`, primary first. Never side by side
  (only exceptions: Language Switcher segments and Understanding Prompt
  below AX1).
- A Source Quote Block never sits on `bg`; it lives in a Card, the Deadline
  Banner, or the Contact Block.
- A found Deadline Banner never renders without its nested quote(s).
- No Confidence Badge on the Deadline Banner or on the explanation card.
- Plum (`primary`) only on tappable things.
- Links: `href="#"` and domain text only (`nav.no`). No `https://`, no path.

## 8. Logical properties and RTL

- In any CSS you add: `margin-inline-start`, `padding-inline`,
  `inset-inline-end`, `border-inline-start`, `text-align: start`. Never
  `left`, `right`, `margin-left`, `text-align: left`, physical box-shadow
  offsets for direction, or `float`.
- Icons that point (5.3 "must mirror") carry `icon--mirror`; they flip
  under `.screen[dir="rtl"]`.
- AX-10 (RTL Deadline Banner): set `dir="rtl"` on `.screen`. Do **not**
  invent Arabic copy (no one can review it). Render chrome strings as
  bracketed key placeholders, e.g. `[ar: deadline.label]`, inside
  `<span dir="rtl">`, keep the two Norwegian quotes as they are, and say so
  in the header strip. The point of the mock is the rule side, the
  left-aligned Norwegian, and the mirrored chrome.

## 9. No external requests

No web fonts, CDNs, analytics, images from URLs, iframes, scripts, or live
links to real sites. The system font stack only. Everything is relative
to this folder. Images: none, except inline SVG from `assets/icons.html`
and CSS-drawn shapes.

## 10. Icons

Copy the `<svg>` element verbatim from `assets/icons.html`. Each carries
`class="icon"`, `data-sf-symbol="<real SF Symbol name>"`,
`aria-hidden="true"`, `focusable="false"`. Always next to a visible label.
If you need a symbol that is not on the sheet, add it to the sheet first
(same stroke style, 24 × 24 viewBox), using a real SF Symbol name, and
report it.

## 11. Figma

HTML is first. A Figma copy is made from these files only after the
founder and reviewers have looked at them (decision proposed by
ui-designer, to be logged by the lead). Do not maintain two sources in
parallel.
