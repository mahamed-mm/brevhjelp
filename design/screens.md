# Brevhjelp — Information architecture and screen inventory

Status: Phase 3 draft, 2026-12-20, revised the same day with the privacy
review addendum (`docs/archive/privacy-review-phase3.md`, S1 to S12) and the Phase 4
pipeline decisions (`docs/ai-pipeline.md` 3.1, 4, 8) applied, and aligned
with the Phase 5 accessibility review (`docs/archive/a11y-review-phase5.md`) and
the Phase 6 reviews (`docs/archive/a11y-review-phase6.md`,
`docs/archive/privacy-review-phase6.md`). Awaiting Gate 3.
Updated 2026-12-24 (Phase 10) to say what the app does. "P…" is a ruling
of the Phase 10 ledger, "R…" one of `docs/archive/plan-phase-10.md`.
Owner: ui-designer. Inputs: `docs/user-flows.md` (13 screen names, unchanged),
`docs/prd.md` sections 4 and 5, `research/summary.md`.
Not in this document: colours, type sizes, spacing, icons, mockups. Those are
Phase 5 (`design/design-system.md`) and Phase 6 (`design/mockups/`). This is
structure and content only.

## How to read this document

- The 13 screens are the ones named in `docs/user-flows.md`. Sheets that open
  over a screen (multi-page prompt, sender picker, confirm dialogs, and so on)
  are listed under the screen that owns them. They are not new screens.
- Every content block is named so Phase 5 can turn it into a component. The
  component names are fixed: see section 3.
- "Leading" and "trailing" are used throughout, never left and right. All
  three MVP languages read LTR; Arabic and Tigrinya-script-adjacent RTL
  layouts come later, and every layout must mirror without redesign.
- UI strings are English placeholders. Each slot is marked "(SO/NB to
  follow)". No Somali is written here. The founder approves all Somali copy.
- The guardrails G1 to G8 are the eight numbered guardrails in `CLAUDE.md`.
  "P" numbers are research patterns in `research/summary.md`.
- The running example letter is invented: a NAV decision about unemployment
  benefit with the printed date line "Dato: 12.12.2026", the deadline
  sentence "Klagefristen er 6 uker fra datoen på dette brevet." and a
  contact sentence "Har du spørsmål, kan du ringe oss på 12 34 56 78." The
  phone number is a placeholder. No real person, address or ID number
  appears anywhere. In Schema 1.0 terms (`docs/ai-pipeline.md` section 4)
  this deadline is `relative_anchored`: the deadline sentence states the
  period *and names its start* ("fra datoen på dette brevet"), and the
  letter's date line is quoted as `letter_date_source_quote`, so 12.12.2026
  plus 6 weeks gives 23 January 2027. A sentence that states only a period
  with no start in the letter, such as a bare "innen 6 uker" or "6 uker fra
  du mottok vedtaket", is `relative_unanchored` under pipeline rule 3 and
  shows no date at all, even when a letter date is printed (see 2.9 block 7
  and F-9). The privacy review of Phase 6 (F6-1) changed the example from
  the earlier bare form for exactly this reason.
- Rule applied everywhere: the app explains, it never advises. No copy slot
  below may suggest a course of action beyond what the letter itself says.

---

## 1. Information architecture

### 1.1 Screen graph

```mermaid
flowchart TD
    %% Full screens
    LS["Language Select"]
    PP["Privacy Promise"]
    CP["Camera Primer<br/>(start screen)"]
    CD["Camera Denied"]
    TR["Text Review"]
    RP["Redaction Preview"]
    PR["Processing"]
    RS["Result"]
    RL["Result Low Confidence<br/>A: not sure / B: partial"]
    HI["History"]
    ST["Settings"]

    %% System UI
    DLG(["iOS camera permission dialog"])
    SC(["Scanner<br/>VisionKit document camera"])
    SET(["iOS Settings app"])
    PH(["Phone app"])
    SAF(["Safari / in-app browser"])

    %% Sheets and overlays
    MP{{"Multi-page prompt<br/>sheet over Scanner"}}
    EU{{"Error Unreadable<br/>card or sheet, camera closed"}}
    SP{{"Sender picker sheet"}}
    FT{{"Full text viewer<br/>sheet"}}
    AIS{{"AI explanation sheet<br/>first result only"}}
    HS{{"History explanation sheet"}}
    SUP{{"Support the app<br/>sub-screen of Settings"}}

    LS -->|Continue| PP
    PP -->|I understand| CP
    CP -->|Scan a letter, first time or denied| DLG
    CP -->|Scan a letter, permission granted| SC
    DLG -->|Allow| SC
    DLG -->|Don't Allow| CD
    CD -->|Open Settings| SET
    SET -->|return to app| CP
    CD -->|Not now| CP
    CP -->|Settings| ST
    CP -->|Saved letters, only when history is on| HI

    SC -->|pages captured| MP
    MP -->|Add page / Take again| SC
    MP -->|Done, OCR on device| TR
    MP -->|Done, a page cannot be read| EU
    SC -->|Cancel| CP
    EU -->|Try again| SC
    EU -->|I can't take a better photo| SP
    SP -->|Call| PH
    SP -->|Open link| SAF
    EU -->|Close| CP

    TR -->|Letter text pill| FT
    FT -->|Close| TR
    TR -->|No, scan again| SC
    TR -->|Back, pages kept| MP
    TR -->|Yes, this is right| RP
    RP -->|Back| TR
    RP -->|Send for explanation, network| PR
    PR -->|Stop / Back to the letter| RP
    PR -->|confidence high or medium| RS
    PR -->|low, needs_human_help, or partial| RL

    RS -->|first result ever| AIS
    AIS -->|I understand| RS
    RS -->|Letter text pill| FT
    RS -->|Call| PH
    RS -->|Official link| SAF
    RS -->|Keep this letter, history off| HS
    RS -->|Done| CP
    RL -->|Call| PH
    RL -->|Official link| SAF
    RL -->|Scan again| SC
    RL -->|No contact found| SP
    RL -->|Done| CP

    HI -->|tap a row| RS
    RS -->|Delete this, saved copy| HI
    ST -->|Language| LS
    LS -->|pick, from Settings| ST
    ST -->|History, when off| HS
    HS -->|Turn on history| ST
    ST -->|Support the app| SUP
    ST -->|Delete all data| LS

    classDef full fill:#fff,stroke:#333,stroke-width:1px;
    classDef sys fill:#fff,stroke:#333,stroke-dasharray:4 3;
    classDef sheet fill:#fff,stroke:#333,stroke-width:1px;
    class LS,PP,CP,CD,TR,RP,PR,RS,RL,HI,ST full;
    class DLG,SC,SET,PH,SAF sys;
    class MP,EU,SP,FT,AIS,HS,SUP sheet;
```

The app today differs in three places from the graph's first form: the
page prompt comes once, after the system scanner returns (there is no blur
banner over the camera); Error Unreadable stands on a dark background with
the camera closed; and Open Settings on Camera Denied is not shown (R8).

Node shapes: rectangles are full screens we own; stadium shapes (dashed) are
system UI we cannot restyle; hexagons are sheets or overlays owned by the
screen beneath them. The Mermaid colours are diagram-only and carry no
meaning for the product.

### 1.2 Presentation mode of every screen

| Screen | Mode | Notes |
|---|---|---|
| Language Select | Full screen | First launch: no back. From Settings: standard back. |
| Privacy Promise | Full screen | Shown once. Back to Language Select allowed. |
| Camera Primer | Full screen, root | Start screen on every later launch. No back. |
| Camera Denied | Full screen | Pushed from Camera Primer. |
| iOS camera permission dialog | System UI | Phone language, not app language. Cannot be restyled. |
| Scanner | System UI, full-screen cover | VisionKit document camera, with nothing of ours over it. The Multi-page prompt and Error Unreadable come after it has closed. (P5-1: no live blur banner; superseded.) |
| Multi-page prompt | Sheet after the Scanner | As high as its content, full height when that does not fit. It cannot be swiped or scrubbed away (P96). |
| Text Review | Full screen | Pushed after OCR. |
| Full text viewer | Sheet, full height | Owned by Text Review and Result. |
| Redaction Preview | Full screen | Last screen before the only network call. |
| Processing | Full screen, blocks navigation | No swipe-back. Stop is the only control. |
| Result | Full screen | Pushed; Done pops to Camera Primer. Also reached from History. |
| AI explanation sheet | Sheet | By itself on the first result only, once per install; later from the AI Disclosure Line. As high as its text (P188). It takes no tap in the first 1.1 s, Close included (P217); a swipe closes it at any time. Four rows numbered 1–4 (Icon Row, step style, no symbol: founder 2026-12-20). |
| Result Low Confidence | Full screen | Same shell as Result. |
| Error Unreadable | Card or full-height sheet over a dark background | The camera is closed. The card floats while all of it fits; otherwise, and always from AX1, it is a sheet (P76). |
| Sender picker | Sheet | Owned by Error Unreadable and Result Low Confidence. Depends on founder Q18. |
| History | Full screen | Pushed from Camera Primer. |
| History explanation sheet | Sheet | Owned by Settings and Result. |
| Settings | Full screen | Pushed from Camera Primer. |
| Support the app | Full screen, sub-screen | Cut candidate; may ship as placeholder. |
| Confirm dialogs | System alert | Delete this, Delete all, Turn off history, Delete everything. It opens half a second after the last tap (P178, P182); a red button pressed within 1 s after that asks again (P189). |
| Privacy policy, About the AI explanation, About Brevhjelp | Full screen, sub-pages of Settings | Bundled in-app text in all three languages. No network; no web view. The privacy policy is also reachable from Privacy Promise. A web copy of the policy is optional and secondary. |
| Privacy Cover | Overlay, system-triggered | Shown over every screen and sheet of the app, the page prompt with its page pictures too, whenever the app resigns active; removed on return. It stays away while the system's camera question is on the screen (P90). See section 3. |
| iOS Settings app, Phone app, Safari | System UI | Leave the app. On return the app resumes where it was. |

### 1.3 Navigation rules

1. One stack, no tab bar. Camera Primer is the root. Everything else is
   pushed or presented from it.
2. The scan loop (Scanner → Text Review → Redaction Preview → Processing →
   Result) is one forward path. Back is available on Text Review and
   Redaction Preview. Processing has Stop instead. A fresh result has no
   Back and no swipe back: its buttons are the way out. A saved copy has
   Back.
3. Done on any result screen pops the whole stack to Camera Primer and
   discards everything held in memory, including the page photos and the
   unredacted text. On a saved copy, Done returns to the list (P92).
4. Nothing opens automatically on a timer. Every transition follows a tap,
   a capture, or a response arriving. VoiceOver users must never lose their
   place to an auto-dismiss.
5. Sheets have a visible Close or Cancel control at the top as well as the
   system swipe-down, because swipe-down is not discoverable for this
   audience. (The Error Card as a sheet keeps its ways out in the content.)
6. A screen that has just come in, or comes back, takes no tap for 0.6 s
   (P91, P127), so that a double tap cannot accept something unseen. Some
   places lock longer or again; each screen says so. VoiceOver and Switch
   Control are not slowed down.

---

## 2. Screen inventory

Fixed structure for each screen: Purpose; Entry / exit; Content blocks in
reading order; Primary action and secondary actions; State variants;
Guardrail mapping; Accessibility; RTL; Copy slots.

A note that applies to every screen: all copy is rendered at the phone's
Dynamic Type size. No text style below Body is used anywhere: secondary
and explanatory text is Body in the secondary text colour, never Caption,
Footnote or Callout (a11y review, Phase 5). At AX3 and above no text
shares its line with a symbol: leading symbols move above the text,
trailing chevrons move below it at the trailing edge, and purely
decorative symbols hide (design-system 5.4, Phase 6 a11y review). Numeric
dates, phone numbers and counts never break inside a digit group
(design-system 3.2). Nothing truncates. Headings and buttons wrap to as
many
lines as they need; buttons grow in height, never shrink their text. Lists
are vertical stacks, one item per row, icon paired with text. Every
tappable element is at least 44×44 pt and, for Hodan, preferably 56 pt or
taller for primary and secondary buttons.

A shared state variant, **Backgrounded (Privacy Cover)**, applies to every
screen and every sheet. The moment the app resigns active (app switcher,
incoming call, Control Centre, lock), a neutral full-screen view showing
only the app name replaces the content, so the snapshot iOS writes to disk
for the app switcher contains nothing from the letter (DPIA D14, R-14). It
is removed when the app becomes active again. The one exception is the
system's camera question over Camera Primer: the cover stays away, so the
user can see the word to tap (P90). The screens with letter content are Text
Review, the Full text viewer, Redaction Preview, Processing, Result, Result
Low Confidence, History and the Multi-page prompt, whose page pictures can
show an ID number; each lists "Backgrounded" in its state variants below.

Nothing on any screen can be selected or copied, quotes included (P57).

---

### 2.1 Language Select

**Purpose.** Let the user pick the UI language before reading anything
else, with Somali pre-selected so an unsure user can simply continue.

**Entry.** First launch (root). Settings → Language.
**Exit.** Continue → Privacy Promise (first launch). Picking a row →
back to Settings with the whole UI re-rendered (from Settings).

**Content blocks, in reading order.**

1. **Large Sentence Heading, multilingual form.** One neutral icon (a
   speech-bubble or globe family, decided in Phase 5) above the heading,
   which is rendered three times, once in each language, each line in its
   own language, Somali first. There is no single "default language" line
   the user must already read.
2. **Option Row ×3.** Soomaali, Norsk, English, written as endonyms, no
   flags. Each row is full width, icon-free, with a selection mark at the
   trailing edge. Somali is pre-selected on first launch; from Settings, the
   current language is marked.
3. **Primary Button.** Continue (first launch only). Its word is in the
   language of the marked row, at once (P135). From Settings, the row tap
   itself applies the change and there is no button.

**Primary action.** Continue. **Secondary.** None on first launch. From
Settings: back.

**State variants.**
- First launch: Soomaali pre-selected, Continue visible, no back.
- From Settings: current language marked, Continue hidden, back visible,
  row tap applies immediately and returns.

**Guardrail mapping.** G1: the choice is stored on device only (language
code). No network. Indirectly serves G7 by ensuring the disclosure later
appears in a language the user chose.

**Accessibility.** Option Rows are read with their name and "selected" (or,
from Settings,
"Current language"). The position "1 of 3" is not read yet: there is no
copy key (P53). The multilingual heading is three separate accessibility
elements, each with its language attribute set (so, nb, en) so VoiceOver
pronounces each correctly. At accessibility text sizes the heading wraps
onto several lines per language; the rows stay full width and grow. The
selection mark is never the only indicator: the selected row also has a
stronger border or background (Phase 5).

**RTL.** Selection mark sits at the trailing edge. Row text aligns leading.
The language rows themselves always render in their own direction (an
Arabic row later is RTL inside an LTR screen); use per-row bidi isolation.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `lang.heading` | "Choose your language" (SO/NB to follow), rendered once per language |
| `lang.option.so` | "Soomaali" (endonym, fixed string; spelling to be confirmed by founder) |
| `lang.option.nb` | "Norsk" (endonym, fixed string) |
| `lang.option.en` | "English" (endonym, fixed string) |
| `lang.continue` | "Continue" (SO/NB to follow) |
| `lang.a11y.selected` | "Selected" (SO/NB to follow), VoiceOver only |
| `lang.a11y.current` | "Current language" (SO/NB to follow), VoiceOver only, Settings mode |

---

### 2.2 Privacy Promise

**Purpose.** State in three skimmable promises what happens to the letter,
plus one honest line that the AI can be wrong, before the user ever opens
the camera.

**Entry.** Language Select → Continue (first launch only).
**Exit.** I understand → Camera Primer. Back → Language Select. Privacy
policy → bundled in-app page (the same page as Settings → Privacy policy,
in the UI language; no network).

**Content blocks, in reading order.**

1. **Large Sentence Heading.** One sentence.
2. **Icon Row ×4.** Three promises and one honesty row, each an icon plus
   one or two short sentences. The fourth row is visually equal to the
   first three, not smaller or greyer.
3. **Footer lines.** That Brevhjelp is not a public office
   (`privacy.not_office`), and that it is for adults (Assumption A8).
4. **Quiet Link.** Privacy policy.
5. **Primary Button.** I understand.

**Primary action.** I understand. **Secondary.** Privacy policy (quiet
link). Back.

**State variants.** None. Shown once; the promise-seen flag is stored on
device. At the first launch "I understand" takes no tap for 1.1 s, because
it stands where Continue stood (P196).

**Layout.** The four rows have 8 pt above and below them, not 16, so that the policy
link shows in Somali on a screen 874 pt high (P184). Where a
page is higher than the screen, the scroll bar shows itself once when the
screen comes (P184; this holds on every screen).

**Guardrail mapping.** G1 (rows 1 and 2 state on-device reading and
redaction), G2 (row 3 states no storage, no training), G7 (row 4 is the
first AI disclosure the user meets). P2.

**Accessibility.** Each Icon Row is one accessibility element: the icon is
decorative, the text is the label. Reading order top to bottom. At the
largest sizes each row becomes icon above text rather than icon beside
text; Phase 5 defines the breakpoint. The primary button is pinned below the
scrolling page up to xxxLarge and
sits at the end of the scroll at accessibility sizes. Row 1 carries the
shield symbol.

**RTL.** Icons sit at the leading edge of each row. Rows mirror. The
privacy-policy page is bundled text in all three languages and renders in
the UI language and direction.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `privacy.heading` | "What happens to your letter" (SO/NB to follow) |
| `privacy.row1` | "Your letter is read on your phone." (SO/NB to follow) |
| `privacy.row2` | "ID numbers are removed on your phone before anything is sent." (SO/NB to follow) |
| `privacy.row3` | "We do not store your letter. The text is sent only to explain it and is not used for training." (SO/NB to follow) [verify against provider DPA, Phase 4] |
| `privacy.row4` | "The explanation is made by AI. It can be wrong. Always check it against the letter." (SO/NB to follow) |
| `privacy.footer` | "Brevhjelp is for adults." (founder 2026-12-20: no "Made by" here; the maker is named in Settings → About) |
| `privacy.policy_link` | "Privacy policy" (SO/NB to follow) |
| `privacy.cta` | "I understand" (SO/NB to follow) |

---

### 2.3 Camera Primer (start screen)

**Purpose.** Be the calm start screen of the app and, just in time, tell
the user why the camera is needed, what is not stored, and the exact word
they will tap in the iOS dialog.

**Entry.** Privacy Promise → I understand (first time). App launch (every
later time). Done from any result. Return from iOS Settings. Not now from
Camera Denied. Back from Settings and History.
**Exit.** Scan a letter → iOS dialog (first time, or when denied) or
Scanner (granted). Settings. Saved letters (only when history is on).

**Content blocks, in reading order.**

1. **Top bar.** App name at the leading edge as plain text, no logo mark
   that could be mistaken for an agency. Quiet Link to Settings at the
   trailing edge, icon plus text. Quiet Link to Saved letters beside it
   only when history is on.
2. **Dialog hint line (first use only).** "Your phone will ask you. Tap
   {ios_allow_word}." The token is the exact string iOS will show in the
   phone's own language, rendered inside a small chip (chip colours, so it
   does not look like a button: P195) so the user can recognise it on the
   next screen. It stands above the picture and the sentence, in the upper
   third, because the system's question covers the middle (P90). It is shown
   only when the phone is in Norwegian ("Tillat") or English ("Allow"); in
   any other phone language it is left out (R9). See section 4.8.
3. **Illustration slot.** A dimmed, abstract viewfinder outline (not a live
   camera; no permission yet). Decorative, hidden from VoiceOver. It goes
   where it would push the sentence under the buttons, and always at
   accessibility sizes (P136).
4. **Large Sentence Heading.** One sentence on why the camera is needed
   and that the photo stays on the phone.
5. **Primary Button.** Scan a letter.

At accessibility sizes, when the camera is allowed, the button stands near
the top: the app name, at AX1 and AX2 the two links under it, then "Scan a
letter", then the sentence (P191). VoiceOver keeps its order (name,
sentence, button).

"Not now" is gone from this screen: it did nothing (P195, superseding the
earlier Secondary Button).

**Primary action.** Scan a letter. **Secondary.** Settings; Saved letters.

**State variants.**
- First use (permission not yet asked): dialog hint visible, no Saved
  letters link.
- Returning, permission granted: dialog hint hidden; Scan a letter opens
  the Scanner directly. Saved letters link visible only when history is on
  (also while a failed "Turn off and delete" leaves it on: P117).
- Returning, permission denied: dialog hint hidden; Scan a letter opens
  Camera Denied, not the system dialog (iOS will not re-ask).
- Just returned from iOS Settings with permission now granted: same as
  "granted"; a one-line confirmation under the heading, "Camera is on.",
  shown until the
  next tap. It fades in, not with Reduce Motion.

**Guardrail mapping.** G1: states that the photo stays on the phone. No
network, no storage on this screen.

**Accessibility.** When this screen takes the place of another first screen,
VoiceOver is told that the screen changed (P137). Reading order: app name,
heading, hint, primary, then the quiet links (which sit visually at the top
but are
moved after the primary action in VoiceOver order so the first thing a
screen-reader user hears is what the screen is for). The dialog-word chip
is read as "the word on the button will be: {ios_allow_word}" with the
language attribute of the phone language. At AX1 and AX2 the links stack under the app name; from AX3 they stand at
the end, below the button and the sentence. At accessibility sizes the name
scrolls with the page.

**RTL.** App name leading, links trailing. The viewfinder outline is
symmetrical and does not mirror. The dialog-word chip renders in the phone
language's own direction.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `primer.app_name` | "Brevhjelp" (fixed, pending founder Q5) |
| `primer.sentence` | "To read a letter, Brevhjelp needs the camera. The photo stays on your phone." (SO/NB to follow) |
| `primer.dialog_hint` | "Your phone will ask you. Tap {ios_allow_word}." (SO/NB to follow); the token is a system string, never translated by us |
| `primer.camera_on` | "Camera is on." (SO/NB to follow) |
| `primer.cta` | "Scan a letter" (SO/NB to follow) |
| `primer.not_now` | "Not now" (SO/NB to follow); no longer shown (P195) |
| `primer.link.settings` | "Settings" (SO/NB to follow) |
| `primer.link.history` | "Saved letters" (SO/NB to follow); the screen is called History internally, see Open question F-4 |

---

### 2.4 Camera Denied

**Purpose.** Explain, without blame, that the camera is not available and
show the three steps to allow it, with a button that opens the right page
in iOS Settings.

**Entry.** iOS dialog → Don't Allow. Camera Primer → Scan a letter when
permission is already denied.
**Exit.** Open Settings → iOS Settings app (the app returns to Camera
Primer when the user comes back). Not now → Camera Primer.

**Content blocks, in reading order.**

1. **Large Sentence Heading.** `denied.sentence`: the camera cannot open yet
   and can be allowed in Settings.
2. **Line under it.** `denied.manual_heading`: open the Settings app
   yourself and find Brevhjelp (P194).
3. **Icon Row ×3, numbered.** Open Settings → Camera → turn on. Each row is
   symbol in the circle, then the step number, then one short label (P48).
   Step 1 carries `gearshape`, like the Settings app's icon (P196). The third
   row shows a toggle-shaped symbol, because the user will be looking for a
   switch on a screen in the phone language.
4. **Secondary Button.** Not now.

This is the form in use (R8). The form with a Primary Button "Open Settings"
(a deep link to the app's page) is built behind one constant and stays off
until the check on a phone has passed.

**Primary action.** None in the form in use. **Secondary.** Not now.

**State variants.**
- Manual (above), in use.
- Link form (not in use): Primary Button Open Settings and Not now. If the
  link fails to open, the manual form is shown. No dead button.
- The camera is allowed when the user comes back: the screen closes and
  Camera Primer shows "Camera is on."

**Guardrail mapping.** G5 in spirit: a blocked path always has a way out.
No letter data exists yet; nothing is sent or stored.

**Accessibility.** The three steps are one ordered list for VoiceOver
("Step 1 of 3, Open Settings"). The heading is read first. Buttons stack
and grow. The toggle glyph is decorative.

**RTL.** Step numbers at the leading edge, labels after them. The glyph
for "go to" (a chevron) mirrors; the camera glyph does not.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `denied.sentence` | "Brevhjelp can't open the camera yet. You can allow it in Settings." (SO/NB to follow) |
| `denied.step1` | "Open Settings" (SO/NB to follow) |
| `denied.step2` | "Tap Camera" (SO/NB to follow) |
| `denied.step3` | "Turn it on" (SO/NB to follow) |
| `denied.manual_heading` | "Open the Settings app yourself and find Brevhjelp." (SO/NB to follow) |
| `denied.cta` | "Open Settings" (SO/NB to follow) |
| `denied.not_now` | "Not now" (SO/NB to follow) |
| `denied.a11y.step` | "Step {n} of {total}" (SO/NB to follow), VoiceOver only |

---

### 2.5 Scanner (system UI) with Multi-page prompt

**Purpose.** Capture one or more pages of the letter with the system
document scanner and ask in words whether there are more pages. A page that
is blurry and has too little text is caught after reading (R7).

**Entry.** Camera Primer → Scan a letter (granted). iOS dialog → Allow.
Multi-page prompt → Add page / Take again. Text Review → No, scan again.
Error Unreadable → Try again. Result Low Confidence → Scan again.
**Exit.** The scanner returns its pages → Multi-page prompt. Cancel in the
scanner keeps the pages already taken and goes back to the prompt; when the
scan was to replace a page that could not be read, it goes back to Error
Unreadable; with no page at all it goes to Camera Primer (P74). Cancel on the
prompt ends the letter → Camera Primer (P109). Done → OCR → Text Review or
Error Unreadable. A scanner failure opens Error Unreadable (R15).

**Content blocks, in reading order.**

The Scanner itself is VisionKit's document camera: live edge outline,
auto-capture, its own shutter and Cancel. We do not restyle it and put
nothing over it. (The Blur Banner of the earlier draft is superseded, P5-1.)

**Multi-page prompt** (a sheet, after the scanner returns, not after each
capture):
1. **Sheet header.** Question in words: does the letter have more pages?
   With it one control, "Cancel", which ends the letter (P109).
2. **Count line.** "{n} page(s) so far."
3. **Thumbnail Strip.** Pages in capture order, each numbered with a
   **Page Marker** label ("Page 1", "Page 2"), each tappable to open
   Page actions (Take again / Remove).
4. **Instruction line.** Take the pages in order, front page first.
5. **Soft-cap line** (past six pages).
6. **Progress/Reassurance, inline.** "Reading the letter…", while OCR runs
   after Done. If OCR is quick it may never be seen.
7. **Primary Button.** Done.
8. **Secondary Button.** Add page.
9. **Secondary Button.** Take again (1 page) or Start over (2+ pages).

**Primary action.** Shutter / auto-capture (system). On the prompt: Done.
**Secondary.** Cancel (system). On the prompt: Cancel, Add page, Take again /
Start over, tap a thumbnail → Page actions.

**State variants.**
- Scanner, normal.
- Multi-page prompt as it comes: its three buttons take no tap for 1.1 s
  (P219); Cancel is never locked (P198).
- "Remove this page" pressed within 1 s after the page dialog opened removes
  nothing; after half a second the dialog opens again for the same page
  (P198). Removing the last page opens the scanner.
- Start over (2+ pages): all pages are dropped, the scanner's working
  folders are emptied, and the scanner opens.

- Multi-page prompt, 1 page: Take again as the second secondary.
- Multi-page prompt, 2+ pages: Start over as the second secondary; Page
  actions available on each thumbnail.
- Multi-page prompt, soft cap reached: soft-cap line visible; Add page
  still available (not a hard block).
- Multi-page prompt, reading: thumbnails and buttons disabled,
  Progress/Reassurance line visible, Cancel remains available.
- Backgrounded: Privacy Cover shown.

**Guardrail mapping.** G1: the photo is held in memory only, never written
to the Photos library; the prompt states nothing about sending because
nothing is sent here. G8: the capture step is the first stage of the
reusable core.

**Accessibility.** The system scanner carries its own VoiceOver support.
"Reading the letter…"
is announced, and after a page has been removed VoiceOver hears the page
count again (P196). The Thumbnail Strip is a horizontal row only while every
cell
fits the content width at the current text size; otherwise it is a
vertical list. It never scrolls sideways; each thumbnail's label is "Page 2 of
3, tap for options", never image-only. Page actions is a system action
sheet (Take again, Remove, Cancel) so it is fully accessible for free.
Buttons on the sheet stack and grow; the sheet grows to full height when
needed rather than clipping.

**RTL.** The system scanner mirrors itself. Thumbnails run in reading
direction from the leading edge, so capture order
follows the user's reading order in either direction.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `scanner.blur_banner` | "The photo is blurry. Hold still and try more light." (SO/NB to follow); not shown, the app has no blur banner |
| `multipage.question` | "Does the letter have more pages?" (SO/NB to follow) |
| `multipage.count` | "{n} page so far." / "{n} pages so far." (SO/NB to follow; Somali plural rule to be confirmed by founder) |
| `multipage.instruction` | "Take the pages in order, front page first." (SO/NB to follow) |
| `multipage.softcap` | "That is a lot of pages. Brevhjelp works best with the first pages, where the decision and dates usually are." (SO/NB to follow) |
| `multipage.done` | "Done" (SO/NB to follow) |
| `multipage.add` | "Add page" (SO/NB to follow) |
| `multipage.retake` | "Take again" (SO/NB to follow) |
| `multipage.start_over` | "Start over" (SO/NB to follow) |
| `pageactions.retake` | "Take again" (SO/NB to follow) |
| `pageactions.remove` | "Remove this page" (SO/NB to follow) |
| `pageactions.cancel` | "Cancel" (SO/NB to follow) |
| `page.marker` | "Page {n}" (SO/NB to follow); also used as "— Page {n} —" inside combined text |
| `page.a11y.thumb` | "Page {n} of {total}, tap for options" (SO/NB to follow), VoiceOver only |
| `ocr.reading` | "Reading the letter…" (SO/NB to follow) |

---

### 2.6 Text Review

**Purpose.** Read back the key fields found on device (sender, date, a
sentence with a date) and ask the user to confirm the scan is right before
anything else happens.

**Entry.** Multi-page prompt → Done, OCR found text.
**Exit.** Yes, this is right → Redaction Preview. No, scan again → Scanner
(all pages discarded). Back (button, swipe, scrub) → Multi-page prompt with
all pages kept; only the recognised text is dropped (P82). Letter text pill →
Full text viewer.

**Content blocks, in reading order.**

1. **Status line.** One quiet sentence: nothing has been sent yet. This is
   the first screen after capture where the user might wonder. It is left
   out once "Send" has been tapped for this letter, also after Stop or a
   failure (P73).
2. **Original Text Panel, collapsed (pill).** "Letter text" opens the Full
   text viewer: each page's recognised text beside that page's photo, with
   Page Markers.
3. **Large Sentence Heading.** Did we read this right?
4. **Card: read-back.** Three labelled rows, label above value:
   - From: sender as recognised from the letterhead text ("NAV").
   - Letter date: "12 December 2026" (matched on device from the printed
     line "Dato: 12.12.2026").
   - Sentence with a date: "Klagefristen er 6 uker fra datoen på dette brevet." shown
     as a **Source Quote Block** (it is a verbatim letter sentence, so it
     uses the quote treatment from the start). It is one sentence of the
     letter's body, never the letterhead or the date line: first one with
     "frist" or a labelled time limit or appointment, then one with "innen"
     (P121 to P126).
   A field the on-device matcher is unsure about carries a **Confidence
   Badge** in its amber "Check this" state. A field not found says "Not
   found" in plain text, not amber: absence is not an error.
5. **Primary Button.** Yes, this is right.
6. **Secondary Button.** No, scan again.

**Primary action.** Yes, this is right. **Secondary.** No, scan again;
Letter text.

**State variants.**
- All three fields found.
- One or more fields "Check this" (amber Confidence Badge).
- One or more fields "Not found" (plain). The screen still shows; the user
  can still continue. Only if OCR found almost nothing do we go to Error
  Unreadable instead.
- Multi-page: the Full text viewer shows one page at a time with a page
  switcher (P108); the read-back card draws from all pages.
- Full text viewer, live session: header "Letter text, page {n} of {total}",
  the text panel first, the photo of that page second. When the letter was
  cut to fit the limit, only the pages that were sent are shown and counted
  (P108), except on Text Review.
- Full text viewer, saved copy (opened from History via Result): text
  only. No photo exists (history never stores it), `fulltext.photo_a11y`
  is not used, the heading is unchanged. The live-session photos are
  released from memory on Done, as navigation rule 3 says.
- Backgrounded: Privacy Cover shown (see section 2 preamble).

**Guardrail mapping.** G4: the original recognised text is one tap away
and shown page by page beside its photo. G1: the status line states that
nothing has left the phone; this screen runs on device only. The deadline
sentence shown here comes from on-device pattern matching, not from the
AI, and the screen does not call it a deadline, only "a sentence with a
date", because no date has been verified yet.

**Accessibility.** VoiceOver order: status line, heading, the three rows
(each label and value grouped as one element: "From: NAV"), then the pill,
then the buttons. The Source Quote Block carries the Norwegian language
attribute so VoiceOver switches voice. The Confidence Badge is read as
part of its row: "Letter date: 12 December 2026. Check this." The Full
text viewer puts the recognised text first and the photo second in
VoiceOver order; the photo is labelled "Photo of page 2" and is otherwise
not described (we must not invent a description of a private letter). At
accessibility sizes the pill becomes a full-width row.

**RTL.** Labels and values align leading. The Source Quote Block is a
bidi-isolated LTR block even inside an RTL UI, because the letter text is
Norwegian. Dates render in the UI language's own format and direction. In
the Full text viewer, text and photo stack vertically (text first) at all
sizes rather than sitting side by side, so there is nothing to mirror.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `review.status` | "Nothing has been sent yet." (SO/NB to follow) |
| `review.heading` | "Did we read this right?" (SO/NB to follow) |
| `review.label.sender` | "From" (SO/NB to follow) |
| `review.label.date` | "Letter date" (SO/NB to follow) |
| `review.label.date_sentence` | "A sentence with a date" (SO/NB to follow) |
| `review.not_found` | "Not found" (SO/NB to follow) |
| `badge.check_this` | "Check this" (SO/NB to follow); shared Confidence Badge label |
| `original.pill` | "Letter text" (SO/NB to follow); shared with Result |
| `review.yes` | "Yes, this is right" (SO/NB to follow) |
| `review.no` | "No, scan again" (SO/NB to follow) |
| `fulltext.heading` | "Letter text, page {n} of {total}" (SO/NB to follow) |
| `fulltext.photo_a11y` | "Photo of page {n}" (SO/NB to follow), VoiceOver only |
| `fulltext.close` | "Close" (SO/NB to follow) |

---

### 2.7 Redaction Preview

**Purpose.** Show exactly the text that will leave the phone, with every
removed ID number marked, and make the user's tap the one and only trigger
for the network call.

**Entry.** Text Review → Yes, this is right (redaction has run on device).
**Exit.** Send for explanation → Processing. Back → Text Review.

**Content blocks, in reading order.**

1. **Large Sentence Heading.** This is what will be sent.
2. **Count line with icon.** "We removed 1 ID number." or "We found no ID
   number in this letter." The icon is the same in both cases (a shield or
   document-with-check family, Phase 5); the sentence carries the meaning.
3. **Secondary Button: Jump to the Send button.** Full width, directly
   under the count line at every text size, with the `arrow.down.to.line`
   symbol. For a user who has already read the text; it scrolls to the
   primary button and moves VoiceOver focus onto it. It sits this high so
   that at AX5 it is still on the first screen (Phase 6 a11y review, major
   1: placed after the boundary rows it landed on the second screen).
4. **Boundary lines ×2.** Two short Icon Rows that make the split explicit
   without a two-column table: "Stays on your phone: the photo." and "Is
   sent: the text below." At every text size these are two stacked rows,
   never columns. See section 4.2.
5. **Reminder line, both variants** (`redact.reminder_none`, slot id kept
   for continuity). "Names, addresses and amounts are still in the text.
   Read it before you send." Shown in the found variant as well as the
   none-found variant (Phase 6 privacy review F6-7): Hodan reads the chip,
   not the Norwegian, and the chip alone could suggest everything personal
   was removed. Placed before the letter text so it is read before the
   text, not after ten screens of it.
6. **Original Text Panel, expanded.** The full recognised text, all pages,
   Page Markers between pages, with each removed number replaced by a
   **Redaction Chip** inline ("ID number removed"). The panel is the body
   of the screen, not hidden behind a pill, because the point of this
   screen is to read it.
7. **Reserved line, both variants** (`redact.sensitive_note`). Directly
   above the primary button. Empty until the founder and lawyer answer
   DPIA legal question 3 (whether an explicit-consent sentence for
   special-category content is required here). No copy is written for it
   now; Phase 5 must leave room for one or two sentences in both variants.
8. **Primary Button.** Send for explanation. Pinned at the end of the
   content, after the text, so the user has scrolled past what is being
   sent. A duplicate is not shown at the top.
9. **Secondary Button.** Back.

Fixed order, both variants: heading → count line → Jump to Send → boundary
rows → reminder → cut-letter line → letter panel → Send → Back. Send and Back
are part of the page, not pinned.

The **cut-letter line** is the soft-cap sentence `multipage.softcap`, shown
only when the letter was too long and the end of it is left out (P23).
The reserved line (item 7) is not drawn: there is no copy for it (P38).

**Primary action.** Send for explanation. **Secondary.** Back.

**State variants.**
- Found: count line with the number; chips highlighted in the text. A number
  printed around a heading leaves two chips and counts as two (P106).
- None found: count line in the none-found form; no chips. Otherwise
  identical, including the reminder line, which both variants carry. The
  user still confirms.
- Long text: the panel scrolls with the page; the primary button is at
  the end. The "Jump to the Send button" Secondary Button under the count
  line lets a user who has already read skip the scroll and moves
  VoiceOver focus to Send (a11y review, Phase 5: a Secondary Button, not a
  quiet link, so it meets the 44 pt target at every size).
- Backgrounded: Privacy Cover shown (see section 2 preamble).

**Guardrail mapping.** G1: redaction has already happened on device; the
chips are the proof the user can see; the boundary lines state that the
photo stays. G2: the button text says what the text is used for
("explanation"), nothing else. G4: the full recognised text is shown. This
is the only screen from which a send is started; the one other send in
the app, Try again on Processing's Error Card, re-sends the identical
payload built here (see 2.8).

**Accessibility.** VoiceOver order follows the visual order: heading, count
line, Jump to the Send button, boundary rows, reminder line, then the text
panel, then the reserved line and the buttons. The text
panel is read **one element per paragraph** (Page Markers are their own
elements), so a long letter is navigable paragraph by paragraph rather
than word by word or as one block. Each Redaction Chip is **not** its own
element: it is an attributed range inside its Norwegian paragraph, with
the UI-language attribute on that range, so VoiceOver reads "…Norwegian
text… ID number removed …Norwegian text…" in one pass with the right voice
switch (a11y review, Phase 5). Chips are identifiable without colour: they
have a distinct shape and a text label. At accessibility sizes the chip
wraps as a whole onto its own line rather than splitting. Jump to the
Send button scrolls and moves focus to the primary button.

**RTL.** The Original Text Panel is bidi-isolated LTR (Norwegian). The
Redaction Chip inside it is LTR with the panel, but its label is in the UI
language; Phase 5 must check that a Somali-labelled chip inside Norwegian
text reads cleanly (and later an Arabic-labelled chip, which will be an RTL
island inside an LTR island). Boundary rows mirror; icons leading.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `redact.heading` | "This is what will be sent." (SO/NB to follow) |
| `redact.count.some` | "We removed {n} ID number." / "We removed {n} ID numbers." (SO/NB to follow; plural rule to be confirmed) |
| `redact.count.none` | "We found no ID number in this letter." (SO/NB to follow) |
| `redact.stays` | "Stays on your phone: the photo." (SO/NB to follow) |
| `redact.sent` | "Is sent: the text below." (SO/NB to follow) |
| `redact.chip` | "ID number removed" (SO/NB to follow); shared Redaction Chip label |
| `redact.reminder_none` | "Names, addresses and amounts are still in the text. Read it before you send." (SO/NB to follow); shown in both variants since the Phase 6 privacy review (F6-7); slot id kept |
| `redact.sensitive_note` | (empty, reserved; both variants) — pending DPIA legal question 3; no copy to be written until answered |
| `redact.jump` | "Jump to the Send button" (SO/NB to follow); Secondary Button with `arrow.down.to.line`, moves VoiceOver focus to Send |
| `redact.cta` | "Send for explanation" (SO/NB to follow) |
| `redact.back` | "Back" (SO/NB to follow) |

---

### 2.8 Processing

**Purpose.** Hold the user calmly during the one network call, confirm
what was sent and what was not, and offer a way to stop.

**Entry.** Redaction Preview → Send for explanation.
**Exit.** Response → Result or Result Low Confidence. Stop → Redaction
Preview. Error → stays on Processing in its error state; Back to the letter
→ Redaction Preview; Try again → re-sends. There is no
swipe back. If the system takes the screen away, the send is stopped (P93).

**Content blocks, in reading order.**

1. **Progress/Reassurance.** An indeterminate, slow, calm progress
   indicator (not a spinner that looks like a stall). Beneath it one
   status line: first the neutral `processing.sending` ("Sending…") while
   the request is being set up and until the client reports that bytes
   have been sent; then, and only then, the reassurance line replaces it:
   sent without your ID number / no ID number was found, with a paper-plane
   symbol beside it (Phase 6 privacy review F6-2, DPIA R-26: the reassurance
   must never precede transmission). "Sent" means that the system reported
   the whole body handed over (R14). The line keeps the room of the longest
   sentence from the start, so Stop never moves (P111).
2. **Secondary Button.** "Stop and go back", at least 56 pt tall, directly
   under the status line. The label says where the user ends up (Redaction
   Preview). There is no primary button: the system is working and the
   user's job is to wait. This is the one screen in the app with zero
   primary actions, deliberately. It sits above the wait line so that it
   is on the first screen at every text size and nothing that arrives late
   can push it down (Phase 6 a11y review, major 2).
3. **Wait line (after about four seconds).** `processing.wait`, "This
   usually takes under a minute.", Body in the secondary text colour,
   beneath the Stop button.
4. **Error Card** (after a failed send). Replaces blocks 1 to 3. Heading:
   `processing.error.server_title`. Body: that nothing was saved. Then one
   line beneath, "Try again sends the same text again.",
   then two stacked buttons. The Try again primary carries the
   `paperplane` symbol because it sends (design-system 5.1); never the
   confirm checkmark. Below AX1 text sizes it is a card; at AX1 and above
   it presents as a full-height sheet with page scrolling and the buttons
   at the end (see state variants).

Fixed order while sending: bar → status line (sending, then reassurance) →
Stop and go back → wait line.

**Primary action.** None while sending (deliberate). In the error state:
Try again. **Secondary.** Stop and go back (sending); Back to the letter
(error).

**State variants.**
- Sending, before transmission: progress plus the neutral "Sending…" line;
  Stop visible.
- Sending, after bytes sent: the reassurance line replaces "Sending…".
- Sending, slow (after ~4 s): the wait line appears beneath Stop; Stop
  does not move.
- Any failed send, offline too: one Error Card with the service sentence
  ("We couldn't reach the service. Nothing was saved."). The app never says
  that the letter stayed on the phone. (The separate offline card is
  superseded: V-G showed the app cannot know it.) Primary Try again;
  secondary Back to the letter → Redaction Preview.
- The card keeps the retry note (`processing.error.retry_note`,
  "Try again sends the same text again.") visible beneath the sentence.
- AX1+ sheet (a11y review, Phase 5): at accessibility text sizes (AX1 and
  above) the Error Card presents as a full-height sheet rather than a
  floating card. The whole sheet scrolls as a page, the sentence and retry
  note come first, the two stacked buttons are at the end, and VoiceOver
  focus lands on the heading when the sheet appears. Below AX1 the card
  stands in the page. Content and button order are
  identical in both. Swiping the sheet away is Back to the letter.
- Retry rules (privacy-review addendum S3, binding for Phase 4): Try again
  re-sends the in-memory payload built when the user tapped Send for
  explanation, byte for byte. It never re-runs OCR or redaction and never
  rebuilds the request from the pages. It exists only on this Error Card;
  once the user taps Back to the letter, the normal path applies. There is
  no automatic or background retry; every send is a user tap.
  "Try again" belongs to the failure it stands on and sends once (P179). The
  card's buttons take no tap for 0.6 s. If the app
  process was terminated in between, the payload is gone and the user
  starts again from the Scanner; nothing is persisted.
- Stopped: immediate return to Redaction Preview; VoiceOver announcement
  "Stopped. Nothing was saved." No visible toast needed; the user is back
  on the screen they know.
- Backgrounded: Privacy Cover shown over the progress or error view (see
  section 2 preamble). The request itself continues or fails on its own;
  the cover only hides the screen.

**Guardrail mapping.** G1 and G2: the reassurance line, shown only after
transmission began, confirms what left the device (text without ID
numbers) and the error states confirm nothing
was saved. The only
payload is the redacted text and the page count (`docs/ai-pipeline.md`
3.1 and 3.2): no UI language, no device identifier, no photo, no
timestamp, no cookies. The request headers are pinned to fixed values
(`Accept-Language: *`, `User-Agent: Brevhjelp/1`) so the device locale and
OS never travel either. Try again re-sends the same serialised bytes.

**Accessibility.** The "Sending…" line is announced on arrival; the
reassurance line is announced when it replaces it. When the wait line
(`processing.wait`, "This usually takes under a minute.") appears beneath
Stop it is announced politely, so it does not interrupt whatever VoiceOver
is reading. The progress indicator is labelled "Explaining the letter". With
Reduce
Motion it still moves, very slowly and evenly, because a still bar looks
stuck (P71). VoiceOver's two-finger scrub means Stop, or Back to the letter
on the error.
"Stop and go back" is at least 56 pt tall and is the only focusable
control while sending, so a VoiceOver swipe cannot miss it. The Error Card
is announced when it appears and focus moves to its heading; at AX1+ it is
a full-height sheet (state variants above). The screen blocks swipe-back
so the user cannot leave without knowing the request was cancelled.

**RTL.** The progress indicator is symmetrical. Text aligns leading. If
Phase 5 chooses a linear indeterminate bar, its motion follows reading
direction.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `processing.sending` | "Sending…" (SO/NB to follow); neutral status line shown until bytes are sent (new, Phase 6 privacy review F6-2) |
| `processing.reassure.some` | "Sent without your ID number." (SO/NB to follow); only after transmission began |
| `processing.reassure.none` | "Sent. No ID number was found in this letter." (SO/NB to follow); only after transmission began |
| `processing.wait` | "This usually takes under a minute." (SO/NB to follow); beneath the Stop button |
| `processing.stop` | "Stop and go back" (SO/NB to follow); 56 pt Secondary Button |
| `processing.a11y.progress` | "Explaining the letter" (SO/NB to follow), VoiceOver only |
| `processing.a11y.stopped` | "Stopped. Nothing was saved." (SO/NB to follow), VoiceOver only |
| `processing.error.offline_title` | not shown: the offline card is superseded. "No internet connection." (SO/NB to follow); Error Card heading (split from the former `processing.error.offline`, Phase 6 a11y review; no wording change, only the cut) |
| `processing.error.offline_body` | not shown (as above). "Your letter has not left your phone. Try again when you are connected." (SO/NB to follow); Error Card body |
| `processing.error.server_title` | "We couldn't reach the service." (SO/NB to follow); Error Card heading (split from the former `processing.error.server`) |
| `processing.error.server_body` | "Nothing was saved." (SO/NB to follow); Error Card body |
| `processing.error.retry_note` | "Try again sends the same text again." (SO/NB to follow) |
| `processing.error.retry` | "Try again" (SO/NB to follow) |
| `processing.error.back` | "Back to the letter" (SO/NB to follow) |

---

### 2.9 Result

**Purpose.** Give one calm explanation of the letter in the user's
language, with the letter's own sentence beside every claim that matters,
the sender's phone number, an official link, the full original text, and a
permanent AI disclosure.

**Entry.** Processing → confidence high or medium, deadline guard passed.
History → tap a row (saved copy).
**Exit.** Done → Camera Primer (from a saved copy: History, P92). Letter
text pill → Full text viewer. Call →
Phone app. Official link → Safari / in-app browser. Keep this letter →
History explanation sheet (history off). Delete this → confirm → History
(saved copy).

**Content blocks, in reading order.**

1. **AI Disclosure Line.** Body size, always visible at the very top, not
   dismissible, not a toast. "Made by AI. It can be wrong. Check it against
   the letter text below." Tapping it opens the AI explanation sheet.
2. **Saved line** (saved copy only). "Saved on 20 December 2026."
3. **Original Text Panel, collapsed (pill).** "Letter text", at the top of
   the scroll content. It opens the Full text viewer (P206).
4. **Language Switcher.** Soomaali | Norsk | English. Changes only the
   summary (`summary_so` / `summary_nb_easy` / `summary_en`) and the text
   of each "What the letter says" item (`text_so` / `text_nb_easy` /
   `text_en`, all three arriving in the one response). Does not change the
   UI, the letter text or any quote, including each item's own
   `source_quote`. Local; no network.
5. **Sender and type line.** "From NAV. This is a decision (vedtak)." The
   Norwegian letter-type word stays in parentheses in every language
   because it is the word printed on the paper the user is holding. When
   `sender` or `letter_type` is in `uncertain_fields`, or either is not
   proven by its sentence of the letter, the single line is replaced by two
   read-back rows in the Text Review style, label above value ("From: NAV" /
   "Type: a decision (vedtak)"), each with its own Confidence Badge where
   unsure. A sender is named only when a sentence of the letter names it
   (P158); otherwise the "From" row stays, with "Not found"
   (`review.not_found`), live and saved (P186), and the name stands nowhere:
   not in the Contact Block, not in a banner, and there is no website (P143,
   P149).
6. **Card: the explanation.** Visibly labelled as the AI explanation in the
   card header. Body is `summary_so` / `summary_nb_easy` / `summary_en`
   according to the switcher. Short paragraphs, 24 pt apart (P207).
7. **Deadline Banner.** At accessibility sizes it stands before the
   explanation card (P191). It has its own visual treatment, distinct from the
   explanation card. Label "Deadline", then the date in large type ("23
   January 2027"), then directly beneath, with no gap for anything else, a
   **Source Quote Block**: "From the letter:" and the exact sentence
   "Klagefristen er 6 uker fra datoen på dette brevet." The Deadline Banner
   and its Source Quote Block are one component; the quote cannot be
   removed or collapsed. When `deadline_basis` is `relative_anchored` (the
   running example: the sentence names its own start, the letter's date),
   the Source Quote Block carries a second quoted line beneath the first,
   labelled "The letter's date:", with `letter_date_source_quote`
   ("Dato: 12.12.2026"), so the user can see both sentences the date was
   computed from. When `deadline_basis` is `absolute`, only the deadline
   sentence is quoted. If `deadline` is null: the banner's not-found state,
   one neutral sentence, no date, no quote. The Deadline Banner is never
   marked uncertain and never carries a Confidence Badge: a deadline is
   either verified (quote found verbatim, basis computable) or "not found".
   State note, `relative_unanchored`: the letter states a period but not
   its start ("6 uker fra du mottok vedtaket"); `deadline` is null while
   `deadline_source_quote` exists. Current decision (`docs/ai-pipeline.md`
   section 8, row 3): the client treats this as "not found" and, for
   vedtak / varsel / krav / innkalling, shows Result Low Confidence
   variant B; the quoted sentence is not surfaced in the banner. A date-less
   banner state that shows the sentence is pending founder question F-9.
8. **Card: what the letter says.** An item without its sentence is not
   shown. Label, then `what_to_do[]` (at most six
   items) as a vertical list, one row per item, each phrased as a
   restatement of the letter in the switcher's language ("The letter says
   you can complain within 6 weeks from the date on the letter."). Each
   item arrives with its own
   verbatim `source_quote`; it is shown directly beneath the item as a
   compact Source Quote Block, so every claim on this card traces to a
   letter sentence the user can find on the paper (P6). Items with
   `uncertain: true` carry a Confidence Badge "Check this". Never a
   recommendation. Presentation of the per-item quotes at default text
   size is Phase 5 question P5-9.
9. **Contact Block.** Label "Contact NAV", then a large call button "Call
   12 34 56 78", then directly beneath a **Source Quote Block** with the
   letter sentence the number came from ("Har du spørsmål, kan du ringe
   oss på 12 34 56 78."). If no number was found, the block shows the
   not-found sentence and no
   button. The same holds for a number that cannot be dialled or is printed
   with dots (P63), and for one that stands behind a label such as "faks" or
   "KID" (P160). With no proven sender the block has no heading. No e-mail
   address is shown (R11).
10. **Official Link Row.** One row: "Open nav.no", with a one-line note
    that it opens in the browser and the letter is not sent. Allowlisted
    domain only; if the link was dropped by the allowlist guard
    (also when the proven name is none of the names of that domain, P159),
    the sender is not proven, or the sender is a bank or debt collector
    (Assumption A2), the row is absent, not disabled.
11. **Understanding Prompt** (at most once a week, skippable). "Did this
    help you understand the letter?" with three equal buttons Yes / Partly
    / No and a quiet Not now. After an answer one line "Thank you." stands
    in its place. Cadence is governed by a single last-asked date stored on
    device; there is no per-letter record of whether or how the user
    answered, only the three running counts. Founder Q20 (2026-12-20): yes,
    in the MVP Result. Not on a saved copy.
12. **Nothing-is-saved line.** `settings.history.off_line`, right above
    Done, only while history is off and the letter is not saved (P192).
13. **Primary Button.** Done.
14. **Secondary Button.** Keep this letter (not saved) or Delete this
    (saved, live or from the list).
15. **Original Text Panel, expanded.** Heading "Letter text, as we read
    it", the full recognised text, Page Markers between pages, Redaction
    Chips where ID numbers were removed. It is open and it is the last block
    of the page (P206), so Done and Keep do not stand after many screens of
    Norwegian.

This order (contact and link; the question; the line; Done; Keep or Delete;
the letter text) holds at every text size, for the eye and for VoiceOver,
live and saved (P206, superseding the panel before the question).

**Primary action.** Done. **Secondary.** Letter text; language switch;
Call; Open link; Keep this letter / Delete this; understanding prompt.

**State variants.**
- High confidence, deadline found (above).
- High confidence, no deadline: Deadline Banner in not-found state.
- Medium confidence: identical layout. The amber Confidence Badge "Check
  this" appears on each row named in the response's `uncertain_fields`
  array (`sender` and `letter_type` → the sender-and-type line splits into
  two read-back rows, each carrying its own badge where flagged;
  `letter_date` → the letter date where shown; `contact` → the call
  button's row) and on each what-the-letter-says
  item whose own `uncertain` flag is true. The deadline is not a member of
  `uncertain_fields` and the Deadline Banner is never amber here: if the
  deadline passed the verbatim guard and has a computable basis it is
  shown as found; if it did not, the user is on Result Low Confidence
  variant B instead.
- No contact found: Contact Block not-found sentence, no call button; the
  Official Link Row is then placed directly under it so the second route
  is adjacent.
- No link (dropped or bank/debt collector): Official Link Row absent.
- First result ever: AI explanation sheet presented on arrival, before
  the user reads. Once per install.
- History off, fresh result: the nothing-is-saved line, Done, Keep this
  letter. Keep → History explanation sheet.
- History on, fresh result: saved on arrival; Delete this. If saving failed,
  Keep this letter is offered again. Delete this → confirm → the letter ends
  and the list is shown, without it (P95).
- Saved copy (from History): Back; Saved line at top; no question; Delete
  this; Done returns to History, not Camera Primer.
- After an answer to the question, Done and the button under it take no tap
  for 0.6 s, because the page moves (P197).
- When the AI explanation sheet or the History sheet goes, the result takes
  no tap for 0.6 s: a finger reaches the page while the sheet still slides
  away.
- Language switched: only blocks 6 and 8 change; the switcher shows the
  current language; the choice does not persist to the next result.
- Saved copy, Full text viewer: text only, no photo (see 2.6).
- Backgrounded: Privacy Cover shown, in every variant above (see section 2
  preamble).

**Guardrail mapping.** G3: Deadline Banner and Source Quote Block are one
component; a date is never rendered without the quote beneath it, and the
client only renders a date when the quote matched the recognised text
verbatim. G4: Original Text Panel twice, pill at the top and full at the
bottom. G5: Contact Block carries the phone number from the letter with
its source sentence. G6: Official Link Row renders only allowlisted
domains and is absent otherwise. G7: AI Disclosure Line at the top in the
UI language, body size, plus the first-time sheet including "not legal
advice". G1: saved copy stores result JSON and redacted text only, never
the photo; Delete this is always present when something is stored.

**Accessibility.** VoiceOver order follows the visual order and the AI
Disclosure Line is the first element read. Groupings: the Deadline Banner
and its Source Quote Block are one accessibility element, "Deadline, 23
January 2027. From the letter: Klagefristen er 6 uker fra datoen på dette brevet.
The letter's date: Dato: 12.12.2026." with each quote portion
tagged Norwegian; each what-the-letter-says item and its quote are one
element with the badge read last; the Contact Block's call button and its
quote are one group with the button
as the actionable child. The Deadline Banner is a heading (P193). The
Language Switcher is three segments at default sizes and becomes one row that
opens a sheet at accessibility sizes, or when a segment has no room (P72,
design-system 6.12). The Original Text Panel pill is a button with an "expands"
hint. The call button is at least 56 pt tall. The explanation card is
plain text, not a single giant element: VoiceOver reads it paragraph by
paragraph. Dynamic Type: the date in the Deadline Banner is written out in
the app's language
("Janaayo 23, 2027", R12), scales with the largest text style and wraps at
its spaces. A date with a year, in the banner or in a quote, is not split when one line
can hold it: it begins on a new line. A wider one breaks before the year, or
also between day and month when those two have no room (P190,
design-system 3.5). Nothing truncates. The understanding prompt's three buttons stack
vertically at
accessibility sizes.

**RTL.** The whole screen mirrors with the UI language. Inside it, every
Source Quote Block and the Original Text Panel are bidi-isolated LTR
(Norwegian as printed). The Norwegian type word in parentheses on the
sender line is an inline LTR run. Dates and phone numbers are rendered as
isolated runs so digit order is never reversed. The Language Switcher
segments run in reading order from the leading edge. The Official Link
Row's "opens outside" glyph mirrors; the phone glyph does not.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `result.disclosure` | "Made by AI. It can be wrong. Compare it with the letter text below." (SO/NB to follow) |
| `result.saved_on` | "Saved on {date}" (SO/NB to follow) |
| `original.pill` | "Letter text" (SO/NB to follow); shared |
| `result.lang.so` / `.nb` / `.en` | "Soomaali" / "Norsk" / "English" (endonyms, fixed) |
| `result.sender_type` | "From {sender}. This is {letter_type_label}." (SO/NB to follow) |
| `result.label.type` | "Type" (SO/NB to follow); label of the second read-back row |
| `review.not_found` | "Not found" (SO/NB to follow); shared, the "From" row without a proven sender (P186) |
| `settings.history.off_line` | shared with Settings; above Done while the letter is not saved (P192) |
| `type.vedtak` | "a decision (vedtak)" (SO/NB to follow) |
| `type.varsel` | "a notice (varsel)" (SO/NB to follow) |
| `type.krav` | "a request for payment (krav)" (SO/NB to follow) |
| `type.informasjon` | "information (informasjon)" (SO/NB to follow) |
| `type.innkalling` | "an invitation to a meeting or appointment (innkalling)" (SO/NB to follow) |
| `type.annet` | "a letter; we are not sure of the type" (SO/NB to follow) |
| `result.summary_label` | "Explanation, made by AI" (SO/NB to follow) |
| `result.number_removed` | "[number removed]" (SO/NB to follow); inline placeholder the proxy may substitute for a long digit run inside a summary or a what-the-letter-says text (`docs/ai-pipeline.md` P10 step f2, confidence reason `digits_blanked`). Renders as plain inline text in the surrounding paragraph, not as a Redaction Chip, because it marks a proxy-side blanking of the AI's output, not an on-device redaction of the letter |
| `deadline.label` | "Deadline" (SO/NB to follow) |
| `deadline.anchor_label` | "The letter's date:" (SO/NB to follow); second quote line, `relative_anchored` only |
| `quote.from_letter` | "From the letter:" (SO/NB to follow); shared Source Quote Block label |
| `deadline.none` | "We did not find a deadline in this letter. Check the letter." (SO/NB to follow) |
| `result.asks.label` | "What the letter says" (SO/NB to follow) |
| `result.asks.none` | "We found no request in this letter." (SO/NB to follow) |
| `badge.check_this` | "Check this" (SO/NB to follow); shared |
| `contact.label` | "Contact {sender}" (SO/NB to follow) |
| `contact.call` | "Call {number}" (SO/NB to follow) |
| `contact.none` | "We did not find a phone number in this letter. It is usually printed at the top of the letter." (SO/NB to follow) |
| `link.row` | "Open {domain}" (SO/NB to follow) |
| `link.note` | "Opens in the browser. Your letter is not sent." (SO/NB to follow) |
| `original.heading` | "Letter text, as we read it" (SO/NB to follow) |
| `redact.chip` | "ID number removed" (SO/NB to follow); shared |
| `page.marker` | "Page {n}" (SO/NB to follow); shared |
| `feedback.question` | "Did this help you understand the letter?" (SO/NB to follow) |
| `feedback.yes` / `.partly` / `.no` | "Yes" / "Partly" / "No" (SO/NB to follow) |
| `feedback.skip` | "Not now" (SO/NB to follow) |
| `result.done` | "Done" (SO/NB to follow) |
| `result.keep` | "Keep this letter" (SO/NB to follow) |
| `result.delete` | "Delete this" (SO/NB to follow) |
| `confirm.delete_one.title` | "Delete this letter?" (SO/NB to follow) |
| `confirm.delete` | "Delete" (SO/NB to follow) |
| `confirm.cancel` | "Cancel" (SO/NB to follow) |
| `aisheet.heading` | "About the explanation" (SO/NB to follow) |
| `aisheet.row1` | "The explanation is made by a computer program (AI), not by a person." (SO/NB to follow) |
| `aisheet.row2` | "It can misread the letter or get something wrong." (SO/NB to follow) |
| `aisheet.row3` | "It is not legal advice. The letter itself and the sender decide what the letter means." (SO/NB to follow) |
| `aisheet.row4` | "Compare the explanation with the letter text. You can open it at any time." (SO/NB to follow) |
| `aisheet.cta` | "I understand" (SO/NB to follow) |

---

### 2.10 Result Low Confidence

**Purpose.** Say plainly that the app is not sure, show only what was
understood, and make the sender's phone number the main thing on the
screen.

**Entry.** Processing → `confidence` low or `needs_human_help` true
(variant A). Processing → deadline missing or failed the verbatim guard
while `letter_type` is vedtak, varsel, krav or innkalling (variant B).
History → tap a row tagged "Not sure".
**Exit.** Call → Phone app. Open link → browser. Scan again → Scanner.
Done → Camera Primer. No contact found → Sender picker sheet.

**Content blocks, in reading order (variant A, whole letter).**

1. **AI Disclosure Line.** Identical to Result.
2. **Saved line** (only while the letter is saved, P148).
3. **Original Text Panel, collapsed (pill).** Letter text.
4. **Large Sentence Heading.** We're not sure what this letter means. At
   accessibility sizes it stands before the pill (P191).
5. **Subline.** Contact {sender} to be sure. (If the sender is not proven:
   "Contact the sender to be sure.")
6. **Card: what we did understand.** Minimal and factual: "From NAV." and
   the letter date if found. Without a proven sender the "From" row stays
   with "Not found" (P186). No summary, no letter type, no deadline.
7. **Contact Block, primary form.** The call button is the filled button of
   the screen: "Call 12 34 56 78", with its Source Quote Block beneath.
8. **Official Link Row.** Allowlisted domain of a proven sender, if any.
9. **Nothing-is-saved line**, as 2.9 item 12 (P192), above the whole button
   group.
10. **Buttons.** Scan again, Done; Delete this when the letter is saved.
11. **Original Text Panel, expanded**, last (P206).

**Content blocks, in reading order (variant B, partial).**

1. **AI Disclosure Line.**
2. **Saved line** (only while saved).
3. **Original Text Panel, collapsed (pill).**
4. **Language Switcher** (summary exists in this variant).
5. **Large Sentence Heading.** We understood who sent this, but not the
   deadline. At accessibility sizes it stands before the pill (P191).
6. **Sender and type line.** As on Result.
7. **Card: the explanation.** As on Result.
8. **Deadline Banner, uncertain state.** At accessibility sizes it stands
   before the explanation card (P220). Amber. Label "Deadline", then one
   sentence: we could not find a deadline sentence; letters like this
   often have one; check the letter or ask {sender}. No date. No guessed
   date, ever. No Source Quote Block, because there is no verified,
   computable quote; the banner says so in words. This state is reached
   for every reason `deadline` is null on a date-bearing type
   (`docs/ai-pipeline.md` section 8, row 3): no sentence found, quote not
   verified, conflicting dates, or `deadline_basis = relative_unanchored`.
   In the unanchored case a quoted period sentence does exist in the
   response; under the current decision it is not shown in this banner
   (the user still has it in the Original Text Panel). Whether a date-less
   banner should show it is founder question F-9.
9. **Contact Block, primary form.** Call {number} with Source Quote Block.
10. **Official Link Row.**
11. **Card: what the letter says.** As on Result.
12. **Nothing-is-saved line** (P192).
13. **Buttons.** Done; Delete this when the letter is saved.
14. **Original Text Panel, expanded**, last (P206).

B is shown only when the sender is proven; otherwise the user gets A (R10,
P18). A not-sure result has no Understanding Prompt and no Keep this letter.

**Primary action.** Call {number}. If no number was found: the Official
Link Row becomes the primary ("Open {domain}"). If neither exists: the
sender picker is offered and Done is the only button; see variant below.
**Secondary.** Scan again (A only, not on a saved copy); Open link; Done;
Delete this; Letter text. When Done is the filled button it stands first in
the button group.

**State variants.**
- A: whole-letter low confidence (above). Reached also when the answer is
  invalid (it can still be saved, R17), and when a date or a length in the
  AI's text is not in the letter (P123, P200).
- A, no contact and no website: the contact and link are replaced by the
  line "The phone number is usually printed at the top of the letter." and a
  Secondary Button "Who sent the letter?" that opens the Sender picker sheet
  (section 2.11). Done is then the filled button (P143).
- B: partial result (above).
- B, no contact: same substitution as A.
- Saved, live or from History: Saved line under the disclosure and Delete
  this (P148). No Scan again on a copy from History (P174). The row in
  History is tagged "Not sure"; Done and Back return to History.
- Backgrounded: Privacy Cover shown, in both variants (see section 2
  preamble).

**Guardrail mapping.** G5: this is the safe fallback made into a screen;
the phone number and link come from the letter (or, with Q18, from the
allowlist, never from the AI's imagination). G3: variant B shows no date
at all when the quote guard failed, and says "could not find" rather than
"there is none". G4: Original Text Panel twice. G6: link only if
allowlisted. G7: AI Disclosure Line first. G1: saved only if history is
on, as a low-confidence record.

**Accessibility.** VoiceOver reads another order than the eye sees (P130):
the heading right after the disclosure and the Saved line, and the call
button before the letter pill.
- A: disclosure, Saved line, heading, subline, what we could read, call
  button with its quote, link, letter pill, the line, buttons, letter text.
- B: disclosure, Saved line, heading, language switcher, sender line,
  explanation, amber banner, call button with its quote, link, letter pill,
  what the letter says, the line, buttons, letter text. The uncertain
  Deadline Banner
is one element, read as "Deadline: we could not find a deadline
sentence…", and is distinguishable without colour by its icon and text,
not only by amber. Everything else as Result.

**RTL.** As Result. The heading wraps leading-aligned.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `low.heading.a` | "We're not sure what this letter means." (SO/NB to follow) |
| `low.subline.a` | "Contact {sender} to be sure." (SO/NB to follow) |
| `low.subline.a_unknown` | "Contact the sender to be sure." (SO/NB to follow) |
| `low.understood_label` | "What we could read" (SO/NB to follow) |
| `low.from` | "From {sender}." (SO/NB to follow) |
| `low.date` | "Letter date: {date}" (SO/NB to follow) |
| `low.heading.b` | "We understood who sent this, but not the deadline." (SO/NB to follow) |
| `deadline.uncertain` | "We could not find a deadline sentence. Letters like this often have one. Check the letter or ask {sender}." (SO/NB to follow) |
| `contact.call` | "Call {number}" (SO/NB to follow); shared |
| `low.no_contact` | "The phone number is usually printed at the top of the letter." (SO/NB to follow) |
| `low.pick_sender` | "Who sent the letter?" (SO/NB to follow) |
| `low.scan_again` | "Scan again" (SO/NB to follow) |
| `result.done` | "Done" (SO/NB to follow); shared |
| `badge.not_sure` | "Not sure" (SO/NB to follow); Confidence Badge tag, also used in History |

---

### 2.11 Error Unreadable

**Purpose.** Tell the user, without blame, that the photo could not be
read, give three physical fixes and a one-tap retry, and offer a quieter
way to the sender's contact details when a better photo is not possible.

**Entry.** Multi-page prompt → Done → one photo that cannot be read is
enough (P78): too little text in the whole letter, or a page that is blurry
and has too little text (R7). A blank back page does not count. Also a
scanner failure (R15).
**Exit.** Try again → Scanner for the pages that must be taken again, or the
page prompt when there are none. I can't take a better photo → Sender picker
sheet. Close (also swiping the sheet away) → Camera Primer, and the letter is
dropped. The readable pages are kept and the new photos replace the others in
order.

**Content blocks, in reading order.**

The card stands on a dark background; the camera is closed.

1. **Error Card header.** Icon plus the blame-free heading. When the letter
   has more than one page, one line "Page n" for each page that could not be
   read (P79).
2. **Icon Row ×3.** More light; hold still until the outline locks; whole
   page in the picture. The second failure adds a fourth row: ask someone to
   hold the letter flat.
3. **Primary Button.** Try again.
4. **Secondary Button.** I can't take a better photo.
5. **Quiet Link.** Close.

**Sender picker sheet (owned here; also used by Result Low Confidence).**

1. **Sheet header.** Who sent the letter? Hint: look at the logo at the
   top of the letter.
2. **Option Row ×7.** NAV, Skatteetaten, UDI, Helfo, My kommune, A bank or
   debt collector, I don't know. Names as printed on letters. The list is
   from the shipped allowlist, never from the AI.
3. **Contact card** (after a pick, replaces the list within the sheet):
   - Sender name as the sheet's heading.
   - **Official Link Row**, as the filled button: "Open {domain}".
   - There is no phone number, no Call button and no provenance line: the
     list has no checked numbers yet (R5, founder question Q18).
   - For "My kommune", "A bank or debt collector" and "I don't know": the
     fallback sentence instead of the link. "My kommune" gets no contact
     card in MVP because there is no single kommune number and asking which
     kommune would create location data (privacy-review addendum S4).
4. **Secondary Button.** Back to the list. **Quiet Link.** Close.

**Primary action.** Try again. On the contact card: Open {domain}.
**Secondary.** I can't take a better photo; Close; on the card, Back.

The card's buttons take no tap for 0.6 s when it comes, as a card and as a
sheet (P198). A second press while the picker opens does nothing. In the
picker, the list and the sender's page take no tap for 0.6 s each time one
takes the other's place (P196); Close is not locked.

**State variants.**
- First failure: three rows.
- Second failure in the same letter: four rows.
- AX1+ sheet (a11y review, Phase 5): at accessibility text sizes (AX1 and
  above), and wherever the whole card
  with its margin does not fit, the Error Card presents as a full-height
  sheet instead of a floating card (P76). The sheet scrolls as a page: heading,
  the three or four rows, then Try again, I can't take a better photo and
  Close at the end. VoiceOver focus lands on the heading. Content and order
  are identical in both.
- Sender picker: list state; contact-card state (NAV, Skatteetaten, UDI,
  Helfo; link only); fallback state (My kommune / bank or debt collector /
  don't
  know).
- If the founder answers no to Q18: the secondary button is replaced by
  the single sentence "The phone number is usually printed at the top of
  the letter." and there is no sheet.

**Guardrail mapping.** G5: every error offers a way out that is a phone
number or official link, never only "try again". G6: the contact card's
link is from the allowlist. G1: no letter data has left the device; the
unreadable OCR output is discarded. The provenance line keeps the user
from believing the number was read from their letter. The picked sender
is held only while the sheet is open; it is not stored and not sent, and
no counter records which sender was picked.

**Accessibility.** The Error Card is announced when it appears over the
camera; focus moves to its heading, in both the floating-card and the
full-height-sheet presentation. What is behind it is hidden from VoiceOver.
The three or four rows are an ordered list. "Until the
outline locks" is written so that it does not depend on seeing a colour
(the system scanner's outline colour is not ours to set; Phase 5 and
accessibility-reviewer to check the wording against what VisionKit
actually does). The sender picker rows are at least 56 pt and the sheet
grows to full height at large text sizes.

**RTL.** Icon rows mirror; the "locks" glyph is symmetrical. Option rows
align leading; any disclosure chevron mirrors.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `unread.heading` | "We couldn't read this photo." (SO/NB to follow) |
| `unread.tip1` | "Use more light. Near a window or a lamp." (SO/NB to follow) |
| `unread.tip2` | "Hold the phone still until the outline locks onto the page." (SO/NB to follow) |
| `unread.tip3` | "Keep the whole page in the picture." (SO/NB to follow) |
| `unread.tip4` | "You can also ask someone to hold the letter flat while you take the photo." (SO/NB to follow) |
| `unread.retry` | "Try again" (SO/NB to follow) |
| `unread.cant` | "I can't take a better photo" (SO/NB to follow) |
| `unread.close` | "Close" (SO/NB to follow) |
| `picker.heading` | "Who sent the letter?" (SO/NB to follow) |
| `picker.hint` | "Look at the logo at the top of the letter." (SO/NB to follow) |
| `picker.nav` / `.skatt` / `.udi` / `.helfo` | "NAV" / "Skatteetaten" / "UDI" / "Helfo" (proper names, fixed) |
| `picker.kommune` | "My kommune" (SO/NB to follow) |
| `picker.bank` | "A bank or debt collector" (SO/NB to follow) |
| `picker.unknown` | "I don't know" (SO/NB to follow) |
| `picker.provenance` (not shown until there are numbers, R5) | "This number and link come from Brevhjelp's list of official senders, not from your letter." (SO/NB to follow) |
| `picker.fallback` | "The phone number is usually printed at the top of the letter. You can also ask someone you trust to read it with you." (SO/NB to follow) |
| `picker.back` | "Back to the list" (SO/NB to follow) |
| `contact.call` | "Call {number}" (SO/NB to follow); shared |
| `link.row` | "Open {domain}" (SO/NB to follow); shared |

---

### 2.12 History

**Purpose.** List saved results, with as little content as possible per
row, so the user can reopen an earlier explanation; only exists when
history is on.

**Entry.** Camera Primer → Saved letters (history on). Result → Delete this
(saved copy) → confirm.
**Exit.** Tap a row → Result or Result Low Confidence (saved copy). The
letter is read first; one that cannot be read asks "Delete this letter?" on
the list (P118). Delete all → confirm → empty state. Back → Camera Primer.

**Content blocks, in reading order.**

1. **Title.** Saved letters.
2. **Storage line.** One quiet sentence: saved on this phone only.
3. **Card list.** One Card per saved result, newest first: sender, letter
   type label, letter date, "Saved {date}", and a Confidence Badge "Not
   sure" tag for low-confidence results. Sender, type and letter date stand
   only when a sentence of the letter proves them (P157; the type too), so a row can lack any of them. A sender or type the AI
   marked unsure stands without a mark (P166, P167). No summary text, so a
   glance over the shoulder shows little.
4. **Secondary Button.** Delete all (end of list).
5. **Empty State** (replaces 3 and 4 when there is nothing saved): icon,
   one sentence, no button (the way to add a letter is the start screen).

**Primary action.** Tap a row. **Secondary.** Delete all; Back.

**State variants.**
- List with items.
- Empty (history on, nothing saved yet).
- Confirm (system alert): Delete all saved letters? Delete all / Cancel. A
  red button pressed within 1 s after the alert opened deletes nothing; the
  question is asked again (P189, for every delete question).
- After a failed deletion the letters that are left stay in the list (there
  are no words for it yet).
- History off: the screen is unreachable; the Camera Primer link is
  hidden. (Settings explains.)
- Backgrounded: Privacy Cover shown (see section 2 preamble).

**Guardrail mapping.** G1: device-only, opt-in, deletable one by one or all
at once; rows show no letter content beyond sender, type and dates. The
storage line restates the promise.

**Accessibility.** Each row is one element, read in visual order: "NAV,
Not sure, a decision, letter date 12 December 2026, saved 20 December
2026". The "Not sure" badge sits beside the sender and is read there, so
the warning lands next to the thing it qualifies (Phase 6 a11y review);
"badge read last" applies to single-value rows only. Rows
are at least 56 pt and grow. Delete all is a destructive action and the
confirm is a system alert.
After a deletion VoiceOver is moved to the empty sentence or told that the
screen changed. Empty State text wraps.

**RTL.** Row content aligns leading; the disclosure chevron mirrors; the
"Not sure" tag sits at the trailing edge at default sizes and drops under
the title at accessibility sizes.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `history.title` | "Saved letters" (SO/NB to follow) |
| `history.storage_line` | "Saved on this phone only. We cannot see them." (SO/NB to follow) |
| `history.row.saved` | "Saved {date}" (SO/NB to follow) |
| `history.row.letter_date` | "Letter date {date}" (SO/NB to follow) |
| `badge.not_sure` | "Not sure" (SO/NB to follow); shared |
| `history.delete_all` | "Delete all" (SO/NB to follow) |
| `history.empty` | "No saved letters yet. The next letter you scan will appear here." (SO/NB to follow) |
| `confirm.delete_all.title` | "Delete all saved letters?" (SO/NB to follow) |
| `confirm.delete_all.cta` | "Delete all" (SO/NB to follow) |
| `confirm.cancel` | "Cancel" (SO/NB to follow); shared |

---

### 2.13 Settings

**Purpose.** Hold everything that is not the scan loop: language, history,
delete all data, support, privacy policy, information about the AI, and
who makes the app.

**Entry.** Camera Primer → Settings.
**Exit.** Language → Language Select. History (off) → History explanation
sheet. Support the app → Support screen. Privacy policy / About → in-app
pages. Delete all data → confirm → Language Select (fresh start, in Somali).
Back →
Camera Primer.

**Content blocks, in reading order.**

1. **Title.** Settings, in the top bar. The rows stand in four groups:
   Language and History; Delete all data; Support; the three pages.
2. **Settings Row: Language.** Label, current endonym as value, chevron.
3. **Settings Row: History** (labelled "Saved letters"). Label, value Off /
   On. When off: chevron,
   tappable, opens the History explanation sheet. When on: the row itself
   is **not tappable** (there is nothing to open); beneath its explanatory
   line sits a full-width destructive **Secondary Button** "Turn off and
   delete saved letters" with the `trash` symbol, which opens the Turn off
   history confirm. The button says what will happen, so the user is not
   surprised by the confirm sheet (a11y review, Phase 5). One explanatory
   line beneath the row in either state.
4. **Settings Row: Delete all data.** Destructive style, visible even when
   history is off. One line beneath: what it deletes.
5. **Settings Row: Support the app.** Cut candidate (feature 22). One line
   beneath: the money pays for the computer service that explains letters,
   so the app stays free. (Never "reading letters", which could be heard
   as people reading the user's letters.)
6. **Settings Row: Privacy policy.**
7. **Settings Row: About the AI explanation.** Opens the same content as
   the AI explanation sheet.
8. **Settings Row: About Brevhjelp.** Under the row one line:
   `privacy.not_office` (P176). The page says the same and the version. Who
   makes it is added when the maker is named (R13; needed before release).

The pages Support, Privacy policy, About the AI explanation and About have
their title in the top bar (P188); from AX1 the large heading stands in the
page too. The title of "About the AI explanation" is the sheet's heading,
`aisheet.heading`. Until the legal text exists, the Privacy policy shows
the Privacy Promise lines (R13).

**Sheets owned here.**

- **History explanation sheet** (also opened from Result → Keep this
  letter; its buttons take no tap for 1.1 s, P165, P173): four Icon Rows
  (stays on this phone only and we cannot see
  them; we save the explanation and the redacted text, never the photo;
  delete one or all at any time; not included in the phone's backup, so a
  new phone starts empty), Primary Button Turn on history, Secondary
  Button Not now.
- **Turn off history confirm.** Saved letters will be deleted. Delete and
  turn off / Cancel.
- **Delete everything confirm.** Names what is deleted (saved letters,
  settings, language choice, usage counts) and, in one line beneath, what
  the app cannot delete because it never held it: the user's own
  screenshots, call history and browser history. Delete / Cancel. On Delete
  the app returns to Language Select as freshly installed. If the
  app is closed in the middle, the deletion goes on at the next start (P180,
  P183). While it runs, the screen takes nothing and has no way back.
  Implementation scope: DPIA R-20.
- **Support the app** (sub-screen): today a heading, the support line and
  "No thanks", with no payment control (R13). Whether to hide it until
  people can pay is a Gate 10 question. When payment comes: one plain-priced
  supporter tier or a few one-time amounts as equal Option Rows, nothing
  pre-selected; "No thanks" the same size as the pay button; payment method
  pending founder Q14.

**Primary action.** The list itself (row tap). No primary button.
**Secondary.** Each row; Back.

**State variants.**
- History off (default): History row value Off, explanatory line in the
  off form; Camera Primer shows no Saved letters link.
- History on: value On, row not tappable, explanatory line in the on form,
  destructive Secondary Button "Turn off and delete saved letters" beneath
  it. If turning off fails, saving stops at once but the row stays On while
  letters are left (P117).
- Support screen present / absent (cut candidate).

**Guardrail mapping.** G1: history off by default, turning off deletes,
Delete all data always present; the About row states who makes the app
and that it is not a public office (serves Risk 7 and G7's honesty). P10:
supporter entry lives here and nowhere in the scan loop. The History
explanation sheet's promises ("this phone only", "not included in your
phone's backup") depend on DPIA R-6, R-11 and R-12 being implemented:
saved letters excluded from backup, stored with Data Protection Complete,
not indexed by the system, and never offered to the share sheet. If any
of those is dropped in Phase 4, `hsheet.row1` and `hsheet.row4` must be
reworded before Phase 6.

**Accessibility.** Standard grouped list; each row with its explanatory
line is one element with the value read last ("History, Off. Nothing is
saved…"). Destructive rows are identified in words, not only in colour.
Confirm dialogs are system alerts. From AX3 the arrow stands after a row's
explanation (P196). After history is turned on or off, VoiceOver is moved to
the row.

**RTL.** Labels leading, values and chevrons trailing; chevrons mirror.

**Copy slots.**

| Slot | English placeholder |
|---|---|
| `settings.title` | "Settings" (SO/NB to follow) |
| `settings.language` | "Language" (SO/NB to follow) |
| `settings.history` | "History" (SO/NB to follow) |
| `settings.history.off` / `.on` | "Off" / "On" (SO/NB to follow) |
| `settings.history.off_line` | "Nothing is saved. Each letter is forgotten when you close it." (SO/NB to follow) |
| `settings.history.on_line` | "Saved letters stay on this phone only. We cannot see them." (SO/NB to follow) |
| `settings.history.turn_off_button` | "Turn off and delete saved letters" (SO/NB to follow); full-width destructive Secondary Button with `trash`, shown only when history is on |
| `settings.history.turn_off` | retired; replaced by `settings.history.turn_off_button` after the Phase 5 accessibility review. Do not translate. |
| `confirm.turn_off.title` | "Turn off history? Saved letters will be deleted." (SO/NB to follow) |
| `confirm.turn_off.cta` | "Delete and turn off" (SO/NB to follow) |
| `hsheet.heading` | "Keep letters on this phone?" (SO/NB to follow) |
| `hsheet.row1` | "Saved letters stay on this phone only. We cannot see them." (SO/NB to follow) |
| `hsheet.row2` | "We save the explanation and the letter text with ID numbers removed. We never save the photo." (SO/NB to follow) |
| `hsheet.row3` | "You can delete one letter or all of them at any time." (SO/NB to follow) |
| `hsheet.row4` | "Saved letters are not included in your phone's backup. A new phone starts with no saved letters." (SO/NB to follow) |
| `hsheet.cta` | "Turn on history" (SO/NB to follow) |
| `hsheet.not_now` | "Not now" (SO/NB to follow) |
| `settings.delete_all` | "Delete all data" (SO/NB to follow) |
| `settings.delete_all_line` | "Deletes saved letters, settings, your language choice and usage counts. The app starts fresh." (SO/NB to follow) |
| `confirm.delete_everything.title` | "Delete everything? Saved letters, settings, your language choice and usage counts will be deleted." (SO/NB to follow) |
| `confirm.delete_everything.note` | "Your own screenshots, your call history and your browser history are not affected." (SO/NB to follow) |
| `confirm.delete` | "Delete" (SO/NB to follow); shared |
| `settings.support` | "Support the app" (SO/NB to follow) |
| `settings.support_line` | "Your support pays for the computer service that explains letters, so the app stays free for everyone." (SO/NB to follow) |
| `support.no_thanks` | "No thanks" (SO/NB to follow) |
| `settings.privacy` | "Privacy policy" (SO/NB to follow) |
| `settings.ai_info` | "About the AI explanation" (SO/NB to follow) |
| `settings.about` | "About Brevhjelp" (SO/NB to follow) |
| `about.body` | not shown until the maker is named (R13). "Brevhjelp is made by [founder / company to confirm]. It is not connected to NAV, Skatteetaten, UDI, Helfo or any public office." (SO/NB to follow) |
| `about.version` | "Version {version}" (SO/NB to follow) |

---

## 3. Component inventory

Seeds `design/design-system.md` (Phase 5). The behaviour column is the
single requirement Phase 5 must not lose.

| Component | Used on | Most important behaviour requirement |
|---|---|---|
| Primary Button | Every screen except Processing (sending), Settings, History | Exactly one per screen. Full width, stacked above secondaries, at least 56 pt tall, text wraps and the button grows; never truncates. |
| Secondary Button | Camera Primer, Camera Denied, Multi-page prompt, Text Review, Redaction Preview (incl. Jump to the Send button), Processing (Stop and go back, 56 pt), Result, Result Low Confidence, Error Unreadable, History, Settings (destructive "Turn off and delete saved letters"), sheets | Always stacked below the primary, never side by side; visibly quieter but still at least 44 pt and full width; a destructive variant is identified by the `trash` symbol and its label, not colour alone. |
| Quiet Link | Camera Primer, Privacy Promise, Result, Error Unreadable | Text plus icon, Body size, 44 pt hit area; never the only route to a required action and never used for a destructive action. |
| Large Sentence Heading | Language Select, Privacy Promise, Camera Primer, Camera Denied, Text Review, Redaction Preview, Result Low Confidence | One sentence; wraps to any number of lines; multilingual form renders once per language with per-line language attribute. |
| Icon Row | Privacy Promise, Camera Denied, Redaction Preview, Error Unreadable, History explanation sheet, AI explanation sheet | Icon always paired with text; icon at the leading edge, moves above the text at accessibility sizes; one accessibility element. |
| Option Row | Language Select, Sender picker, Language Switcher (large text), Support screen | Radio-style selection with a trailing mark and a second non-colour indicator; at least 56 pt; VoiceOver "selected, n of total". |
| Card | Text Review, Result, Result Low Confidence, History | A visible boundary that separates what the app says from what the letter says; the explanation card is labelled "made by AI" in its header. |
| Deadline Banner | Result, Result Low Confidence (B) | States: found (date large, Source Quote Block directly beneath, inseparable; a second quoted line with the letter date when `deadline_basis = relative_anchored`), not-found (neutral sentence), uncertain (amber, no date, says "could not find"; also used for `relative_unanchored` pending F-9). Never renders a date without a verbatim quote and a computable basis; never carries a Confidence Badge. |
| Source Quote Block | Text Review, Result, Result Low Confidence | Verbatim letter sentence, visibly quoted, labelled "From the letter:", bidi-isolated LTR with Norwegian language attribute; never collapsible. |
| Confidence Badge | Text Review, Result (medium), History ("Not sure") | Amber "Check this" or neutral "Not sure" tag; distinguishable by icon and text, not colour alone; read as part of its row (last on single-value rows, in visual order on History rows); under Increase Contrast gains a 1 pt edge. |
| AI Disclosure Line | Result, Result Low Confidence | First element on the screen, body size, not dismissible, tappable to the AI explanation sheet; in the UI language. |
| Language Switcher | Result, Result Low Confidence (B) | Segmented at default sizes, stacks to Option Rows at accessibility sizes; changes only summary and what-the-letter-says; never persists past the result. |
| Redaction Chip | Redaction Preview, Result, Full text viewer | Inline in the letter text, labelled in the UI language; for VoiceOver it is an attributed range with the UI-language attribute inside its Norwegian paragraph (one element per paragraph), not its own element; wraps as a whole; identifiable by shape plus text. |
| Original Text Panel | Text Review (pill + viewer), Redaction Preview (expanded), Result and Low Confidence (pill + expanded, expanded last) | Two forms: collapsed pill ("Letter text") and expanded panel; content is the recognised text with Page Markers and Redaction Chips, bidi-isolated LTR; always within one tap on every result screen. |
| Page Marker | Multi-page prompt, Full text viewer, Redaction Preview, Result | "Page n" label between pages and on thumbnails; the same string everywhere so the user can match screen to paper. |
| Contact Block | Result, Result Low Confidence, Sender picker contact card | Large call button with the number in the label; Source Quote Block beneath when the number came from the letter, provenance line when it came from the allowlist; not-found sentence when absent. |
| Official Link Row | Result, Result Low Confidence, Sender picker contact card | Renders only allowlisted domains; absent (not disabled) otherwise; shows the domain and states that the letter is not sent. |
| Progress/Reassurance | Processing, Multi-page prompt (reading) | Calm indeterminate indicator with a one-sentence reassurance that names what was and was not sent; respects Reduce Motion; announced on appearance. |
| Error Card | Processing (failed send), Error Unreadable | Blame-free sentence, two stacked actions where the second is a different way out; announced on appearance; focus moves to its heading. Floating card below AX1; at AX1+ a full-height sheet with page scrolling and the buttons at the end, same content and order. |
| Blur Banner (not built) | — | Overlay that never covers the shutter; announced on appearance with the full sentence at every size (the AX3+ short slot is visual only); disappears on a sharp capture. |
| Thumbnail Strip | Multi-page prompt | Numbered with Page Markers; horizontal only while all cells fit the content width, otherwise a vertical list; never scrolls sideways; each thumbnail a labelled button. |
| Empty State | History | Icon plus one sentence; no button where the action lives elsewhere. |
| Settings Row | Settings | Label leading, value and chevron trailing; explanatory line beneath; destructive rows identified in words. |
| Understanding Prompt | Result | Three equal buttons plus a quiet skip; at most weekly, governed by one last-asked date, never a per-letter record; stacks at accessibility sizes; stores three counts only. |
| Privacy Cover | Every screen and sheet; not under the system's camera question | Neutral full-screen view with the app name only, shown the moment the app resigns active (app switcher, incoming call, Control Centre) and removed on return, so the system's app-switcher snapshot never contains letter text or an explanation. No animation, no content behind it. |
| Confirm Sheet | Result, History, Settings | System alert, opened half a second after the last tap; a red press within 1 s asks again (P182, P189); destructive verb in the button label; Cancel always present. |

---

## 4. Design-from-scratch list

`research/summary.md` reports no Mobbin precedent for these. Each needs
deliberate design and testing with Somali-speaking users.

### 4.1 Redaction preview

Treat it as a reading screen, not a confirmation dialog. The full
recognised text is the body of the screen, and each removed number is
replaced inline by a Redaction Chip that says in the user's language what
was removed. The count line at the top gives the summary for people who
will not read the whole text, and the Send button sits after the text so
the path to sending passes the text itself. The none-found case gets the
same screen with an honest count line and a reminder that names and
amounts remain, so the user learns that redaction is narrow and that the
preview is worth reading. Test with Hodan: does the chip read as "something
was hidden for me" rather than "something is broken"?

### 4.2 "What stays / what is sent" split

Not a two-column table: at large text sizes columns collapse and this
audience reads one line at a time. Instead two stacked Icon Rows in fixed
order, "Stays on your phone: the photo" then "Is sent: the text below",
placed on the Redaction Preview directly above the text they refer to. The
same two sentences, in the same order, appear on Privacy Promise (rows 1
to 3) and in Processing's reassurance line, so the split is learned by
repetition rather than by a diagram.

### 4.3 Deadline with the source sentence attached

One component, the Deadline Banner, that cannot be rendered without its
Source Quote Block. The date is the largest text on the result after the
heading, but the quote is directly beneath in the letter's own Norwegian,
visibly quoted and labelled "From the letter:", so the user can find the
same sentence on the paper. When the date was computed from a period plus
the letter's own date (`deadline_basis = relative_anchored`), both
sentences are quoted, the deadline sentence first and the letter-date
line beneath it, so the arithmetic is visible rather than trusted. The
banner has three honest states today: found, not found, could not find.
Schema 1.0 adds a case the three states do not express: a period stated
without its start (`relative_unanchored`), which today falls into "could
not find" on Low Confidence B. Whether that deserves a fourth, date-less
state ("The letter gives a time limit: …") is founder question F-9. There
is no "approximately", no relative time ("in 5 weeks") in MVP (F-6), and
no amber on a found deadline, because a date that passed the verbatim
guard and has a computable basis is either shown fully or not at all.

### 4.4 Partial result and low confidence attached to a delivered explanation

Two screens that share the Result shell so nothing looks broken. Variant A
removes everything the app is unsure about and keeps only what it could
read, with a large plain heading and the phone number as the biggest
control. Variant B keeps the explanation but replaces the Deadline Banner
with its amber "could not find" state and promotes the call button to
primary. The language is always "we could not", never "there is no" and
never "you did". Test whether users read variant B as "incomplete but
useful" rather than as a failure, and whether the amber banner draws the
eye before the explanation card does.

### 4.5 Phone number as the primary fallback action

On Result Low Confidence and on the sender contact card, the Primary
Button is a call button with the number in its label, at least 56 pt tall,
with the sentence it came from directly beneath it. Tapping it hands off to
the system call confirmation, so the user sees the number twice before the
call connects. Where the number comes from the allowlist rather than the
letter, a provenance line says so in plain words. Phone-first matters for
Hodan, who makes calls confidently and reads with difficulty.

### 4.6 Multi-page prompt in words

A sheet after every capture with a question in words, a count, numbered
thumbnails, and Done as the primary because one page is the common case.
The choice is never only a thumbnail or a system "+" icon. The instruction
"front page first" replaces drag-to-reorder. Page actions use a system
action sheet so Take again and Remove are accessible without custom work.
The soft cap is a sentence, not a block. See Open question P5-1 on whether
the system scanner allows the prompt after each capture or only once at
the end; both layouts are covered by this spec. (Answered: once, after the scanner returns.)

### 4.7 Multilingual first-launch heading

The heading on Language Select is rendered three times, once per language,
each line in its own language and tagged with its language code, with
Somali first and a neutral icon above. There is no "master" line that a
Somali speaker must read in Norwegian. The rows beneath use endonyms and
no flags. When Arabic is added, its heading line and its row render RTL
inside an otherwise LTR first-launch screen, which is why every row is
bidi-isolated now.

### 4.8 Camera-denied recovery

Camera Primer names the exact iOS word in advance (when the phone is in
Norwegian or English), inside a small chip so it can be recognised on the
system dialog. If the user still declines, Camera Denied gives three numbered
icon rows to follow in the Settings app (the deep link waits for a phone
check, R8), and on return the Primer confirms "Camera is on." No path
dead-ends: Not now always returns to the start screen, which remains useful
(Settings, Saved letters).

### 4.9 Any screen at accessibility text sizes

Mobbin showed none. Every spec above says what stacks, what grows and what
hides: illustrations hide first, side-by-side elements stack, segmented
controls become rows, thumbnails become a list, text never truncates.
Phase 6 must produce each mockup at the default size and at the largest
accessibility size, and the accessibility-reviewer should treat the
Language Switcher, the Thumbnail Strip and the Blur Banner as the three
to check first.

---

## 5. Open questions

### For the founder

- **F-1.** The sender picker (Error Unreadable and Result Low Confidence
  without a contact) depends on Q18. If no, both screens reduce to a
  sentence. Both layouts are specified above.
- **F-2.** Screen 2.9 keeps the Norwegian letter-type word in parentheses
  in every language ("a decision (vedtak)"). Is that helpful to a Somali
  reader, or noise?
- **F-3.** Resolved by the privacy review (addendum S6): the privacy
  policy is bundled in-app text in all three languages, so a Somali
  version must exist at launch. Remaining question for the founder: who
  drafts the Somali policy text before you review it (ties to Q12)?
- **F-4.** The user-facing label for History is proposed as "Saved
  letters" rather than "History". Keep the internal screen name, change
  the label?
- **F-5.** Resolved 2026-12-20: the Understanding Prompt (Q20) stays as
  block 12 on Result in the MVP.
- **F-6.** Should the Deadline Banner show how far away the date is ("in 5
  weeks") in addition to the date? It helps understanding but is a
  computed claim the letter does not make. Proposed: not in MVP.
- **F-7.** Should "About Brevhjelp" state in the first sentence that the
  app is not from NAV or any public office? Proposed yes, to address
  Risk 7 and App Store review. The privacy reviewer supports this and
  also suggests the same one-liner in the Privacy Promise footer, the
  screen every user sees (addendum S13).
- **F-8.** Somali plural rules for "{n} page(s)" and "{n} ID number(s)":
  how should these slots be structured for Somali before Phase 6?
- **F-9.** Relative deadline without an anchor (`docs/ai-pipeline.md`
  open question 3). The most common NAV phrasing, "klagefristen er 6 uker
  fra du mottok vedtaket", states a period but no date the app can
  compute. Schema 1.0 records the sentence (`deadline_basis =
  relative_unanchored`, `deadline` null). Today the client shows Result Low
  Confidence B ("We understood who sent this, but not the deadline") and
  the sentence is not surfaced in the banner. Alternative: a fourth,
  date-less Deadline Banner state that quotes the sentence under a label
  such as "The letter gives a time limit:" with no date and no amber,
  keeping the user on the normal Result. This touches 2.9 block 7, 2.10
  variant B, 4.3 and the Deadline Banner component. Which do you want? If
  the fourth state, the label is a new copy slot for Somali review.

### For Phase 5 (design system)

- **P5-1.** (Answered: no overlay, no blur banner; the prompt comes once.) VisionKit's document camera is a self-contained view
  controller with its own multi-page handling and a "Save" action. It may
  not permit our Blur Banner or a per-capture Multi-page prompt as
  overlays. ios-architect to confirm in Phase 4. If not, the Multi-page
  prompt appears once after the scanner returns ("We have 2 pages. Is that
  the whole letter?") and the blur check runs on the returned pages with
  Error Unreadable as the only feedback. The specs above work either way;
  Phase 5 should design both.
- **P5-2.** The Deadline Banner's three states need a visual language that
  distinguishes found / not found / could not find without relying on
  amber alone. Define the icon set.
- **P5-3.** The Redaction Chip inside Norwegian text, labelled in Somali
  today and Arabic later: define the bidi-isolation and the wrap rule.
- **P5-4.** The Language Switcher's breakpoint from segmented control to
  stacked Option Rows, and whether to skip the segmented form entirely.
- **P5-5.** Processing has zero primary actions by design. Confirm the
  design system allows a screen with only a secondary control.
- **P5-6.** Official links: open in Safari (leaves the app) or in an
  in-app browser view with a Done button (keeps the user anchored)? The
  flows say Safari; this document leans in-app. Privacy position
  (privacy-review addendum S7): either Safari or `SFSafariViewController`
  is acceptable, because both are out of process and the app cannot read
  the page or the user's actions there; **never `WKWebView`**, which would
  let the app observe the official site and would make `link.note` ("Your
  letter is not sent") incomplete. Decide the remaining choice with
  ios-architect.
- **P5-7.** "Until the outline locks onto the page": check against the
  actual VisionKit behaviour and pick a wording that does not depend on
  colour.
- **P5-8.** (Answered for now by R12: dates are written out in all three languages.) Date format per language (12 December 2026 / 12. desember
  2026 / Somali form) and digit handling for RTL later. Now urgent after
  the Phase 6 a11y review (blocker): the numeric Somali date has no safe
  wrap point at AX5; a spelled Somali month form (design-system D-5, a11y
  Q-B2) would remove the issue. Until then: no break inside a digit group,
  wrap only at a dot.
- **P5-9.** Per-item source quotes on "What the letter says": every item
  now carries a verbatim Norwegian sentence. Up to six items each with a
  quote is a lot of Norwegian on a Somali screen. Options: always visible
  compact quote; quote revealed by a "From the letter" disclosure per item
  (must still be one tap and announced to VoiceOver); or visible for
  uncertain items only. The deadline's quote is never collapsible
  whichever option is chosen.

---

## Notes for other agents

Nothing in `docs/` is edited by this document.

- **product-planner:** two small divergences from `docs/user-flows.md`,
  both for the user's orientation rather than new behaviour. (1) (The
  separate no-connection state is superseded, see 2.8.)
  Processing's error state stays on the Processing screen as an Error Card
  with Try again (primary) and Back to
  the letter (secondary) instead of returning automatically to Redaction
  Preview, because automatic navigation loses VoiceOver users. Try again
  re-sends the identical redacted payload the user already confirmed.
  (2) Camera Primer's History link is labelled "Saved letters" (F-4). If
  either is unwelcome, say so and this file will follow the flows.
- **privacy-reviewer:** addendum findings S1 to S12 are applied in this
  revision (S13 needed no change). Slots touched: `privacy.row3`,
  `hsheet.row4` (new), `history.storage_line`, `settings.history.on_line`,
  `processing.error.server`, `processing.error.retry_note` (new),
  `settings.delete_all_line`, `confirm.delete_everything.title`,
  `confirm.delete_everything.note` (new), `settings.support_line`,
  `redact.sensitive_note` (new, reserved and empty). New component:
  Privacy Cover. `privacy.row3` carries the "[verify against provider DPA,
  Phase 4]" marker until the provider is chosen.
- **ios-architect:** P5-1 above is the one question that changes screen
  structure. Also: deep link to the app's own Settings page (Camera
  Denied), tel: hand-off behaviour (Contact Block), Safari or
  `SFSafariViewController` only for official links (P5-6, never
  `WKWebView`), the Privacy Cover on resign-active (DPIA R-14), backup
  exclusion and Data Protection Complete for saved letters (DPIA R-6, R-11,
  R-12), the Processing retry rules in 2.8 (same in-memory bytes, never
  automatic), and a bundled three-language privacy policy page with no
  web view.
- **ai-pipeline-designer:** aligned with `docs/ai-pipeline.md` Schema 1.0
  (sections 3.1, 4 and 8). The Result screen renders `what_to_do[]` items
  as `{text_so, text_nb_easy, text_en, source_quote, uncertain}`: the
  Language Switcher picks the text, the `source_quote` is shown beneath
  each item, and `uncertain: true` adds the "Check this" badge. The
  medium-confidence badges for sender, letter type, letter date and
  contact come from the `uncertain_fields` array; the deadline is never in
  that array and is either verified (with `deadline_basis` absolute or
  relative_anchored) or "not found". `relative_anchored` deadlines show
  both `deadline_source_quote` and `letter_date_source_quote`.
  `relative_unanchored` routes to Low Confidence B until F-9 is answered.
  The payload is redacted text and page count only, headers pinned.
  Letter-type labels, the deadline label and "From the letter:" are the
  client's own strings, not the model's.
- **accessibility-reviewer:** the three elements flagged in the flows
  (Language Switcher, Thumbnail Strip, Blur Banner) each have a stacking
  rule above. Also check: the Deadline Banner plus quote as one VoiceOver
  element, the Redaction Chip language attribute, and Processing with Stop
  as the only focusable control.
- **somali-language-reviewer:** no Somali is written here. The copy slot
  tables in section 2 are the complete list of strings that will need
  Somali in Phase 6, including plural slots (F-8), the endonym spelling
  "Soomaali", `deadline.anchor_label`, and `result.number_removed` (the
  "[number removed]" placeholder that may appear inline inside a Somali
  summary; its Somali form must read naturally mid-sentence).
