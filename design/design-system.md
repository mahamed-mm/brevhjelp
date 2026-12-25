# Brevhjelp — Design system

Status: Phase 5 draft, 2026-12-20, revised the same day with the
accessibility review applied (`docs/archive/a11y-review-phase5.md`: 1 blocker, 11
major, 17 minor; all blocker and major items resolved, minors applied as
plain edits), and revised again with the Phase 6 review fixes
(`docs/archive/a11y-review-phase6.md` blocker and majors 1 to 5 plus minors;
`docs/archive/privacy-review-phase6.md` F6-1, F6-2, F6-7). Awaiting Gate 5.
Owner: ui-designer (this Phase 6 pass by the screens.md owner; the original
author was not active).
Updated 2026-12-24 (Phase 10) to say what the app does. "P…" is a ruling
of the Phase 10 ledger, "R…" one of `docs/archive/plan-phase-10.md`.
Inputs: `design/screens.md` (sections 3 and 4), `research/summary.md`,
`docs/decisions.md` (Privacy Cover, `SFSafariViewController`, amber "Check
this" rows, Multi-page prompt once after the scanner returns).
Not in this document: mockups (Phase 6, `design/mockups/`), Somali copy
(founder-approved only), Swift.

## How to read this document

- Hex values are sRGB. Every text-on-background pair carries the contrast
  ratio I expect, computed from the WCAG 2.x relative-luminance formula and
  rounded to one decimal. Thresholds: 4.5:1 for text, 3:1 for large text
  (Title 2 and up, or Headline-weight at Title 3) and for UI component
  boundaries. The lead will recompute mechanically; anything below AA comes
  back to me.
- Sizes are points at the default Dynamic Type size (Large). Every text
  style scales with the phone's setting up to AX5; nothing is fixed-size.
- "Leading" and "trailing" throughout, never left and right.
- Component names are the 26 fixed names from `screens.md` section 3.
- Copy slot keys (`result.disclosure`, `deadline.label`, …) are the String
  Catalog keys from `screens.md` section 2. English placeholders only; no
  Somali is written here.
- "Verify" after an SF Symbol name means I am not certain the symbol exists
  under that name in the minimum iOS we target; ios-architect checks in the
  SF Symbols app before Phase 6 uses it.

---

## 1. Principles

Brevhjelp looks like a calm, well-made reading tool, not like an authority.
It explains what a letter says and never advises what to do about it, so
nothing in the visual language pushes: no urgency colours on facts, no
celebratory states, no countdowns. Every screen has exactly one primary
action, filled in the accent colour, full width, stacked above anything
secondary. Every icon is paired with a word (one exception, founder
2026-12-20: the system toolbar back chevron is icon-only, as in iOS 26/27;
its VoiceOver label is "Dib u noqo" / `nav.back`). Every layout is built from
leading and trailing edges so Arabic and Tigrinya-script layouts mirror
without redesign. The palette, type and iconography deliberately avoid
anything a user could mistake for NAV, Skatteetaten, UDI, Helfo, a kommune
or the Norwegian state: no red, no state blue, no crest-like marks, no
flags. The letter's own words always look like paper; the app's words
always look like the app; the user can tell at a glance which is which.

---

## 2. Colour

### 2.1 Three directions considered

| Name | Primary hue family | Feeling | Risk |
|---|---|---|---|
| **Plum** | Muted indigo-violet (hue ≈ 255–270°), warm off-white neutrals | Calm, dignified, quietly modern; unlike any Norwegian public body | Saturated violet can read as "luxury" or as a telecom brand (Telia's magenta-violet); mitigated by low chroma and a bluer hue. Dark mode needs a lighter lavender, not an inverted plum |
| Clay | Terracotta / brick (hue ≈ 20–30°) | Warm, human, hand-made | Within 15° of NAV red and of UDI's orange accent; the same family as the destructive colour, so "Delete" and "Scan a letter" would rhyme. Rejected |
| Moss | Deep green (hue ≈ 150–160°) | Safe, steady, natural | Skatteetaten's green accent and Lånekassen's green sit here; green is also the success/verified colour, so a found deadline, a verified quote and a brand button would all say the same thing. Rejected |

### 2.2 Choice: Plum

Plum is chosen because it is the only direction with no neighbour among
Norwegian public identities, no collision with the four semantic colours
this product needs (ink for deadlines, amber for uncertainty, green for
verified, red for delete), and enough distance from amber (its near
complement) that a "Check this" badge on a plum-accented screen is
unmistakable. It is kept low in chroma and slightly blue so it reads as
"quiet and reliable", not as premium or playful.

Hues deliberately avoided, and why:

- **Red** (NAV's identity red, the Norwegian state's red): never as brand,
  never on a deadline. Red appears only as the destructive colour on
  Delete controls, where iOS users already expect it, and only as text or
  an outline, never as a filled surface.
- **Dark blue / state blue** (Skatteetaten, UDI, Helsenorge and Helfo,
  Politiet, Altinn, the state's blue): the single most "official Norway"
  hue. Not used anywhere, including links.
- **Orange** (UDI's accent, Vipps): not used.
- **Teal / turquoise** (Helfo and Helsenorge accents, several banks): not
  used, including for the deadline banner, which is why the deadline is ink
  rather than teal.
- **Green as brand** (Skatteetaten accent, Lånekassen): green appears only
  as the verified/success colour, in small doses, never as a surface the eye
  lands on first.
- **Light blue** (the Somali flag, and the state's secondary blue): not
  used. No flags anywhere.
- **Yellow / gold** (Politiet's gold): amber is used only for uncertainty,
  and only as a tinted surface with dark amber text, never as a bright
  yellow fill.

### 2.3 Colour grammar

Five colour roles carry meaning. Each means one thing everywhere.

| Role | Light | Means | Where |
|---|---|---|---|
| Paper | warm cream (`quote-bg`) | "These are the letter's own words" | Source Quote Block, Original Text Panel |
| White | `surface` | "This is the app speaking" | Cards, sheets, rows |
| Ink | near-black fill (`deadline-bg`) | "This is the deadline, verified" | Deadline Banner found state only |
| Amber | cream-amber tint (`uncertain-bg`) | "We are not sure about this one thing" | Confidence Badge, Deadline Banner uncertain state |
| Plum | `primary` | "You can tap this" | Primary Button, links, selected rows, AI Disclosure Line strip |

Green (`success-*`) and red (`destructive`) are secondary roles: green for
"this is on / this checked out" in small confirmations, red for "this
deletes". Neither is ever a large surface.

### 2.4 Token table

Semantic tokens only; components never reference a raw hex. The same token
name resolves to the light or dark value from the system appearance. One
switching mechanism: the asset catalog's Any/Dark appearance per colour set.

| token | light hex | dark hex | used for |
|---|---|---|---|
| `bg` | `#F8F6F3` | `#151418` | Screen background behind everything |
| `surface` | `#FFFFFF` | `#211F26` | Cards, Option Rows, Settings Rows, Secondary Button fill |
| `surface-elevated` | `#FFFFFF` | `#2B2833` | Sheets, Error Card, Confirm Sheet; in light mode distinguished from `surface` by shadow, not colour |
| `text-primary` | `#1C1A17` | `#F2EFEA` | All headings, body, button labels on neutral fills, letter text |
| `text-secondary` | `#5A554E` | `#B5B0A8` | Status lines, explanatory lines under rows, quote labels, metadata lines (`link.note`, `result.saved_on`, History row dates, `about.version`), all at Body |
| `border` | `#D9D4CC` | `#3A363F` | Decorative card edges and separators; never the only indicator of anything |
| `border-strong` | `#78716A` | `#8E8894` | Secondary Button outline, unselected Option Row ring, not-found Deadline Banner outline, Redaction Chip edge (≥3:1 where the edge identifies the control) |
| `primary` | `#5B4A8A` | `#A99BDC` | Primary Button fill, Call button fill, link text, selected-state ring, Language Switcher selected fill, disclosure chevron |
| `primary-pressed` | `#4A3B72` | `#BDB1E8` | Pressed state of any `primary` fill |
| `on-primary` | `#FFFFFF` | `#17132A` | Text and icons on `primary` / `primary-pressed` |
| `primary-tint` | `#EDE9F5` | `#2E2745` | Selected Option Row background, AI Disclosure Line strip, icon circles in Icon Rows |
| `focus-ring` | `#5B4A8A` | `#C9BEF0` | 2 pt keyboard / Switch Control focus ring, 2 pt outside the control |
| `deadline-bg` | `#2A2622` | `#E9E4DC` | Deadline Banner, found state, whole banner fill |
| `deadline-text` | `#F8F6F3` | `#1C1A17` | Label, date and icon on `deadline-bg` |
| `deadline-quote-bg` | `#F8F6F3` | `#FFFFFF` | Source Quote Block when nested inside the Deadline Banner |
| `deadline-quote-text` | `#1C1A17` | `#1C1A17` | Quote text on `deadline-quote-bg` (same in both appearances because the nested block is always light) |
| `deadline-quote-label` | `#5A554E` | `#5A554E` | "From the letter:" and "The letter's date:" on `deadline-quote-bg` |
| `uncertain-bg` | `#FAEDCB` | `#3A2E10` | Confidence Badge "Check this" fill; Deadline Banner uncertain state fill |
| `uncertain-text` | `#6A4800` | `#F5D78A` | Text on `uncertain-bg` |
| `uncertain-accent` | `#8A6200` | `#E0B54A` | Leading rule and icon on `uncertain-bg` |
| `success-text` | `#1F6B3C` | `#7FD39A` | "Camera is on." line, verified check icon, History on-state value |
| `success-bg` | `#DFF1E5` | `#15311F` | Optional tint behind a one-line confirmation; never a card |
| `destructive` | `#B3261E` | `#F28B82` | Delete labels, Delete all button text and outline, destructive Settings Row label |
| `quote-bg` | `#EFEAE0` | `#2E2A24` | Source Quote Block (standalone and compact), Original Text Panel expanded |
| `quote-text` | `#1C1A17` | `#F2EFEA` | Letter text on `quote-bg` |
| `quote-label` | `#5A554E` | `#B5B0A8` | "From the letter:" label and Page Marker on `quote-bg` |
| `quote-rule` | `#78716A` | `#8E8894` | 3 pt leading rule of every Source Quote Block; inside the Deadline Banner always the light value `#78716A` |
| `chip-bg` | `#E6E2DB` | `#3A363F` | Redaction Chip fill; Confidence Badge "Not sure" fill |
| `chip-text` | `#2A2622` | `#F2EFEA` | Redaction Chip label and lock icon; "Not sure" label |
| `chip-border` | `#78716A` | `#8E8894` | 1 pt chip edge, so the chip is identifiable by shape on any surface |
| `disabled-bg` | `#D9D4CC` | `#3A363F` | Disabled Primary / Secondary Button fill (Multi-page prompt while reading) |
| `disabled-text` | `#5A554E` | `#B5B0A8` | Label on `disabled-bg`; still readable at ≥4.5:1 by design |
| `privacy-cover-bg` | `#5B4A8A` | `#2B2340` | Privacy Cover full-screen fill |
| `privacy-cover-text` | `#FFFFFF` | `#F2EFEA` | App name on the Privacy Cover |
| `overlay-ink` | `#2A2622` | `#2A2622` | Blur Banner fill over the live camera (appearance-independent, fully opaque) |
| `overlay-ink-text` | `#F8F6F3` | `#F8F6F3` | Text and icon on `overlay-ink` |
| `scrim` | `#1C1A17` at 60 % | `#1C1A17` at 60 % | Dimming layer behind the Error Card over the Scanner; carries no text |

Thirty-eight tokens. The table has 37 rows: the thirty-eighth,
`deadline-quote-rule`, is the `quote-rule` light value in both appearances
(said in the `quote-rule` row), and the generator derives it (P29). There is
no `warning` ramp separate from `uncertain`,
no `info` blue, and no second accent.

### 2.5 Contrast ledger

Expected ratios for every rendered text or boundary pair. "UI" marks a
non-text boundary where 3:1 applies.

Light appearance:

| Foreground | Background | Expected | Needs |
|---|---|---|---|
| `text-primary` | `bg` | 16.1 | 4.5 |
| `text-primary` | `surface` | 17.4 | 4.5 |
| `text-secondary` | `bg` | 6.8 | 4.5 |
| `text-secondary` | `surface` | 7.4 | 4.5 |
| `on-primary` | `primary` | 7.5 | 4.5 |
| `on-primary` | `primary-pressed` | 9.7 | 4.5 |
| `primary` (link text, ring) | `bg` | 7.0 | 4.5 |
| `primary` (link text, ring) | `surface` | 7.5 | 4.5 |
| `primary` (text) | `primary-tint` | 6.3 | 4.5 |
| `text-primary` | `primary-tint` | 14.5 | 4.5 |
| `deadline-text` | `deadline-bg` | 13.9 | 4.5 |
| `deadline-quote-text` | `deadline-quote-bg` | 16.1 | 4.5 |
| `deadline-quote-label` | `deadline-quote-bg` | 6.8 | 4.5 |
| `quote-rule` (UI) | `deadline-quote-bg` | 4.5 | 3.0 |
| `deadline-bg` (UI, banner edge) | `bg` | 13.9 | 3.0 |
| `uncertain-text` | `uncertain-bg` | 7.1 | 4.5 |
| `uncertain-accent` (UI, icon and rule) | `uncertain-bg` | 4.7 | 3.0 |
| `success-text` | `success-bg` | 5.5 | 4.5 |
| `success-text` | `bg` | 6.0 | 4.5 |
| `success-text` | `surface` | 6.5 | 4.5 |
| `text-primary` | `success-bg` | 14.8 | 4.5 |
| `destructive` | `surface` | 6.5 | 4.5 |
| `destructive` | `bg` | 6.1 | 4.5 |
| `quote-text` | `quote-bg` | 14.5 | 4.5 |
| `quote-label` | `quote-bg` | 6.2 | 4.5 |
| `quote-rule` (UI) | `quote-bg` | 4.0 | 3.0 |
| `chip-text` | `chip-bg` | 11.6 | 4.5 |
| `chip-border` (UI) | `chip-bg` | 3.7 | 3.0 |
| `chip-border` (UI) | `surface` | 4.8 | 3.0 |
| `chip-border` (UI) | `quote-bg` | 4.0 | 3.0 |
| `border-strong` (UI) | `bg` | 4.5 | 3.0 |
| `border-strong` (UI) | `surface` | 4.8 | 3.0 |
| `disabled-text` | `disabled-bg` | 5.0 | exempt, met anyway |
| `privacy-cover-text` | `privacy-cover-bg` | 7.5 | 4.5 |
| `overlay-ink-text` | `overlay-ink` | 13.9 | 4.5 |
| `focus-ring` (UI) | `bg` / `surface` | 7.0 / 7.5 | 3.0 |

Dark appearance:

| Foreground | Background | Expected | Needs |
|---|---|---|---|
| `text-primary` | `bg` | 16.0 | 4.5 |
| `text-primary` | `surface` | 14.2 | 4.5 |
| `text-primary` | `surface-elevated` | 12.6 | 4.5 |
| `text-secondary` | `bg` | 8.5 | 4.5 |
| `text-secondary` | `surface` | 7.6 | 4.5 |
| `text-secondary` | `surface-elevated` | 6.7 | 4.5 |
| `on-primary` | `primary` | 7.2 | 4.5 |
| `on-primary` | `primary-pressed` | 9.1 | 4.5 |
| `primary` (link text, ring) | `bg` | 7.3 | 4.5 |
| `primary` (link text, ring) | `surface` | 6.5 | 4.5 |
| `primary` (text) | `primary-tint` | 5.6 | 4.5 |
| `text-primary` | `primary-tint` | 12.3 | 4.5 |
| `deadline-text` | `deadline-bg` | 13.7 | 4.5 |
| `deadline-quote-text` | `deadline-quote-bg` | 17.4 | 4.5 |
| `deadline-quote-label` | `deadline-quote-bg` | 7.4 | 4.5 |
| `quote-rule` light value (UI) | `deadline-quote-bg` | 4.8 | 3.0 |
| `deadline-bg` (UI, banner edge) | `surface` | 12.9 | 3.0 |
| `uncertain-text` | `uncertain-bg` | 9.5 | 4.5 |
| `uncertain-accent` (UI) | `uncertain-bg` | 6.9 | 3.0 |
| `success-text` | `success-bg` | 7.8 | 4.5 |
| `success-text` | `surface` | 9.1 | 4.5 |
| `destructive` | `surface` | 6.8 | 4.5 |
| `destructive` | `surface-elevated` | 6.0 | 4.5 |
| `quote-text` | `quote-bg` | 12.4 | 4.5 |
| `quote-label` | `quote-bg` | 6.6 | 4.5 |
| `quote-rule` (UI) | `quote-bg` | 4.1 | 3.0 |
| `chip-text` | `chip-bg` | 10.3 | 4.5 |
| `chip-border` (UI) | `chip-bg` | 3.4 | 3.0 |
| `chip-border` (UI) | `surface` | 4.7 | 3.0 |
| `chip-border` (UI) | `quote-bg` | 4.1 | 3.0 |
| `border-strong` (UI) | `bg` / `surface` / `surface-elevated` | 5.3 / 4.7 / 4.2 | 3.0 |
| `disabled-text` | `disabled-bg` | 5.5 | exempt, met anyway |
| `privacy-cover-text` | `privacy-cover-bg` | 12.9 | 4.5 |
| `overlay-ink-text` | `overlay-ink` | 13.9 | 4.5 |
| `focus-ring` (UI) | `bg` / `surface` | 10.6 / 9.4 | 3.0 |

Pairs not claimed: `border` against any surface (about 1.5:1 light, 1.4:1
dark) is decorative and never the only indicator; `primary-tint`, `chip-bg`
and `quote-bg` against `surface` are low-contrast by design (about 1.1 to
1.3:1) and every component that uses them also has a rule, a border, an
icon or a label that carries the meaning.

### 2.6 Colour rules

1. One filled `primary` element per screen. Processing has none. Result
   Low Confidence's filled element is the Call button.
2. `primary` on static text is forbidden: if it is plum, it is tappable.
3. Amber never touches a found deadline. A date that passed the verbatim
   guard is ink; otherwise there is no date.
4. `destructive` is text and outline only, never a filled surface, never
   an icon alone.
5. Never put a Source Quote Block directly on `bg`: paper on cream is
   invisible. Quote blocks live inside a Card, inside the Deadline Banner
   or as the Original Text Panel with its own border.
6. Do not reach for opacity to make a new colour. Add a token.
7. Increase Contrast (system setting): `border` switches to
   `border-strong`, `text-secondary` switches to `text-primary`, and
   `primary-tint` fills gain a 1 pt `primary` edge. No other changes needed
   because every text pair already exceeds 6:1.

---

## 3. Typography

System font (SF Pro) via Dynamic Type text styles only. No custom fonts, no
fixed point sizes, no `minimumScaleFactor`, no line limits anywhere a user
must read. Arabic and Tigrinya later fall back to the system's own scripts
automatically because the styles are semantic.

### 3.1 Text styles in use

Sizes are the default (Large) size with the AX5 size in brackets so Phase 6
can lay out both.

| Style | Default pt / line | AX5 pt | Weight used | Components |
|---|---|---|---|---|
| Large Title | 34 / 41 | 60 | Bold | Deadline Banner date only ("23 January 2027"). The one number worth the size |
| Title 1 | 28 / 34 | 58 | Semibold | Large Sentence Heading; Privacy Cover app name |
| Title 2 | 22 / 28 | 56 | Bold | Screen titles in content where the screen has no toolbar title (founder 2026-12-20: pushed screens use the system toolbar title, leading style, at the system size), sheet headers (Multi-page prompt question, Sender picker, AI explanation sheet, History explanation sheet), Error Card heading, Empty State sentence |
| Title 3 | 20 / 25 | 55 | Semibold | Card headers ("Explanation, made by AI", "What the letter says", "Contact NAV", "Letter text, as we read it"), Deadline Banner label "Deadline". (P33 corrects the AX5 sizes of Title 1, 2 and 3; the earlier note that Title 3 ends up smaller than Body no longer applies) |
| Headline | 17 / 22 | 53 | Semibold | Primary, Secondary and Call button labels; Option Row labels; Settings Row labels; Language Switcher segments and row label; Confidence Badge label; Page Marker; Redaction Chip label; Thumbnail Strip page labels; "Step {n}" numerals |
| Body | 17 / 22 | 53 | Regular | Every paragraph and sentence the user reads: AI Disclosure Line, explanation summary, what-the-letter-says items, every Source Quote Block quote, letter text in the Original Text Panel, status lines, count lines, reassurance lines, sender-and-type line, contact not-found sentence, provenance line, Settings explanatory lines and values, Quiet Link text, Understanding Prompt question, and the metadata lines `link.note`, `result.saved_on`, `history.row.letter_date`, `history.row.saved` and `about.version` (in `text-secondary`) |
| Callout | 16 / 21 | 51 | — | **Not used.** Dropped after the accessibility review: `link.note` is the privacy reassurance that decides whether a fearful user taps a link, `result.saved_on` is the only cue that a reopened result is old, and History dates are the only way to tell two letters apart. A type system with no exception below Body is easier to defend than one with one |
| Footnote | 13 / 18 | 44 | — | Not used. The only text smaller than Body on screen belongs to system UI we do not control (the Scanner, alerts). The AI Disclosure Line is Body, never Footnote: caption-size disclaimers were the pattern research told us fails |

Rule: nothing the user reads is below Body. No exceptions.

### 3.2 Line length and line height

- Content width at 390 pt: 350 pt inside screen margins, 318 pt inside a
  card. At Body that is roughly 42 and 38 characters per line, inside the
  35 to 55 range that suits a reader who follows one line at a time. Do not
  widen text beyond the card on larger phones; cap paragraph width at 560 pt.
- Line height: system defaults for single lines and buttons. For paragraphs
  that run three lines or more (explanation summary, letter text, quotes,
  Icon Row sentences) the lines stand 25 pt from line to line at default size (4.7 pt of extra
  line spacing), growing with the text style (P207).
- Paragraph spacing inside the explanation card: 24 pt, on Result and Low
  Confidence, live and saved. It does not grow with the text, so the page at
  the largest size does not get much longer (P207). In the letter text,
  paragraphs stand 12 pt apart, not an empty line; 24 pt at accessibility
  sizes, where the lines stand further apart too (P221).
- Headings use balanced wrapping where the platform offers it; no manual
  line breaks in copy.
- Numbers that the user compares (dates, phone numbers, counts) use
  monospaced digits so "12 34 56 78" aligns the same on screen and in the
  quote beneath it.
- **Digit-group break rule** (Phase 6 a11y review, blocker). A numeric run
  (date, phone number, count, amount) never gets a break opportunity inside
  a digit group, at any size, in any language. Break opportunities exist
  only at the run's own separators (space, dot, hyphen), and never between
  the last digit and a closing guillemet: the Source Quote Block binds «»
  to the quote's first and last character. So "23.01.2027" may render as
  "23.01." / "2027" but never as "23.01.20" / "27", and "12 34 56 78" wraps
  only at its spaces. A date split inside a group can be read as a
  different date, which is a G3 failure. Implementation: `.num` runs are
  no-wrap with explicit break opportunities after each separator;
  ios-architect mirrors this on device. See 3.5 for the Somali date form.

### 3.3 Expansion allowances

- Somali strings run 30 to 40 % longer than English; Norwegian 10 to 20 %.
  Every label slot is laid out for the Somali length. Buttons are designed
  for three lines at default size and unlimited lines at AX sizes; they grow
  in height, never shrink text.
- Side-by-side arrangements are banned except: Language Switcher segments
  (below AX1 only), the Understanding Prompt's three buttons (below AX1
  only), label-and-value in Settings Rows (value drops below the label when
  it cannot fit on the same line). Everything else stacks.
- No string is truncated. If a mockup shows an ellipsis, the mockup is
  wrong.
- At AX3 and above no text shares its line with a symbol (rule 5.4). This
  gives every label the full content width (350 pt at the margin, 318 pt in
  a card) before any word-level break is considered.
- Word-level overflow: at AX5 a card holds about ten characters per line,
  and the system breaks a longer word character by character because there
  is no Somali hyphenation dictionary. Not truncation, but unreadable. Phase
  6 tests the ten longest approved Somali strings at AX5 (button labels,
  `redact.chip`, `badge.check_this`, `page.marker`, endonyms) and reports
  every character-broken word to the founder for a shorter form.

### 3.4 Mixed-direction text

All three MVP languages are LTR, so this is preparation, not visible today.

- Every Source Quote Block, the Original Text Panel and the Norwegian type
  word in parentheses on the sender line are isolated LTR runs with the
  Norwegian language attribute (`nb`) so VoiceOver switches voice and so an
  RTL UI later does not reorder them. Alignment inside the quote follows the
  quote's own direction (leading edge of Norwegian = left), while the block
  itself sits at the UI's leading edge.
- Dates, phone numbers and counts are wrapped as isolated runs so digit
  order never reverses inside RTL text. Phone numbers and every quoted date
  are forced to Latin digits (`numberingSystem = latn`) in every UI
  language, so the number on screen matches the Western digits on the
  paper; UI-only dates (saved-on, history rows) may follow the locale.
- VoiceOver voice for Somali: to our knowledge iOS ships no Somali (or
  Tigrinya) voice. A `so`-tagged range is read by the fallback voice with
  another language's phonetics. Keep the `so` attribute on every Somali
  range anyway (correct for the future, harmless now) and never re-tag
  Somali as `nb` or `en` to get a voice. ios-architect confirms on device
  which voice iOS uses for `so` ranges and whether the fallback follows the
  phone language. This is a known platform gap, recorded here and to be
  recorded in the DPIA; it also means any later read-aloud of `summary_so`
  cannot use on-device speech (founder questions Q-A1 and Q-A2, section 11).
- The Redaction Chip is the inverse case: a UI-language island inside a
  Norwegian LTR island. Its label gets the UI language attribute and its
  own isolate, so a Somali chip reads cleanly now and an Arabic chip later
  renders RTL inside the LTR paragraph without disturbing the surrounding
  Norwegian (P5-3).
- Language Select heading lines and Option Rows carry their own language
  attribute and isolate per row (4.7 in screens.md).

### 3.5 Date and number formats (P5-8)

- English: "12 December 2026" (the `en_GB` form). Norwegian: "12. desember
  2026". Somali: the system's long form, "Janaayo 23, 2027" (R12,
  superseding the numeric form "12.12.2026"). Never a relative form ("in 5
  weeks") in MVP (F-6).
- A date with a year, in digits or written out, is never split when one line
  can hold it, at any text size: it begins on a new line instead. When it is
  wider than the line it breaks before the year. Only when the day and the
  month together have no room on a line does it also break between them, at a
  space, and never inside a digit group (P190, 3.2). Month names and Somali
  forms are still the founder's to check.
- No line begins with a comma or a full stop, except where the word before it
  fills the line: a word is never broken in its middle for a mark (P218).
- Phone numbers are shown grouped exactly as printed in the letter's quote,
  so the user can match them.

---

## 4. Spacing and shape

### 4.1 Grid and scale

4-pt base. Spacing tokens: `space-1` 4, `space-2` 8, `space-3` 12, `space-4`
16, `space-5` 20, `space-6` 24, `space-8` 32, `space-10` 40, `space-12` 48.
Spacing does not scale with Dynamic Type; text does, so rows get taller and
spacing stays constant.

| Measure | Value |
|---|---|
| Screen margin (leading and trailing) | 20 |
| Top content inset below the navigation bar | 16 |
| Gap between content blocks | 24 |
| Gap between cards in a list | 16 |
| Card padding | 16 all sides |
| Row padding (Option, Settings, Icon Row) | 16 vertical, 16 horizontal; on the Privacy Promise the four rows have 8 pt above and below, not at accessibility sizes (P184, P221) |
| Icon-to-text gap in rows | 12 |
| Gap between stacked buttons | 12 |
| Button block bottom inset | safe area + 16 |
| Source Quote Block padding | 12 all sides, 16 on the leading side to clear the 3 pt rule |
| Compact Source Quote Block padding | 8 vertical, 12 horizontal (16 leading) |
| Chip padding | 4 vertical, 8 horizontal |
| Sheet top inset | 24 under the grabber and Close control |

### 4.2 Radii

Three radii, one per family. Nothing else.

| Family | Radius |
|---|---|
| Cards, Deadline Banner, Source Quote Block, Original Text Panel, Error Card, Thumbnail | 16 |
| Buttons (Primary, Secondary, Call, Language Switcher group and segments), Option Row, Settings group | 12 |
| Chips (Redaction Chip, Confidence Badge, dialog-word chip on Camera Primer) | 8 |

Icon circles in Icon Rows are fully round (44 pt). Sheets use the system
corner. Nothing is a pill except those circles.

### 4.3 Touch targets

| Control | Minimum height | Width |
|---|---|---|
| Primary Button, Call button | 56 | Full content width |
| Secondary Button (including Stop, Jump to Send and destructive variants) | 56 | Full content width |
| Option Row, Settings Row, History row, Sender picker row, Language Switcher row (AX1 and above) | 56 | Full content width |
| Language Switcher segment (below AX1) | 48 | One third each, 1 pt separators |
| Quiet Link | 44 hit area (text may be shorter) | As wide as its text plus 16, at least 44 |
| Thumbnail (Thumbnail Strip) | 72 wide × 96 tall image (portrait page) plus label; cell width is max(72, label width); 44 hit area guaranteed | — |
| Redaction Chip, Confidence Badge | Not interactive; no target | — |
| AI Disclosure Line (tappable) | 56 | Full width |
| Sheet Close / Cancel control | 44 × 44 as drawn, laid out at 48 | — |

Sheet Close and Cancel are laid out at 48 × 48 and drawn at least 44: a
sheet that is not of full height is drawn at 0.96. A Quiet Link is at least
44 wide ("Xir" was 37). The Back button's frame is 48 × 36 (the system's
bar sets the height); its touch area is at least 44 × 44.

All heights grow with text. Buttons are always stacked, full width, never
side by side. Up to xxxLarge a screen's buttons are pinned below the
scrolling page, which ends above them; at accessibility sizes they stand at
the end of the scroll. On Redaction Preview and on the result screens they
are part of the page at every size. Where the page is higher than the
screen, the scroll bar shows itself once when the screen comes (P184).

A screen that has just come in takes no tap for 0.6 s (screens.md 1.3).

### 4.4 Elevation

Light: cards use `surface` with a 1 pt `border`, no shadow. Sheets and the
Error Card use `surface-elevated` with a soft shadow (8 pt blur, 2 pt offset,
`text-primary` at 12 %). Dark: shadows are dropped; elevation is carried by
the lighter `surface-elevated` value.

---

## 5. Iconography

SF Symbols only, rendered with the text style of the text they accompany so
they scale together, weight matched (Regular with Body, Semibold with
Headline), monochrome rendering in the token of the adjacent text. Never an
icon without a visible label; never a label whose meaning depends on the
icon. Symbols that point in a direction (chevrons, arrows, "opens outside")
use the `.forward` / `.backward` variants so they mirror in RTL; symbols
that depict objects (camera, phone, lock, calendar) do not mirror.

### 5.1 Three symbols carry the forward path

A user who cannot read the labels must still be able to learn "the big
plum button with this symbol moves me on". Rule, applied to every Primary
Button:

The symbol follows **what the button does**, never its label. The same
word on two buttons that do different things gets two different symbols,
because for the non-reader the symbol is the only thing to learn.

- Every confirm or continue primary carries `checkmark.circle`: Continue,
  I understand, Done (Multi-page prompt), Yes this is right, Done (Result),
  Turn on history.
- Every send primary carries `paperplane`: Send for explanation, and **Try
  again on the Processing Error Card**, which re-sends the same text over
  the network (the retry note says so). It is the same symbol as the "Is
  sent" boundary row and the Send button the user just tapped, and it is
  the G2 signal that something leaves the phone.
- Every scan button carries `doc.viewfinder`: Scan a letter, Scan again
  (a Secondary Button today), and **Try again on Error Unreadable**, which
  returns to the camera.
- "Try again" is therefore never a confirm/continue button and never
  carries `checkmark.circle` (Phase 6 a11y review, major 5).
- The Call button carries `phone.fill`; Open Settings carries `gearshape`.

Backwards and declining Secondary Buttons keep a backwards symbol:
`chevron.backward` for Back and Not now, `arrow.counterclockwise` for Take
again, Start over and No scan again, `stop.circle` for Stop and go back.
So the forward option always looks forward and the backward option always
looks backward.

### 5.2 Symbol table

| Concept | Symbol | Paired label (English placeholder) | Used in | Note |
|---|---|---|---|---|
| Scan / camera | `doc.viewfinder` | "Scan a letter", "Try again" (Error Unreadable: returns to the camera) | Camera Primer primary, Scan again, Error Unreadable primary | `camera` as fallback |
| Camera (permission) | `camera` | "Tap Camera" | Camera Denied step 2 | |
| Document / letter | `doc.text` | "Letter text" | Original Text Panel pill | |
| Pages / multi-page | `doc.on.doc` | "Add page", "{n} pages so far" | Multi-page prompt | |
| Add page | `doc.badge.plus` | "Add page" | Multi-page prompt | |
| Take again | `arrow.counterclockwise` | "Take again" | Multi-page prompt, Page actions | |
| Privacy (read on phone, not stored) | `lock.shield` | Privacy Promise rows 1 and 3, Redaction Preview count line | | |
| Stays on your phone | `iphone` | "Stays on your phone: the photo." | Redaction Preview boundary row 1, History sheet | |
| Is sent | `paperplane` | "Is sent: the text below." / "Sent without your ID number." | Redaction Preview boundary row 2, Processing reassurance | |
| Redaction (chip) | `lock.fill` | "ID number removed" | Redaction Chip | Small, Headline weight |
| Not in backup | `icloud.slash` | "Saved letters are not included in your phone's backup." | History explanation sheet row 4 | |
| Language | `character.bubble` | "Choose your language" | Language Select heading, Settings Language row, Language Switcher (stacked header) | **verify**; fallback `globe` |
| Deadline, found | `calendar` | "Deadline" | Deadline Banner found | |
| Deadline, not found | `calendar.badge.minus` | "We did not find a deadline in this letter." | Deadline Banner not-found | |
| Deadline, could not find | `exclamationmark.circle` | "We could not find a deadline sentence." | Deadline Banner uncertain | Same symbol as the Confidence Badge, so "check this" has one symbol everywhere |
| Letter date | `calendar` | "Letter date" | Text Review, Low Confidence card | Same symbol as deadline; the label distinguishes |
| Phone / call | `phone.fill` | "Call 12 34 56 78" | Contact Block | Does not mirror |
| Official link, opens outside | `arrow.up.forward.square` | "Open nav.no" | Official Link Row | **verify** the `.forward` variant; fallback `arrow.up.right.square` which does not mirror (acceptable) |
| Uncertain / check this | `exclamationmark.circle` | "Check this" | Confidence Badge amber | |
| Not sure | `questionmark.circle` | "Not sure" | Confidence Badge neutral, History tag | |
| Confirm / continue (rule 5.1) | `checkmark.circle` | "Continue", "I understand", "Done", "Yes, this is right", "Turn on history" | Every confirm or continue Primary Button | Never "Try again": the symbol follows what the button does, and Try again either sends or scans |
| Send (rule 5.1) | `paperplane` | "Send for explanation", "Try again" (Processing Error Card: re-sends the same text) | Redaction Preview primary, Processing error primary | Same symbol as the "Is sent" boundary row |
| Verified / on | `checkmark.circle` | "Camera is on." | Camera Primer confirmation line | In `success-text` |
| Selection mark | `checkmark` | VoiceOver "Selected" | Option Row trailing | Paired with the row's label and a second indicator |
| Source quote | `text.quote` | "From the letter:" | Source Quote Block label | **verify**; fallback `quote.opening` |
| AI disclosure | `sparkles` | "Made by AI. It can be wrong…" | AI Disclosure Line, explanation card header (the AI explanation sheet rows are numbered, without symbols: founder 2026-12-20) | Never alone |
| History / saved letters | `clock.arrow.circlepath` | "Saved letters" | Camera Primer link, History title, Settings row | |
| Settings | `gearshape` | "Settings" | Camera Primer link, Settings title | |
| Delete | `trash` | "Delete this", "Delete all", "Delete all data", "Turn off and delete saved letters" | Result, History, Settings | In `destructive` with the word; mandatory on every destructive control |
| Stop | `stop.circle` | "Stop and go back" | Processing | |
| Back | `chevron.backward` | "Back", "Back to the letter" | Navigation, Secondary Buttons | Mirrors |
| Disclosure / go to | `chevron.forward` | Row labels | Settings Row, History row, Option Row that opens something | Mirrors |
| Open Settings, step 1 | `gearshape` | "Open Settings" | Camera Denied step 1 | Looks like the Settings app's icon (P196) |
| Toggle glyph | `switch.2` | "Turn it on" | Camera Denied step 3 | **verify**; fallback `togglepower` |
| More light | `sun.max` | "Use more light." | Error Unreadable tip 1 | |
| Hold still | `hand.raised` | "Hold the phone still…" | Error Unreadable tip 2, Blur Banner | |
| Whole page in frame | `rectangle.dashed` | "Keep the whole page in the picture." | Error Unreadable tip 3 | **verify**; fallback `viewfinder` |
| Ask someone | `person.2` | "You can also ask someone…" | Error Unreadable tip 4 | |
| Could not read | `doc.text.magnifyingglass` | "We couldn't read this photo." | Error Card header (unreadable) | |
| No connection / service | `wifi.slash` / `exclamationmark.triangle` | Service sentence | Processing Error Card | `wifi.slash` is not shown: there is no offline card (the name stays in the code) |
| Official sender | `building.columns` | "Who sent the letter?" | Sender picker | |
| Not a public office | `info.circle` | About Brevhjelp | Settings | |
| Support the app | `heart` | "Support the app" | Settings | |
| Jump to Send | `arrow.down.to.line` | "Jump to the Send button" | Redaction Preview Secondary Button | Also moves VoiceOver focus to Send |
| Blur, short form | `hand.raised` | "Blurry. Hold still." | Blur Banner at AX3 and above (`scanner.blur_banner_short`, new slot) | Not used: there is no live banner |
| Close | `xmark` | "Close" | Sheet controls | Always with the word |
| Empty | `tray` | "No saved letters yet." | History Empty State | |

Five names marked verify: `character.bubble`, `arrow.up.forward.square`,
`text.quote`, `switch.2`, `rectangle.dashed`. Each has a named fallback that
I am certain exists.

### 5.3 Mirroring in RTL, per symbol

ios-architect verifies each against SF Symbols' own mirroring flags; the
intent is fixed here.

| Must mirror (direction has meaning) | Must not mirror (depicts an object or a mark) |
|---|---|
| `chevron.forward`, `chevron.backward`, `arrow.up.forward.square`, `arrow.down.to.line`, `paperplane` (points in the "away" direction), `text.quote` (opening mark sits at the start of the reading direction), `doc.text`, `doc.text.magnifyingglass`, `doc.viewfinder`, `doc.on.doc`, `doc.badge.plus` (text lines and badges should sit at the leading side) | `checkmark`, `checkmark.circle`, `xmark`, `exclamationmark.circle`, `questionmark.circle`, `arrow.counterclockwise` (a rotation, not a direction), `camera`, `phone.fill`, `lock.fill`, `lock.shield`, `calendar`, `calendar.badge.minus`, `iphone`, `sun.max`, `hand.raised`, `rectangle.dashed`, `building.columns`, `gearshape`, `trash`, `stop.circle`, `sparkles`, `heart`, `tray`, `info.circle`, `person.2`, `wifi.slash`, `icloud.slash`, `character.bubble`, `switch.2`, `clock.arrow.circlepath` |

Phase 6 includes one RTL mock of the Deadline Banner with both quotes so
the quote rule, the left-aligned Norwegian and the mirrored chrome are seen
together before the rule is kept (section 12).

### 5.4 Symbols at AX3 and above: no text shares a line with a symbol

Phase 6 a11y review, major 3. Symbols scale with their text style, so at
AX5 a 1.2 em symbol costs about 64 pt plus its gap; a leading symbol and a
trailing chevron together take half the row, and measured Somali labels
("Qoraalka", "warqadda", "Luqadda", "Soomaali", "Warqadda", "Taariikhda",
"Lambarka", "aqoonsiga") broke mid-word. One rule, applied once, keyed on
the text-size class (AX3, AX4, AX5):

- **Leading symbols move above the text**, leading-aligned, as the Icon Row
  and the AI Disclosure Line already do at those sizes.
- **Trailing chevrons move below the text** at the trailing edge, as the AI
  Disclosure chevron already does.
- **Decorative symbols hide**: a symbol that only decorates a label whose
  words already carry the meaning (`text.quote` on quote labels, the
  Settings Row leading icons, `character.bubble` on the Language Switcher
  row) is removed at AX3+, as decorative heading icons already are. Symbols
  that carry meaning the words do not (the `trash` on destructive buttons,
  `paperplane` on Send, the Deadline Banner state icons) are kept, above
  the text.
- The text column is then the full content width: 350 pt at the margin,
  318 pt inside a card.

Components covered: Original Text Panel pill (6.14); Language Switcher row
form (6.12); Source Quote Block label (6.9, icon hidden); Settings Row (6.23,
leading icon hidden, chevron below); Official Link Row label (6.17, "opens
outside" symbol above); Card headers (6.7); Deadline Banner label (6.8);
Original Text Panel heading (6.14); Error Card header (6.19); Contact Block
provenance line (6.16); every Icon Row and icon-line (6.5); Redaction Chip
(6.13, lock above the label inside the chip); Confidence Badge (6.10, symbol
above the word inside the badge). Primary and Secondary Buttons already
stack symbol above label at AX3+ (6.1). Below AX3 nothing changes.
Remaining words wider than 318 pt at AX5 after this rule ("sharraxaadda",
"Fødselsnummer") are founder question Q-B1 and the hyphenation note in 9.

---

## 6. Components

Fixed structure per component: Anatomy (parts in reading order), Tokens,
States, Dynamic Type, VoiceOver, RTL, Do / Don't. Copy slot keys refer to
`screens.md`.

### 6.1 Primary Button

**Anatomy.** Full-width filled rectangle; a leading symbol (Headline
weight) chosen by rule 5.1 (`checkmark.circle` for confirm or continue,
`paperplane` for send, `doc.viewfinder` for scan, `phone.fill` for call,
`gearshape` for Open Settings); label (Headline), centred, wraps to any
number of lines. The symbol is not optional: it is the only part of the
button a non-reader can learn.

**Tokens.** Fill `primary`; label and symbol `on-primary`; pressed
`primary-pressed`; disabled `disabled-bg` with `disabled-text`; focus
`focus-ring`. Radius 12. Min height 56. Padding 16 vertical, 20 horizontal.

**States.** Default; pressed (fill darkens light / lightens dark, no scale
change); disabled (only on the Multi-page prompt while OCR runs; the label
stays readable at 5:1 and the reason is on screen in the
Progress/Reassurance line); focused (2 pt ring, 2 pt outside the edge).
There is no loading state inside the button: a long action gets its own
screen (Processing) or an inline line (OCR reading).

**Dynamic Type.** Label wraps, button grows; a three-line Somali label at
default size is expected and acceptable. Symbol scales with the label and
moves above the label when the label needs more than two lines at AX3 and
above, so the symbol never squeezes the text.

**VoiceOver.** Trait button. Label is the visible text only ("Scan a
letter"), never the symbol name. Hint only where the result is not obvious:
Send for explanation gets "Sends the text shown above to be explained".

**RTL.** Leading symbol moves to the trailing side automatically; label
alignment stays centred.

**Do / Don't.** One per screen, always the last block or the end of the
scroll. Never two filled buttons; never a filled button in `destructive`;
never a label that advises ("Appeal now"); never a primary without its
rule-5.1 symbol.

### 6.2 Secondary Button

**Anatomy.** Full-width outlined rectangle; leading symbol (backwards
symbol for Back, Not now, Take again, Start over and No scan again per rule
5.1; `stop.circle` for Stop; `arrow.down.to.line` for Jump to Send; `trash`
mandatory on every destructive variant); label (Headline).

**Tokens.** Fill `surface`; 1.5 pt outline `border-strong`; label and symbol
`primary`; pressed: fill `primary-tint`; disabled `disabled-bg`,
`disabled-text`, outline `border`; focus `focus-ring`. Radius 12. Min height
56 (raised from 52 after the accessibility review so Stop, Jump to Send and
the destructive buttons meet the 56 pt rule without a special case).
Destructive variant (Delete all, Turn off and delete saved letters, Delete
and turn off): label, symbol and outline `destructive`, fill unchanged,
`trash` symbol required.

**Named variants.**
- Stop (Processing): label `processing.stop`, English placeholder "Stop and
  go back" (changed from "Stop" so the one tappable thing on a waiting
  screen says its consequence; Somali to the founder, Q-A4), `stop.circle`,
  56 pt, the only control on the screen, also triggered by the VoiceOver
  escape gesture (6.18).
- Jump to Send (Redaction Preview): label `redact.jump`,
  `arrow.down.to.line`, placed **directly after the count line and before
  the two boundary Icon Rows**, at every size (Phase 6 a11y review, major
  1: after the boundary rows its top measured 1196 pt at AX5 on a 797 pt
  screen, so the shortcut that exists to save the scroll was itself off
  the first screen; after the count line it is expected at about 530 pt).
  Tapping scrolls to the Send button and moves VoiceOver focus to it, so a
  screen-reader user skips ten screens of Norwegian in one action.
  Promoted from a Quiet Link because the smallest control on the screen
  must not guard the longest scroll. Screen order (screens.md 2.7): heading
  → count line → Jump → boundary rows → reminder → letter panel → Send.
- Turn off history (Settings, history on): label
  `settings.history.turn_off_button`, English placeholder "Turn off and delete
  saved letters", destructive variant, see 6.23.

**States.** Default, pressed, disabled, focused; destructive variant.

**Dynamic Type.** As Primary Button.

**VoiceOver.** Trait button. Destructive variant adds the "destructive"
trait so VoiceOver warns.

**RTL.** As Primary Button.

**Do / Don't.** Always stacked below the primary with a 12 pt gap, never
beside it; always at least as wide as the primary. A screen may have several
secondaries (Error Card has one, Multi-page prompt has two). Processing's
Stop is a Secondary Button and the only control on that screen (P5-5: the
system allows a screen with zero primaries; it is deliberate and documented
on that screen).

### 6.3 Quiet Link

**Anatomy.** Symbol (Body weight) plus Body text, leading-aligned, in a 44 pt
hit area padded 8 pt around the text.

**Tokens.** Text and symbol `primary`; pressed `primary-pressed`; focus
`focus-ring`. No fill, no underline (plum already means tappable;
underlines would make the Official Link Row look like a web page). Under
Increase Contrast and when "Button Shapes" is on, a 1 pt `primary` outline
appears.

**States.** Default, pressed, focused. Never disabled: a Quiet Link that
cannot be used is removed.

**Dynamic Type.** Wraps to several lines; the hit area grows with it. In the
Camera Primer top bar, links stack vertically under the app name at AX1 and
AX2; at AX3 and above they move visually below the buttons, matching the
VoiceOver order, so the heading and Scan a letter are on the first screen
instead of 250 to 300 pt of chrome.

**VoiceOver.** Trait button (or link when it leaves the app: Privacy policy
is in-app, so button). Label is the text.

**RTL.** Symbol leading, text after it.

**Do / Don't.** Never the only route to a required action (Settings is also
reachable from Camera Primer's top bar at every size). Never caption size.

### 6.4 Large Sentence Heading

**Anatomy.** Optional centred symbol (Title 1 weight, in `text-secondary`,
decorative) above; one sentence in Title 1 Semibold, leading-aligned; in the
multilingual form, three sentences stacked with 12 pt between them, each in
its own language.

**Tokens.** `text-primary`; symbol `text-secondary`.

**States.** Single-language; multilingual (Language Select only); with
confirmation line beneath (Camera Primer "Camera is on." in `success-text`,
Body, with `checkmark.circle`).

**Dynamic Type.** Wraps to any number of lines. At AX3 and above the
decorative symbol hides before any text moves. The multilingual form grows
to three paragraphs; Continue sits at the end of the scroll.

**VoiceOver.** Trait header. Multilingual form is three header elements,
each with its language attribute (so, nb, en), read in the order shown.

**RTL.** Leading-aligned; each multilingual line follows its own direction
inside its own isolate.

**Do / Don't.** One sentence. No full stop styling tricks, no colour words.
Never ask the user to act in the heading ("Appeal within six weeks" is
forbidden; "Did we read this right?" is fine).

### 6.5 Icon Row

**Anatomy.** 44 pt round `primary-tint` circle holding a symbol in
`primary` (Headline weight); then one or two sentences in Body
(`text-primary`), all in one style (P52,
superseding "the first in Headline"); optional step number (Headline) before
the text on Camera Denied (symbol, number, text: P48). Without a symbol the
number stands in the circle (AI explanation rows).

**Tokens.** Circle `primary-tint`; symbol `primary`; text `text-primary`;
step number `text-secondary`.

**States.** Default; numbered (Camera Denied); the fourth "AI can be wrong"
row on Privacy Promise is visually identical to the others, by rule.

**Dynamic Type.** Up to AX2 the circle is at the leading edge with text
beside it. At AX3 and above the circle moves above the text and the row
becomes a vertical stack; the circle does not grow beyond 56 pt. In the
numbered variant the "Step {n}" numeral (Headline, `text-secondary`) sits on
the same line as the circle, leading, so the number and the circle form one
line above the sentence; the VoiceOver prefix is unchanged.

**VoiceOver.** One element: the text, with "Step {n} of {total}" prefixed
where numbered (`denied.a11y.step`). The symbol is hidden.

**RTL.** Circle leading, text trailing; mirrors.

**Do / Don't.** Never more than four rows on a screen. Never a row whose
meaning lives in the icon.

### 6.6 Option Row

**Anatomy.** Full-width `surface` rectangle, radius 12; label (Headline,
leading); optional second line (Body, `text-secondary`); trailing selection
mark (`checkmark`, Headline weight) when selected.

**Tokens.** Unselected: fill `surface`, 1 pt `border-strong`. Selected: fill
`primary-tint`, 2 pt `primary` ring, mark `primary`. Pressed:
`primary-tint` fill. Focus `focus-ring`. Min height 56.

**States.** Unselected, selected, pressed, focused. Selection is shown three
ways (fill, ring, mark) so no single cue carries it (screens.md 2.1).

**Dynamic Type.** Label wraps; mark stays top-trailing, aligned to the first
line. Rows grow; never a horizontal list of options.

**VoiceOver.** Radio-group semantics: "Soomaali, selected, 1 of 3"
(`lang.a11y.selected`). Each row's language attribute is its own language on
Language Select; the UI language elsewhere.

**RTL.** Mark at the trailing edge; label leading; each row isolated
(Language Select).

**Do / Don't.** No flags, no icons on language rows. Never pre-select a paid
tier on the Support screen; pre-select Soomaali on Language Select.

### 6.7 Card

**Anatomy.** `surface` rectangle, radius 16, 1 pt `border`, 16 pt padding;
header row (Title 3 with optional symbol, e.g. `sparkles` for the AI card);
body content.

**Tokens.** Fill `surface`; border `border`; header `text-primary`; AI card
header symbol `text-secondary`.

**States.** Default; AI-labelled (header includes `result.summary_label`,
English placeholder "Explanation, made by AI", changed from "The explanation
(made by AI)" because parentheses are a literacy barrier; the sender line's
parentheses around the Norwegian type word are the one justified use);
read-back (Text Review: three label-above-value rows, labels Body
`text-secondary`, values Body `text-primary`; a Source Quote Block for the
date sentence; a Confidence Badge on uncertain fields; "Not found" in plain
`text-primary`); read-back on Result (used in place of the single
sender-and-type sentence whenever `sender` or `letter_type` is in
`uncertain_fields`: two rows "From: NAV" and "Type: a decision (vedtak)",
each with its own badge where uncertain, see 6.10); History row card (sender
Headline, type and both dates Body
`text-secondary`, optional "Not sure" badge; any of sender, type and letter
date may be missing; whole card is one button).

**Dynamic Type.** Everything wraps; cards grow. History card's badge drops
below the sender line at AX1 and above.

**VoiceOver.** Explanation card is read paragraph by paragraph, header first.
Read-back rows are one element each ("From: NAV"). History card is one
button with the full row text in visual order, so the "Not sure" badge is
read right after the sender it sits beside: "NAV, Not sure, a decision,
letter date 12 December 2026, saved 20 December 2026" (6.10, Phase 6 a11y
review).

**RTL.** Mirrors; Source Quote Blocks inside stay LTR isolates.

**Do / Don't.** A Card separates app speech from letter speech: never put
a letter quote in white, never put app text on paper. Explanation card is
never amber and never carries a badge itself; badges go on items.

### 6.8 Deadline Banner

The Deadline Banner and its Source Quote Block are one component. The
found state cannot be rendered without the quote.

**Anatomy (found).** Full-width `deadline-bg` rectangle, radius 16, 16 pt
padding. Row 1: `calendar` symbol (Title 3 weight) plus label `deadline.label`
("Deadline") in Title 3 Semibold. Row 2: the date in Large Title Bold,
monospaced digits. Row 3, directly beneath with 12 pt gap and nothing in
between: a Source Quote Block in its nested variant (`deadline-quote-*`
tokens) with label `quote.from_letter` and the exact `deadline_source_quote`.
Row 4 (only when `deadline_basis = relative_anchored`): a second nested
Source Quote Block, 8 pt below the first, label `deadline.anchor_label`
(English placeholder "The letter's date:", changed from "Counted from the
letter date:" because two abstract ideas in one label is one too many for
the banner the persona reads mainly for the big date; the counting itself is
explained once in the AI explanation sheet, `aisheet.row4`, product-planner
to update; founder Q-A5) and `letter_date_source_quote` ("Dato:
12.12.2026"). Both quotes always render together in this case; the user sees
both sentences the date was computed from.

**Anatomy (not found).** `surface` rectangle, radius 16, 1.5 pt
`border-strong` outline. Row 1: `calendar.badge.minus` plus "Deadline" label
in Title 3, `text-primary`. Row 2: `deadline.none` in Body, `text-primary`.
No date, no quote, no amber.

**Anatomy (uncertain, Result Low Confidence B only).** `uncertain-bg`
rectangle, radius 16, 4 pt leading rule in `uncertain-accent`. Row 1:
`exclamationmark.circle` in `uncertain-accent` (the same symbol as the
Confidence Badge, so "check this" has one symbol to learn) plus "Deadline"
label in Title 3, `uncertain-text`. Row 2: `deadline.uncertain`
in Body, `uncertain-text`. No date, no quote, no guessed anything. This state
is reached for every reason `deadline` is null on a date-bearing type,
including `relative_unanchored`, until founder question F-9 is answered.

**Tokens.** Found: `deadline-bg`, `deadline-text`, nested quote tokens,
`quote-rule` light value. Not found: `surface`, `border-strong`,
`text-primary`. Uncertain: `uncertain-bg`, `uncertain-text`,
`uncertain-accent`.

**Place.** At accessibility sizes the banner stands before the explanation
card (P191), on Low Confidence B too (P220).

**States.** Found absolute (one quote); found relative_anchored (two
quotes); not found; uncertain. There is no pressed state: the banner is not
a control. There is never a Confidence Badge on it and never an amber found
state. The three states are told apart by fill (ink / white / amber), by
icon (calendar / calendar-minus / exclamation-circle) and by sentence, so
colour is never the only cue (P5-2).

**Dynamic Type.** The date is written out (R12) and wraps at its spaces
rather than shrinking. The nested quote "Dato: 12.12.2026" obeys 3.5 (P190),
with no break between its last digit and the closing guillemet. At AX3+ the
label's
symbol sits above the label (5.4). Quotes wrap as paragraphs. At AX5 the
banner may be a full screen tall; that is correct.

**VoiceOver.** One element, marked as a heading so that it is found by
moving from heading to heading (P193), read as: "Deadline, 23 January 2027.
From the
letter: Klagefristen er 6 uker fra datoen på dette brevet. The letter's date: Dato:
12.12.2026." Each quote portion carries the `nb` attribute. The date is
already in the spelled-out form of the UI locale. Not found and uncertain
states are one
element each, the sentence read in full.

**RTL.** Banner mirrors (icon and label at the leading edge, date
leading-aligned). Nested quotes are LTR isolates, left-aligned inside their
block, block at the UI's leading edge. Digits in the date are an isolated
run.

**Do / Don't.** Never a date without its quote; never a quote the client did
not verify verbatim; never amber on a found date; never "approximately" or
"in 5 weeks"; never a collapsed or truncated quote. If the component cannot
show the quote, it must render the not-found state instead.

### 6.9 Source Quote Block

**Anatomy.** `quote-bg` rectangle, radius 16 (standalone) with a 3 pt
`quote-rule` along the full leading edge inside the radius; label row:
`text.quote` symbol (verify) plus `quote.from_letter` in Body,
`quote-label`; the verbatim letter sentence in Body, `quote-text`, with real
quotation marks rendered by the component (Norwegian «…» marks, not typed
into the string).

**Variants.** Standalone (Text Review date sentence; Contact Block quote):
12 pt padding, 16 leading. Compact (under each what-the-letter-says item):
8 pt vertical padding, same rule, same label, same Body size; only the
padding shrinks (P5-9 answered: always visible, never behind a disclosure;
the deadline's quote is never collapsible whichever option the founder
prefers for items). Nested (inside the Deadline Banner): `deadline-quote-*`
tokens, radius 12, otherwise identical.

**Tokens.** `quote-bg`, `quote-text`, `quote-label`, `quote-rule`;
nested: `deadline-quote-bg`, `deadline-quote-text`, `deadline-quote-label`,
`quote-rule` light.

**States.** Default only. Never collapsible, never truncated, never
interactive: tapping does
nothing and nothing can be selected or copied, here or anywhere in the letter
text (P57; DPIA R-15). Line breaks of the letter inside a quote are drawn as
spaces.

**Dynamic Type.** Wraps; label and quote stack; rule runs the full height.

**VoiceOver.** Part of its parent element (Deadline Banner, item, Contact
Block) in the read order "label, quote"; the quote text has the `nb`
language attribute so the Norwegian voice reads it.

**RTL.** Bidi-isolated LTR; left-aligned Norwegian inside a block placed at
the UI's leading edge; the rule stays on the block's leading side (which is
the UI's leading side).

**Do / Don't.** Never on `bg` directly. Never paraphrase: the string is the
pipeline's verified quote, byte for byte. Never add our own words inside the
quotation marks.

### 6.10 Confidence Badge

**Anatomy.** Inline chip, radius 8, no border (dropped provisionally after
the accessibility review so it looks less like a small button; fill, symbol
and word still identify it; founder Q-A3 may instead make a tap scroll to
the quote); symbol (Headline weight) plus label (Headline). Two variants:
"Check this" (`badge.check_this`) and "Not sure" (`badge.not_sure`).

**Tokens.** Check this: fill `uncertain-bg`, symbol `uncertain-accent`, text
`uncertain-text`, symbol `exclamationmark.circle`. Not sure: fill `chip-bg`,
text and symbol `chip-text`, symbol `questionmark.circle`. Under Increase
Contrast both variants gain a 1 pt edge, `uncertain-accent` on the amber
badge and `chip-border` on the neutral one (the same mechanism as the
`primary-tint` fills in 2.6.7), because `chip-bg` on `surface` is about
1.2:1 and nothing else adds an edge in that mode (Phase 6 a11y review).

**States.** Check-this (amber; Text Review unsure field, Result medium
confidence rows and `uncertain: true` items); not-sure (neutral; History
rows and the Low Confidence saved copy). No pressed state: not a control.
The two variants differ by fill, by symbol and by word.

**Placement rule for the sender-and-type line.** The single sentence "From
NAV. This is a decision (vedtak)." can carry two uncertainties (`sender` and
`letter_type` both in `uncertain_fields`), and a badge beneath a sentence
does not say which half to check. So: when either is uncertain, the line is
rendered as the Card read-back state instead (6.7), two label-above-value
rows "From: NAV" and "Type: a decision (vedtak)", each with its own badge
where uncertain. The single-sentence form is used only when neither is
uncertain. product-planner to mirror this in screens.md 2.9.

**Dynamic Type.** The badge wraps as a whole onto its own line beneath the
row's value rather than splitting; the label itself may wrap inside the chip
at AX sizes.

**VoiceOver.** Never its own focus stop. Single-value rows (Text Review
read-back, Result read-back rows, contact row): read as the last part of the
row's element, "Letter date: 12 December 2026. Check this." History rows:
read in visual order, which puts the "Not sure" badge right after the
sender, "NAV, Not sure, a decision, letter date 12 December 2026, saved 20
December 2026" (Phase 6 a11y review; "badge last" applies to single-value
rows only). What-the-letter-
says items: read immediately after the claim and before the quote, "The
letter says you can complain within 6 weeks from the date on the letter.
Check this. From the letter:
Klagefristen er 6 uker fra datoen på dette brevet.", so the warning lands next to the
claim it qualifies rather than after a Norwegian sentence the listener may
not follow. product-planner to update screens.md 2.9 if accepted.

**RTL.** Symbol leading, text trailing; mirrors with the row.

**Do / Don't.** Never on the Deadline Banner. Never on the explanation card
as a whole. Never red. Never without the word. Never two badges under one
sentence.

### 6.11 AI Disclosure Line

**Anatomy.** Full-width strip at the very top of Result and Result Low
Confidence, inside the scroll content, `primary-tint` fill, radius 12, 12 pt
padding, min height 56. `sparkles` symbol (Body weight) leading; the sentence
`result.disclosure` (English placeholder "Made by AI. It can be wrong.
Compare it with the letter text below.", changed from "Check it against…"
because "against" is idiomatic and `aisheet.row4` already says "Compare …
with") in Body, `text-primary`; `chevron.forward` trailing in `primary` to
show it opens something.

**Tokens.** Fill `primary-tint`; text `text-primary`; symbols `primary`;
pressed fill `primary-tint` with a 1 pt `primary` edge; focus `focus-ring`.

**States.** Default, pressed, focused. Not dismissible, not a toast, never
hidden by scrolling it away before the user has seen it (it is the first
thing in the scroll). Tapping opens the AI explanation sheet.

**Dynamic Type.** Body, so at AX5 it is 53 pt text and several lines tall.
At AX3 and above the `sparkles` symbol moves above the text (as the Primary
Button symbol does) so it does not take 53 pt of a 300 pt line, and the
chevron moves below the text. Never Footnote.

**VoiceOver.** First element on the screen. Trait button; label is the
sentence; hint "Opens an explanation of how the result was made". In the UI
language. On arrival from Processing the screen posts a screen-changed
notification targeting this line, so focus lands on the disclosure and not
on whatever the push left it on; on the first result ever the AI explanation
sheet takes focus instead and the disclosure is focused when the sheet
closes.

**RTL.** Symbol leading, chevron trailing (mirrors).

**Do / Don't.** Never grey, never caption size, never a close button. The
text is fixed copy; it never changes with confidence.

### 6.12 Language Switcher

**Anatomy.** Both forms carry the visible label `result.lang.header`
(English placeholder "Language of the explanation"; new slot, SO/NB to
follow) so the user, and VoiceOver, know this changes the explanation and
not the app. Segmented form (below AX1): the label in Body `text-secondary`
above a group of three equal-width segments in one rounded (12) `surface`
container with a 1 pt `border-strong` edge and 1 pt `border-strong`
separators between segments so adjacent targets have a visible edge; each
segment is a 48 pt-min button with the endonym in Headline; the selected
segment has a `primary` fill, `on-primary` text and a leading `checkmark`,
the same mark the Option Row uses. Row form (AX1 and above): one
Settings-style row, 56 pt min, `character.bubble` (verify) leading, the
label in Headline, the current endonym in Body beneath it, `chevron.forward`
trailing; tapping opens a sheet of three Option Rows (6.6) with the same
label as the sheet header and a Close control. The explanation then starts
within one screen at AX5 instead of after 450 to 550 pt of stacked rows.

**Tokens.** Container `surface`, `border-strong`; unselected text `primary`;
selected fill `primary`, text and mark `on-primary`; pressed `primary-tint`;
focus `focus-ring`. Row form uses Settings Row tokens (6.23).

**States.** One of three selected; pressed; focused. Changes only
`summary_*` and item `text_*`; never the UI, the quotes or the letter text.
Does not persist past the result.

**Dynamic Type.** Segmented up to and including xxxLarge; row form at AX1
and above, and also at any size at which the longest endonym would wrap
inside its third (P5-4). The system segmented control is not used because
its label is 13 pt and does not scale; this is a custom group of three
buttons.

**VoiceOver.** Both forms are an accessibility container labelled
`result.lang.header`, so entering the group announces "Language of the
explanation". Inside: radio-group semantics, "Norsk, selected, 2 of 3", each
endonym with its own language attribute. Changing the selection posts an
announcement ("Explanation in Norsk"; built from `result.lang.header` and
the endonym, no new slot) and leaves focus on the control the user just
used; it does not move focus to the explanation. In the row form the row
reads "Language of the explanation, Soomaali, button" and the sheet is a
standard modal.

**RTL.** Segments run from the leading edge in reading order; the row form
mirrors like a Settings Row.

**Do / Don't.** Endonyms only, no flags, no codes ("SO"). Never a dropdown.
Never let the switcher change the quote language.

### 6.13 Redaction Chip

**Anatomy.** Inline, within the letter text: `lock.fill` (Headline weight)
plus `redact.chip` ("ID number removed") in Headline; `chip-bg` fill,
radius 8, 1 pt `chip-border`, 4 pt vertical and 8 pt horizontal padding;
baseline-aligned with the surrounding Body text with 2 pt extra line
spacing on lines that contain a chip.

**Tokens.** `chip-bg`, `chip-text`, `chip-border`.

**States.** Default only; never interactive. Identifiable without colour by
its box shape, its border and its words.

**Dynamic Type (P5-3, made precise).** Three rules, in order. (1) The chip
never exceeds the panel's content width. (2) When the label is wider than
the panel, the label wraps inside the chip, two or three lines at AX sizes;
a Headline Somali label at 53 pt can be 400 to 550 pt wide against a 280 pt
panel, so wrapping inside is the only way it fits. (3) The chip as a whole
moves to its own line as one unit rather than being split mid-chip across
paragraph lines. Never truncated, never clipped: the chip is the user's
visible proof of redaction (G1). Phase 6 mocks the longest approved Somali
`redact.chip` at AX5 inside the Original Text Panel (section 12).

**VoiceOver.** Not its own focus stop. Each paragraph of letter text is one
element; the chip is an attributed range inside it carrying the UI language
attribute, so the voice switches to read "ID number removed" and back to
`nb` without a focus stop, the same technique as the Deadline Banner's
per-range languages. A separate stop per chip would cut the consent
sentence on Redaction Preview into "text before, chip, text after" and a
screen-reader user could not follow it. screens.md 2.7 says "its own
element"; the wording there should become "its own language range"
(product-planner, not edited in this pass).

**RTL.** The chip's label is an isolated run in the UI language inside the
LTR Norwegian paragraph. Today (Somali, LTR) nothing visible changes; later
an Arabic label renders RTL inside the chip while the chip itself sits in
LTR flow. The lock symbol stays at the label's leading side in the label's
direction.

**Do / Don't.** Never amber (not an uncertainty), never red (not an error),
never dashed (not a placeholder). Never used for the proxy-side
"[number removed]" placeholder inside summaries, which is plain inline text
(`result.number_removed`).

### 6.14 Original Text Panel

**Anatomy (collapsed pill).** A Secondary-Button-shaped control, full width,
min height 56: `doc.text` symbol plus `original.pill` ("Letter text") in
Headline, `primary`; trailing `chevron.forward`.

**Anatomy (expanded).** `quote-bg` rectangle, radius 16, 1 pt
`border-strong`, 16 pt padding; heading `original.heading` ("Letter text, as
we read it") in Title 3, `quote-text`; the recognised text in Body,
`quote-text`, paragraphs preserved; Page Markers between pages; Redaction
Chips inline.

**Anatomy (Full text viewer sheet).** `surface-elevated` sheet with a Close
control; heading `fulltext.heading` ("Letter text, page {n} of {total}") in
Title 2; a page switcher as Option Rows when more than one page; the panel
for the current page only (P108), headed "Letter text, as we read it";
beneath it (live session only) the page photo labelled
`fulltext.photo_a11y`, radius 16 with a 1 pt `border-strong` edge, never
above the text. A cut letter shows and counts only the pages that were sent,
except on Text Review.

**Tokens.** Pill: `surface`, `border-strong`, `primary`. Expanded: `quote-bg`,
`quote-text`, `quote-label`, `border-strong`.

**States.** Pill; expanded; viewer live (text then photo); viewer saved copy
(text only). Always within one tap on every result screen. On a result the
expanded panel is the last block, below Done and Keep or Delete (P206).

**Dynamic Type.** Pill becomes a full-width row (it already is). Expanded
panel grows without limit; no "show more". Viewer stacks text above photo at
every size (nothing to mirror).

**VoiceOver.** Pill: button with hint "Opens the letter text". Expanded:
heading, then one element per paragraph of letter text in order; Redaction
Chips are UI-language ranges inside their paragraph element (6.13), never
separate stops; text carries `nb`. Photo is labelled "Photo of page {n}" and
otherwise not described.

**RTL.** The panel is an LTR isolate; its heading is in the UI language and
follows the UI direction, placed above the LTR text.

**Do / Don't.** Never behind more than one tap. Never edited or editable.
Never paraphrased; this is OCR output plus chips, nothing else.

### 6.15 Page Marker

**Anatomy.** A centred row between pages: a hairline `border-strong` on each
side of the text `page.marker` ("Page {n}") in Headline, `quote-label`. On
thumbnails: the same string as a label beneath the image, `text-primary`.

**Tokens.** `quote-label` inside the panel; `text-primary` on thumbnails;
`border-strong` hairlines.

**States.** Default only.

**Dynamic Type.** The hairlines shorten to make room; at AX3 and above they
disappear and the label stands alone.

**VoiceOver.** Read as plain text in sequence, "Page 2", so the user can
match screen to paper.

**RTL.** Symmetrical; the string follows the UI direction.

**Do / Don't.** One string everywhere (`page.marker`). Never a number alone.

### 6.16 Contact Block

**Anatomy.** Card (6.7) with header `contact.label` ("Contact NAV") in Title
3; the Call button: Primary-Button styling, min height 56, `phone.fill`
symbol plus `contact.call` ("Call 12 34 56 78") in Headline with the number
in monospaced digits; directly beneath, a standalone Source Quote Block with
the sentence the number came from. On the Sender picker contact card the
quote is replaced by the provenance line `picker.provenance` in Body,
`text-secondary`, with `building.columns` leading. Not-found form: header
plus `contact.none` in Body, `text-primary`, no button.

**Tokens.** Card tokens; Call button `primary`, `on-primary`,
`primary-pressed`; quote tokens; provenance `text-secondary`.

**States.** From letter (quote beneath); from allowlist (provenance beneath;
not used until there are checked numbers, R5); not found (sentence, no
button; also for a number that cannot be dialled or is printed with dots,
P63); without a proven sender there is no header; primary form (Result Low
Confidence: the
Call button is the screen's one filled element and sits first after the
heading); with "Check this" badge on the row when `contact` is in
`uncertain_fields` (badge sits above the button, never on it).

**Dynamic Type.** Button label wraps ("Call" / "12 34 56 78"); the number
never breaks mid-group. Quote wraps.

**VoiceOver.** One container; read order: header, "Check this" (when
`contact` is in `uncertain_fields`), the Call button, the quote. The button
is the actionable child, labelled "Call 12 34 56 78" with digits read
individually in pairs as printed; the quote follows with `nb`. Tapping hands
off to the system call confirmation, so the number is seen twice.

**RTL.** Phone symbol does not mirror; the number is an isolated LTR digit
run.

**Do / Don't.** The number comes from the verified quote or the shipped
allowlist, never from anywhere else. When there is no number, there is no
disabled button; the block says so in words.

### 6.17 Official Link Row

**Anatomy.** Full-width row inside a Card or standing alone on `surface`
with 1 pt `border`: `arrow.up.forward.square` (verify) symbol plus
`link.row` ("Open nav.no") in Headline, `primary`; beneath, `link.note`
("Opens in the browser. Your letter is not sent.") in Body,
`text-secondary`: it is the privacy reassurance that decides whether a
fearful user taps a link that leaves the app, so it is never smaller than
the label. Min height 56.

**Tokens.** `surface`, `border`, `primary`, `text-secondary`, pressed
`primary-tint`, focus `focus-ring`.

**States.** Default, pressed, focused; absent (not disabled) when the domain
is not allowlisted, the sender is not proven by the letter (P143, P149,
P159) or the sender is a bank or debt collector. Promoted to
the screen's filled primary on Result Low Confidence when no phone number
exists (then it uses Primary Button styling with the same label).

**Dynamic Type.** Label and note wrap; the note stays beneath.

**VoiceOver.** Trait link; label "Open nav.no"; hint is the note text. Opens
`SFSafariViewController` (decision 2026-12-20), which announces itself.

**RTL.** The "opens outside" symbol mirrors; the domain is an isolated LTR
run.

**Do / Don't.** Domain text only, no "https://", no path. Never a disabled
row; never a row for a domain the client's shipped allowlist does not
contain.

### 6.18 Progress/Reassurance

**Anatomy.** A horizontal indeterminate bar, 6 pt tall, radius 3, track
`border`, moving segment `text-primary` (not `primary`: rule 2.6.2 says
plum means tappable, and the bar is not; Phase 6 a11y review), full content
width; beneath it one status line in Body, `text-primary`: first the
neutral `processing.sending` ("Sending…", new slot) until the client
reports that bytes have been sent, then the reassurance sentence
(`processing.reassure.some` / `.none`) replaces it, with `paperplane` beside
it (Phase 6 privacy review F6-2, DPIA R-26: the reassurance must never
precede transmission). The line has the room of the longest of the three
sentences from the start, so Stop never moves (P111). Then
the Stop Secondary Button (6.2), 56 pt. Then, after about four seconds,
`processing.wait` in Body, `text-secondary`, fades in **beneath the Stop
button**, so the only control never moves when the line appears and is on
the first screen at every size (Phase 6 a11y review, major 2: with the wait
line above it, Stop's top measured 844 pt at AX5 on a 797 pt screen). Fixed
order: bar → status line → Stop → wait line. On the Multi-page prompt the
inline form is a smaller 4 pt bar plus `ocr.reading` in Body.

**Tokens.** `border`, `text-primary`, `text-secondary`; under Increase
Contrast the track becomes `border-strong`.

**States.** Sending before transmission ("Sending…"); sending after bytes
sent (reassurance); sending slow (wait line beneath Stop); inline reading
(prompt).
Reduce Motion: the segment still moves, but very slowly and without
bounce or easing overshoot (one crossing in about four seconds, linear);
a static half-filled bar was rejected because it looks like a determinate
bar stuck at 50 %, the stall feeling the component exists to avoid. The
ellipsis after "Reading the letter…" is static text in every mode.

**Dynamic Type.** Text wraps; the bar keeps its height.

**VoiceOver.** The bar is labelled `processing.a11y.progress` ("Explaining
the letter") with the progress-indicator trait; the "Sending…" line is
announced on arrival and the reassurance line when it replaces it;
`processing.wait` is announced once as a polite, queued announcement when
it appears, so it is not missed and does not interrupt. Stop is the only focusable control on Processing, 56 pt, labelled
"Stop and go back" (`processing.stop`, 6.2). The VoiceOver escape gesture
(two-finger Z) triggers Stop with the existing `processing.a11y.stopped`
announcement, because swipe-back is blocked and a screen-reader user needs
a standard way out.

**RTL.** The segment travels in reading direction.

**Do / Don't.** No spinner, no percentage, no timer, no "almost done". The
sentence names what left the phone and what did not.

### 6.19 Error Card

**Anatomy.** Content, in reading order: header row with a symbol (Title 2
weight, `text-primary`; above the heading at AX3+, 5.4) plus the blame-free
heading in Title 2, **one sentence only**: `processing.error.server_title`
("We couldn't
reach the service.") or `unread.heading`; then the Body text:
`processing.error.server_body` ("Nothing
was saved."), or the unreadable tips as Icon Rows (heading and body are two
slots, so a six-line heading at AX5 becomes one
idea; the offline card is superseded, V-G: the app cannot know that nothing
left the phone); for Processing errors the line
`processing.error.retry_note` in Body, `text-secondary`; then a Primary
Button and a Secondary Button stacked; on Error Unreadable a Quiet Link
"Close" beneath. Primary symbols follow rule 5.1: Processing Try again
carries `paperplane` (it re-sends), Error Unreadable Try again carries
`doc.viewfinder` (it returns to the camera); neither carries the checkmark. The container depends on
text size:

- **Below AX1: floating card.** `surface-elevated`, radius 16, shadow
  (light), 20 pt padding, centred over `scrim` (Error Unreadable, over a dark
  background) or replacing the progress block in place (Processing). Over a
  screen it floats only while the whole card with the screen margin fits
  between the safe areas; otherwise it is the sheet below (P76).
- **AX1 and above: full-height system sheet.** `surface-elevated`, system
  grabber, no extra control at the top (the ways
  out are the card's own buttons; swiping the sheet away is the way back), no
  scrim card, the content scrolling as an ordinary page with the
  system's scroll behaviour and indicators, the buttons at the end of the
  content with the standard bottom inset. This was the Phase 5 blocker: at
  AX5 the four-tip Error Unreadable is 1,300 to 1,600 pt tall, and a
  floating card that scrolls inside itself gives no scroll cue, so the only
  way out sat two screens down a nested scroll. A page that scrolls like
  every other page in the app does not have that problem.

**Tokens.** `surface-elevated`, `text-primary`, `text-secondary`, button
tokens. No red anywhere: the symbol is in `text-primary`.

**States.** Failed send (`exclamationmark.triangle`); unreadable, first
failure (three Icon
Rows) and second failure (four). Each in both containers.

**Dynamic Type.** Below AX1 it is a card while it fits (P76); otherwise and
at AX1 and above it is the sheet, and nothing scrolls inside anything
else. Its buttons take no tap for 0.6 s when it comes (P198). Phase 6 must
mock Error Unreadable, four-tip variant, at AX5
(section 12).

**VoiceOver.** Announced on appearance; focus moves to the heading in both
containers; what is behind the card or the sheet is hidden from VoiceOver. The retry note is read before the buttons.

**RTL.** Mirrors; symbol leading in the header.

**Do / Don't.** Never red, never an exclamation icon alone, never blame the
user ("you
moved the phone", "you must"). Always a second way out that is not "try again".
Never a nested scroll.

### 6.20 Blur Banner

**Not built** (P5-1: nothing of ours lies over the system scanner). The blur
check runs on the returned pages and Error Unreadable is the only feedback.
The text below is superseded and kept for the record.

**Anatomy.** `overlay-ink` rectangle, radius 12, 12 pt padding, placed below
the system scanner's top bar and above the shutter zone, leading-aligned,
never covering the shutter: `hand.raised` symbol plus `scanner.blur_banner`
in Body, `overlay-ink-text`.

**Tokens.** `overlay-ink`, `overlay-ink-text` (opaque, appearance-independent
because it sits on a live camera image).

**States.** Hidden; visible. Appears on a blurry frame, disappears on a sharp
capture. Per decision 2026-12-20 (P5-1 fallback), the live banner may not be
possible over VisionKit's scanner; then the blur check runs on the returned
pages and Error Unreadable is the only feedback. Phase 6 mocks both.

**Dynamic Type.** Wraps. At AX3 and above the full sentence at 53 pt is four
or five lines and would cover half the page the user is framing, so the
banner switches to the symbol plus a short slot, `scanner.blur_banner_short`
(new slot, English placeholder "Blurry. Hold still."; SO/NB to follow),
which is one or two lines. If the live banner does not survive P5-1, the
post-capture Error Unreadable is the only feedback at every size and this
slot is unused. Phase 6 mocks both (section 12). The banner still never
covers the shutter.

**VoiceOver.** Posted as an announcement when it appears. The announcement
is always the full `scanner.blur_banner` sentence, at every text size; the
short slot `scanner.blur_banner_short` is visual only (AX3+), because a
listener has no space problem (Phase 6 a11y review).

**RTL.** Symbol leading.

**Do / Don't.** Never amber or red over the camera. Never blocks the shutter.
Never announces the short form.

### 6.21 Thumbnail Strip

**Anatomy.** Horizontal row of page cells. Each cell: a portrait page image
72 pt wide × 96 pt tall (one value everywhere; the earlier 96 × 72 in 4.3
was an error) with radius 16 and a 1 pt `border-strong`, and the Page Marker
label beneath in Headline, `text-primary`, which may wrap to two lines. Cell
width is max(72, label width), so a long Somali label widens its own cell
rather than overflowing into the neighbour's. 8 pt gap between cells. Each
cell is a button opening the system Page actions sheet. Leading-aligned.
**Never scrolls sideways**: when the cells do not fit the content width the
strip switches to the vertical form instead (Phase 6 a11y review: a
sideways scroll with no visible cue is easy to miss). The visible label is
`page.marker` only ("Page 2"); the "{n} of {total}" wording exists only in
the VoiceOver label.

**Tokens.** `border-strong`, `text-primary`, `surface`.

**States.** 1 page; 2 or more; soft cap reached (the strip is unchanged; the
sentence above says it).

**Dynamic Type.** Measured breakpoint, the same rule as the Language
Switcher: horizontal up to xxxLarge, and vertical at AX1 and above, *at any
size at which the longest page label is wider than its thumbnail*, **and at
any size and page count at which the cells plus gaps do not fit the
content width** (so with more than about four pages at default size the
strip is already vertical). The vertical form is a list of rows, min 56 pt,
each with the thumbnail at the leading edge and its label beside it.

**VoiceOver.** Each cell: button, `page.a11y.thumb` ("Page 2 of 3, tap for
options"); never image-only.

**RTL.** Thumbnails run from the leading edge in reading order so capture
order matches reading order.

**Do / Don't.** No drag to reorder. No "+" tile; adding a page is a labelled
Secondary Button.

### 6.22 Empty State

**Anatomy.** Centred `tray` symbol (Title 1 weight, `text-secondary`), then
`history.empty` in Title 2, `text-primary`, centred, max width 320. No button.

**Tokens.** `text-secondary`, `text-primary`.

**States.** Default only.

**Dynamic Type.** Sentence wraps; symbol hides at AX3 and above.

**VoiceOver.** One static text element; symbol hidden.

**RTL.** Centred; nothing to mirror.

**Do / Don't.** No call to action: the way to add a letter is the start
screen. No illustration of a letter that could look like a real agency's.

### 6.23 Settings Row

**Anatomy.** Grouped list row on `surface`, radius 12 for the group, 1 pt
`border` separators: label (Headline, `text-primary`) leading; value (Body,
`text-secondary`) trailing; `chevron.forward` trailing in `text-secondary`;
optional explanatory line (Body, `text-secondary`) beneath spanning the
width, inside the same white row, with no separator above it. Rows that are
not destructive have a leading symbol. Destructive row: label `destructive`,
`trash` symbol leading in
`destructive`, no chevron.

**Tokens.** `surface`, `border`, `text-primary`, `text-secondary`,
`destructive`, pressed `primary-tint`, focus `focus-ring`. Min height 56.

**States.** Default; with value (Language: endonym; History: Off / On);
destructive (Delete all data). **History, on-state:** the row shows the
value "On" and its explanatory line (`settings.history.on_line`) and is
*not* tappable (no chevron, no action; there is nothing to open). Directly
beneath the explanatory line, inside the same group, a full-width Secondary
Button in the destructive variant: `trash` symbol plus
`settings.history.turn_off_button`, English placeholder "Turn off and delete saved
letters" (changed from "Turn off" so the label says what happens; Somali to
the founder). Tapping it opens the Turn off history Confirm Sheet. The
earlier "Turn off" Quiet Link inside the row was removed: a 44 pt link
nested in a 56 pt row that looks tappable as a whole, unreachable for
VoiceOver inside a one-element row, and with nowhere to go at AX5.

**Dynamic Type.** The value drops beneath the label when both cannot share a
line; the chevron stays trailing on the label's line. From AX3 the chevron
stands after the explanatory line, so that the explanation does not read as
a new row (P196), and leading symbols other than `trash` hide. The Turn-off
button
grows like every Secondary Button.

**VoiceOver.** One element per row with the value read last: "History, Off.
Nothing is saved…"; the History on-state row is a static text element,
followed by the Turn-off button as its own element with the destructive
trait. Destructive rows carry the destructive trait and the word "Delete"
in the label.

**RTL.** Label leading, value and chevron trailing; chevron mirrors.

**Do / Don't.** Destructive rows are identified by word and symbol, not only
by red. Never a toggle switch for History: it is a row that explains before
it turns on.

### 6.24 Understanding Prompt

**Anatomy.** Card: `feedback.question` ("Did this help you understand the
letter?") in Title 3; three equal Secondary Buttons `feedback.yes` /
`.partly` / `.no` in one row at default sizes (each a third of the width,
12 pt gaps, min 56 pt); a Quiet Link `feedback.skip` ("Not now") beneath,
leading.

**Tokens.** Card tokens; Secondary Button tokens; Quiet Link tokens.

**Lock.** After an answer the last buttons of the result take no tap for
0.6 s, because the page moves up (P197).

**States.** Shown (at most weekly); hidden; answered (the card disappears
with no thank-you animation; a one-line "Thank you." in Body may replace it
until the screen is left: new slot `feedback.thanks`, SO/NB to follow,
pending founder Q20).

**Dynamic Type.** The three buttons stack vertically at AX1 and above, and at
any size at which a label would wrap inside its third.

**VoiceOver.** Heading, then the three buttons as one container labelled
with `feedback.question` so the group is announced on entry, then the skip
link.

**RTL.** Buttons run from the leading edge; stacked form mirrors.

**Do / Don't.** Never a star rating, never emoji faces. Stores three counts
only; nothing per letter.

### 6.25 Privacy Cover

**Anatomy.** Full-screen `privacy-cover-bg` with the app name
`primer.app_name` ("Brevhjelp") in Title 1 Semibold, `privacy-cover-text`,
centred. Nothing else: no icon, no sentence, no blur of the content behind.

**Tokens.** `privacy-cover-bg`, `privacy-cover-text`.

**States.** Present (the moment the app resigns active, over every screen and
sheet, the page prompt with its page pictures too; not under the system's
camera question, P90) and absent. No animation in or out (decision
2026-12-20, DPIA R-14): it must be in place before the system takes its
snapshot.

**Dynamic Type.** The name wraps if it must; nothing else to size.

**VoiceOver.** Hidden from VoiceOver at all times (elements hidden, not a
modal): it exists for the system snapshot, not for the user, and an element
that disappears a frame later must never receive stale focus. No focus
change is posted in either direction.

**RTL.** Centred; nothing to mirror.

**Do / Don't.** Never a blurred snapshot of the content (blur can be
reversed and still reveals layout). Never a logo mark that resembles a
crest. The plum fill is the only place the brand colour fills a screen, and
it signals "closed", not "tap".

### 6.26 Confirm Sheet

**Anatomy.** System alert (UIKit alert controller): title in the system's
title style with the destructive verb in the question
(`confirm.delete_one.title`, `confirm.delete_all.title`,
`confirm.turn_off.title`, `confirm.delete_everything.title`); optional
message (`confirm.delete_everything.note`); two actions: the destructive verb
(`confirm.delete`, `confirm.delete_all.cta`, `confirm.turn_off.cta`) with
the destructive style, and `confirm.cancel` with the cancel style.

**Tokens.** System alert colours; our tokens do not apply. The system
destructive red is accepted here because the control is the platform's and
the user has seen it in every other app.

**States.** Default. The destructive action is never the default (bold)
action.

**Timing.** One component for every deletion (P178). The alert opens half a
second after the last tap, and taps in between only start the wait again
(P182). A red button pressed within 1 s after the alert opened deletes
nothing; the question is asked again (P189). "Cancel" always works.

**Dynamic Type.** System handles wrapping; our titles are one sentence so
they stay readable at AX5.

**VoiceOver.** System alert semantics.

**RTL.** System mirrors.

**Do / Don't.** Verb in the button label ("Delete", not "OK"). Cancel always
present. Never a custom sheet for destructive confirmation.

---

## 7. Motion

Motion is minimal and never decorative.

- Navigation uses system push and sheet transitions. Nothing else animates
  except: the Progress/Reassurance bar, the wait line on Processing (a 150
  ms fade),
  the Camera Primer "Camera is on." line (a 150 ms fade), and
  pressed states (colour change only, no scale, no bounce).
- Reduce Motion: pushes become crossfades (system), our own fades become
  immediate,
  the progress bar moves slowly and linearly with no bounce or overshoot
  (6.18; never a static half-filled bar, which reads as stuck), and symbol
  effects are never used.
- No haptics on results. The system scanner's capture haptic is the only one.
- No celebratory animation on a result, ever: a result is information about
  a letter, not an achievement, and the letter may be bad news.
- The Privacy Cover has no transition in either direction.
- Nothing auto-dismisses on a timer; nothing auto-advances (screens.md
  navigation rule 4).

---

## 8. Dark mode and contrast notes

- Dark is not an inversion. Neutrals are desaturated near-blacks with a hint
  of warmth; `primary` becomes a lavender that stays ≥6.5:1 on every dark
  surface; `uncertain` and `success` become light text on deep tints;
  `destructive` becomes a soft coral. The Deadline Banner inverts to light
  paper on the dark screen so it stays the highest-contrast block on the
  Result; its nested quote block is therefore light in both appearances and
  uses the fixed `deadline-quote-*` values.
- Elevation in dark is carried by `surface-elevated` being lighter than
  `surface`, not by shadows.
- Every text pair exceeds 6:1 in both appearances except `quote-rule` and
  `chip-border`, which are non-text boundaries and exceed 3:1. There is no
  pair that passes in one appearance and fails in the other.
- Increase Contrast: see rule 2.6.7. Smart Invert: the app sets
  `accessibilityIgnoresInvertColors` on the page photo only, so the letter
  photo is not inverted; all other colours are allowed to invert.
- Bold Text: Headline and Semibold styles become Bold; the design has no
  Light or Thin weights so nothing disappears.
- The Blur Banner uses fixed ink tokens because it sits on a live camera
  image of unknown brightness.

---

## 9. Localisation notes

- String Catalog keys are exactly the copy slot keys in `screens.md`
  section 2 (`result.disclosure`, `deadline.label`, `quote.from_letter`,
  `redact.chip`, …). No key is renamed by this document.
- New slots added here, to be carried into the catalog and the Somali
  review list: `result.lang.header` (6.12, "Language of the explanation"),
  `feedback.thanks` (6.24, "Thank you."), `scanner.blur_banner_short` (6.20,
  "Blurry. Hold still.", only if the live banner survives P5-1), and, if the
  founder chooses the fourth Deadline Banner state in F-9,
  `deadline.period_label`.
- English placeholders changed by the accessibility pass (key unchanged,
  English only; the Somali form is the founder's in every case):
  `result.disclosure` → "Made by AI. It can be wrong. Compare it with the
  letter text below."; `result.summary_label` → "Explanation, made by AI";
  `deadline.anchor_label` → "The letter's date:"; `processing.stop` → "Stop
  and go back"; `settings.history.turn_off_button` → "Turn off and delete saved
  letters"; `settings.history` → "Saved letters" so the feature has one name
  everywhere (Camera Primer link, History title, Settings row; F-4). The
  slot tables in `screens.md` still carry the old English; product-planner
  updates them.
- The counting explanation removed from `deadline.anchor_label` belongs in
  `aisheet.row4` (one added sentence, English to be proposed by
  product-planner).
- Plural slots (`multipage.count`, `redact.count.some`) are catalog plural
  rules; the Somali rule is founder question F-8.
- Endonyms (`lang.option.so` "Soomaali", `.nb` "Norsk", `.en` "English") and
  proper names (NAV, Skatteetaten, UDI, Helfo) are fixed strings, not
  translated.
- Every Norwegian letter quote and the letter text carry the `nb` language
  attribute; every UI string carries the UI language; the Redaction Chip
  inside Norwegian text carries the UI language (6.13).
- `{ios_allow_word}` on Camera Primer is the system's own string in the
  phone language, rendered in a chip (radius 8, `chip-*` tokens) and never
  translated by us.
- Hyphenation: a single word wider than its line may get the hyphen iOS
  draws (P64). Never inside a number or a web address; a domain breaks after
  its dot.
- Layout direction is injected by the app's LocalizationController (decision
  2026-12-20), not by the device locale, so an RTL UI language later flips
  every leading/trailing rule above without code changes to components.

---

## 10. Do not

- No government colours: no NAV red, no state or agency dark blue, no UDI
  orange, no Helfo teal, no Skatteetaten or Lånekassen green as brand.
- No flags, no crests, no coats of arms, no map of Norway, no agency
  logos, no look-alike wordmarks.
- No lorem ipsum. Invented letter content with invented names and no valid
  ID numbers only (the running example in `screens.md`).
- No icon-only controls (one exception: the system toolbar back chevron, founder 2026-12-20, VoiceOver label `nav.back`), no icon-only states, no colour-only states.
- No amber on a found deadline; no date without its quote.
- No red fills; red is text and outline on Delete only.
- No `primary` colour on static text or decorative shapes.
- No text below Body for anything the user must read; no Footnote
  disclaimers.
- No side-by-side buttons except the two named exceptions below AX1.
- No truncation, no `minimumScaleFactor`, no line limits on content.
- No toasts, no auto-dismiss, no timers, no celebratory animation,
  no confetti, no emoji.
- No chat input, no "ask a question" field anywhere.
- No copy that advises, predicts, reassures about outcomes or says "you
  should".
- No paraphrased quotes; no quotes outside quotation marks; no quotes on
  `bg`.
- No system segmented control (13 pt label) and no dropdowns.
- No `WKWebView`; official links open in `SFSafariViewController` only.
- No Callout or Footnote on anything the user reads; Body is the floor.
- No nested tap targets: never a link or button inside a row that is itself
  tappable.
- No nested scrolling: content taller than the screen becomes a page or a
  sheet, never a card that scrolls inside itself.
- No separate VoiceOver focus stop for inline marks (Redaction Chip,
  Confidence Badge); they are ranges or trailing parts of their element.
- No primary button without its rule-5.1 symbol.

---

## 11. Open questions for the founder

- **D-1. Palette confirmation.** Plum (muted indigo-violet on warm
  off-white) is chosen over Clay and Moss for the reasons in 2.2. Does the
  colour feel right to you and to the Somali-speaking adults you know, and
  does it carry any association in the community I have not seen? If you
  prefer one of the rejected directions, say which risk you accept.
- **D-2. Brand mark.** The design has no logo mark: the app name is set as
  plain text in Title 1 on the Camera Primer and the Privacy Cover. Do you
  want a small abstract mark (for example an envelope outline with a speech
  mark) for the App Store icon only, with the in-app chrome staying
  text-only? Any mark must pass the "could not be mistaken for an agency"
  test in 1.
- **D-3. Wordmark.** Should "Brevhjelp" appear as a styled wordmark (fixed
  letterforms) or stay as live text in the system font? Live text scales
  with Dynamic Type and localises trivially; a wordmark reads as a brand.
  Proposed: live text in MVP.
- **D-4. Deadline Banner as ink.** The found deadline is a near-black block
  with light text, deliberately hue-free so it cannot be read as warning,
  success or link. Does a dark block feel "serious" or "alarming" to the
  readers you know? If alarming, the alternative is the paper-coloured
  not-found styling with a 4 pt `primary` leading rule (loses the colour
  grammar rule that plum means tappable).
- **D-5. Somali date form** (P5-8): month names and order for the Somali UI,
  or keep the numeric "12.12.2026" that matches the paper. **Now urgent**
  (Phase 6 a11y review blocker, restated as Q-B2 there): the numeric form
  has no space to wrap at and could split inside the digits at AX5; until
  you answer, the mocks wrap it only at a dot ("23.01." / "2027") and never
  inside a group (3.2, 3.5). A spelled month wraps at spaces like Norwegian
  and English and removes the problem.
- **D-6. Per-item quotes always visible** (P5-9): six items with six
  Norwegian quotes is a long Somali screen. This document chooses always
  visible, compact. Acceptable, or do you want them visible only for
  "Check this" items?
- **D-7. F-9 still open.** If you choose the fourth, date-less Deadline
  Banner state, it will use the not-found styling (white, outlined) with the
  quote nested beneath a new label `deadline.period_label`, no amber, no
  date; this document has reserved the slot.

Questions raised by the accessibility review (`docs/archive/a11y-review-phase5.md`
section 4), carried here in the reviewer's words:

- **Q-A1. Read-aloud of the Somali explanation.** Would hearing the
  explanation help the readers you know more than reading it? If yes, the
  on-device route is closed (no Somali voice in iOS); the choices are a
  third-party Somali TTS on device (if one exists and can be bundled),
  server-side TTS (the summary would leave the phone a second time; a DPIA
  addition), or no audio in MVP with the slot reserved. Which do you want
  explored in Phase 6? (Phase 6 leaves a one-row slot under the explanation
  card header and the what-the-letter-says header so adding "Listen" later
  does not reflow the screen; nothing is designed.)
- **Q-A2. VoiceOver in Somali.** Blind or low-vision Somali speakers using
  VoiceOver will hear Somali text read by a non-Somali voice. Do you know of
  users in this situation, and is it acceptable to ship with the limit
  documented, or should the Norwegian-easy summary be offered to VoiceOver
  users as the spoken default?
- **Q-A3. "Check this" badge that does nothing when tapped.** Options: drop
  its border so it looks less like a button (done provisionally in 6.10), or
  make a tap scroll to the quote beneath. Preference?
- **Q-A4. Stop on Processing.** The English placeholder is now the sentence
  "Stop and go back" so a wrong tap is less likely. The Somali form is yours.
- **Q-A5. Second quote label in the Deadline Banner.** "Counted from the
  letter date:" or the simpler "The letter's date:" (now the English
  placeholder)? Length matters at AX5 (three to four lines either way in
  Somali).

**Open (Phase 10).** The app has no icon yet (P31). It is needed before
TestFlight (Phase 13).

---

## 12. Phase 6 required mocks from the accessibility pass

In addition to the ten screens in Somali plus one Norwegian and one English,
Phase 6 must produce these, each at the size named, before Gate 6:

1. Error Unreadable, four-tip variant, at AX5, as the full-height sheet
   (6.19). The blocker fix is not proven until this exists.
2. Result, explanation card and Deadline Banner, at AX5, to see the Title 3
   header (44 pt) under Body (53 pt) and decide whether weight carries it
   (3.1).
3. Original Text Panel with the longest approved Somali `redact.chip` at AX5,
   two chips in one sentence (6.13).
4. Language Switcher in the row form at AX1 and the sheet it opens (6.12).
5. Thumbnail Strip, three pages, at the size where the longest Somali page
   label first exceeds 72 pt, in both the horizontal and the vertical form
   (6.21).
6. Settings with History on, showing the non-tappable row and the Turn-off
   button beneath it (6.23).
7. Processing, sending state, with "Stop and go back" at default and AX5
   (6.18), in the order bar → status line → Stop → wait line, so Stop is on
   the first screen at AX5 (target top under 600 pt).
8. Redaction Preview at AX5 showing the Jump to Send button directly after
   the count line and before the boundary rows (6.2), so Jump is on the
   first screen at AX5 (target top under 700 pt).
9. Blur Banner at default and at AX3 with the short slot, plus the
   post-capture Error Unreadable fallback (6.20).
10. One RTL mock of the Deadline Banner with both quotes, Arabic-direction
    chrome with placeholder RTL text, to see the quote rule and
    left-aligned Norwegian together (5.3).
11. The ten longest approved Somali strings at AX5 in their real containers,
    with every character-broken word listed for the founder (3.3).

---

## Notes for other agents

- **accessibility-reviewer (Phase 6 pass):** the blocker and majors 1 to 5
  from `docs/archive/a11y-review-phase6.md` are applied in this revision:
  digit-group break rule (3.2, 3.5, 6.8); Jump to Send after the count line
  (6.2, 12.8); Stop before the wait line with the bar segment in
  `text-primary` (6.18, 12.7); the AX3+ "no symbol on the text line" rule as
  new 5.4 with the component list (3.3 points to it); Try again symbols
  follow the action (5.1, 5.2, 6.19). Minors applied: Error Card heading /
  body split (6.19); History row read in visual order (6.7, 6.10); Blur
  Banner always announces the full sentence (6.20); Thumbnail Strip never
  scrolls sideways (6.21); Confidence Badge 1 pt edge under Increase
  Contrast (6.10). Major 6 (medium-confidence, not-found banner and
  Text Review "Check this" mocks) and the unmocked components are for the
  mockup agents. The privacy pass (`docs/archive/privacy-review-phase6.md`) adds
  the neutral `processing.sending` line before the reassurance (6.18) and
  the names/amounts reminder on both Redaction Preview variants (6.2 order
  note, screens.md 2.7).
- **accessibility-reviewer:** every blocker and major from
  `docs/archive/a11y-review-phase5.md` is applied: Error Card as a sheet at AX1+
  (6.19); Callout dropped entirely, Body is the floor (3.1); Thumbnail Strip
  measured breakpoint and 72 × 96 (6.21); History on-state Turn-off button
  (6.23); Redaction Chip wrap-inside rule and paragraph-level VoiceOver
  element with a language range (6.13, 6.14); Language Switcher container
  label, row form at AX1+, separators, checkmark, announcement instead of
  focus move (6.12); sender-and-type read-back rows when uncertain and item
  badge read before the quote (6.10); Stop as "Stop and go back", 56 pt,
  polite `processing.wait`, escape gesture (6.18, 6.2); Jump to Send as a
  Secondary Button that moves focus (6.2); Somali voice gap documented
  (3.4); rule-5.1 symbols (5.1, 6.1). Minors applied as plain edits; the
  Confidence Badge border is dropped provisionally pending Q-A3. Please
  re-check 6.19 and 6.13 in Phase 6 against mocks 1 and 3 in section 12.
- **privacy-reviewer:** the Privacy Cover is a solid fill with the app name
  only, no transition, hidden from VoiceOver (6.25); the History row shows
  sender, type and dates only (6.7); nothing in the design system introduces
  a new data flow. Q-A1 (read-aloud) would, if answered with server-side
  TTS; nothing is designed for it.
- **ios-architect:** five SF Symbol names to verify (5.2) and the mirroring
  table to confirm against SF Symbols' flags (5.3); confirm on device which
  voice VoiceOver uses for `so`-tagged ranges and whether the fallback
  follows the phone language (3.4); Latin-digit forcing for phone numbers
  and quoted dates (3.4); the VoiceOver escape gesture mapped to Stop on
  Processing (6.18); the custom three-segment Language Switcher and its row
  form (6.12); paragraph-level accessibility elements with per-range
  language attributes in the Original Text Panel (6.13); monospaced digits
  (3.2); the Error Card presented as a sheet at AX1 and above (6.19).
- **somali-language-reviewer:** no Somali in this document. New slots for
  the Phase 6 Somali list: `result.lang.header`, `feedback.thanks`,
  `scanner.blur_banner_short`, and conditionally `deadline.period_label`.
  Changed English placeholders (same keys): `result.disclosure`,
  `result.summary_label`, `deadline.anchor_label`, `processing.stop`,
  `settings.history.turn_off_button`, `settings.history`. Expansion allowance is
  +30 to +40 % (3.3); if Somali for any button label routinely exceeds
  three lines at default size, tell me which and I will widen the slot or
  shorten the English. Section 12 item 11 will give you the list of
  character-broken words at AX5.
- **product-planner:** three screens.md wording changes are proposed, not
  made here: (1) 2.7 Redaction Chip "its own element" → "its own language
  range" (6.13); (2) 2.9 the sender-and-type line becomes two read-back rows
  when `sender` or `letter_type` is uncertain (6.10); (3) 2.9 the item badge
  is read before the quote (6.10). Also: the English placeholders listed in
  section 9 should be updated in the 2.x slot tables; `aisheet.row4` gains
  one sentence explaining how a counted deadline is computed (6.8); "Saved
  letters" becomes the one name for History in every slot (F-4). This
  document answers P5-2, P5-3, P5-4, P5-5, P5-8 (proposed, founder to
  confirm Somali) and P5-9 (always visible, compact); P5-1 and P5-6 were
  already resolved in `docs/decisions.md`; P5-7 (VisionKit outline wording)
  remains for ios-architect's device check.
