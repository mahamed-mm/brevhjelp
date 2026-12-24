# Brevhjelp — User flows (MVP)

Status: Phase 3 draft, 2026-12-20. Awaiting Gate 3.
Updated 2026-12-24 (Phase 10) to say what the app does. "P…" is a ruling
of the Phase 10 ledger, "R…" one of `docs/plans/phase-10.md`. Some of the
last rulings (P184 to P198, P206) are written as decided while the code is
still being joined.
Owner: product-planner. Screens are designed by ui-designer in
`design/screens.md` using the screen names below, unchanged.

## How to read this document

- Each flow has a Mermaid diagram and a prose step list.
- Each step names the screen and the user's **single primary action**.
  Secondary actions are listed separately and are always visually quieter.
- **⇢ network** marks every point where data leaves the device.
- **⇢ stored (device)** marks every point where something is written to
  the device. Photos and recognised text are held in memory during a
  session and discarded when it ends; that is not storage and is marked
  "(memory only)".
- There is exactly one ⇢ network step in the core loop: the moment the
  user confirms on Redaction Preview. Nothing is sent before it.
- UI strings are English placeholders, marked "(SO/NB to follow)". The
  founder approves all Somali copy. Nothing here is final wording.
- "[sender]" is the sender name taken from the letter. "[number]" is the
  phone number taken from the letter, with its source sentence.
- Example letter text is invented. Names, if any, are fictional.

## Screen inventory (13 screens)

| Screen | One-line purpose | Primary action |
|---|---|---|
| Language Select | Pick UI language, Somali pre-selected | Continue |
| Privacy Promise | Three promises plus "AI can be wrong" | I understand |
| Camera Primer | Start screen; explains camera, names the dialog word | Scan a letter |
| Camera Denied | Camera was refused; how to allow it | Open Settings |
| Scanner | System document scanner, multi-page | Shutter / auto-capture |
| Text Review | "Did we read this right?" | Yes, this is right |
| Redaction Preview | Shows removed ID numbers; last stop before sending | Send for explanation |
| Processing | Waiting; reassurance | (none; Stop is secondary) |
| Result | Explanation with source quotes, contact, link, original text | Done |
| Result Low Confidence | "We're not sure"; contact [sender] | Call [number] |
| Error Unreadable | Could not read the photo; fixes; retry | Try again |
| History | Saved results (only if history is on) | Open a saved letter |
| Settings | Language, history, delete all, support, about | (list) |

The app has no separate Home screen in MVP. Camera Primer is the start
screen: one sentence, one "Scan a letter" button, quiet links to History
(shown only when history is on) and Settings.

---

## Flow 1 — First launch

```mermaid
flowchart TD
    A["Language Select<br/>Soomaali pre-selected"] -->|Continue| B["Privacy Promise<br/>3 promises + AI can be wrong"]
    B -->|I understand| C["Camera Primer<br/>start screen"]
    C -->|Scan a letter| D["iOS camera dialog<br/>system, phone language"]
    D -->|Allow| E["Scanner"]
    D -->|Don't Allow| F["Camera Denied<br/>explain + Open Settings"]
    F -->|the user opens Settings| G["iOS Settings app"]
    G -->|returns to app| C
    F -->|Not now| C
```

Steps:

1. **Language Select.** Heading carried by an icon and shown in all three
   languages. Three rows: Soomaali (pre-selected), Norsk, English. Written
   in their own names, no flags. Primary action: **Continue**.
   ⇢ stored (device): language choice.
2. **Privacy Promise.** Three icon rows and one honest row:
   - "Your letter is read on your phone." (SO/NB to follow)
   - "ID numbers are removed on your phone before anything is sent."
   - "We do not store your letter. The text is sent only to explain it and
     is not used for training." [verify against provider DPA, Phase 4:
     final wording depends on the chosen provider's retention terms]
   - "The explanation is made by AI. It can be wrong. Always check it
     against the letter."
   Below, two short lines: "Brevhjelp is for adults." (founder 2026-12-20: no
   "Made by" here; the maker is named in Settings → About) and "Brevhjelp is not NAV, Skatteetaten, UDI or
   any public office." (Own-letters wording pending Q19. Founder to judge
   the footer's length against Hodan's reading load; the second line may
   move to Settings → About.) Quiet link: "Privacy policy", shown in-app as
   text in all three languages, no browser needed. Primary action:
   **I understand**.
   ⇢ stored (device): promise-seen flag, so this screen is not shown again.
3. **Camera Primer.** This is the start screen from now on. One sentence:
   "To read a letter, Brevhjelp needs the camera. The photo stays on your
   phone." On first use a second line stands above it: "Your phone will ask
   you. Tap **Allow**." The word shown is the one iOS will display in the
   phone's language, even if the app is in Somali; the line is shown only
   when the phone is in Norwegian or English (R9). Primary action: **Scan a
   letter**. There is no "Not now" (P195). Quiet links: Settings; Saved
   letters (only when history is on).
4. **iOS camera dialog.** System screen. The app cannot change its words.
5. **Allow → Scanner.** Flow 2 begins.
6. **Don't Allow → Camera Denied.** "Brevhjelp can't open the camera yet.
   You can allow it in Settings." Under it: "Open the Settings app yourself
   and find Brevhjelp." Three short numbered rows with symbols: Open
   Settings → Camera → turn on. Action: **Not now** → Camera Primer. A button
   that opens the app's page in iOS Settings is built but not shown until a
   check on a phone has passed (R8). When the user comes back and the camera
   is allowed, the app shows Camera Primer with "Camera is on.", and "Scan a
   letter" opens the Scanner.
7. **Later launches.** The app opens on Camera Primer. If camera permission
   is granted, the dialog sentence is hidden and "Scan a letter" goes
   straight to Scanner. If permission is denied, "Scan a letter" goes to
   Camera Denied.

No network in this flow.

---

## Flow 2 — Core scan

```mermaid
flowchart TD
    A["Scanner<br/>system scanner, auto-capture"] -->|pages returned| C["Multi-page prompt<br/>Does the letter have more pages?"]
    C -->|Add page| A
    C -->|Cancel| K["Camera Primer"]
    C -->|Done| D["OCR on device<br/>memory only"]
    D -->|a page cannot be read| X["Error Unreadable<br/>see Flow 4"]
    D -->|text found| E["Text Review<br/>Did we read this right?"]
    E -->|Back, pages kept| C
    E -->|No, scan again| A
    E -->|Yes, this is right| F["Redaction on device<br/>fødselsnummer, D-number"]
    F --> G["Redaction Preview<br/>We removed N ID numbers"]
    G -->|Back| E
    G -->|Send for explanation| H["Processing<br/>⇢ network"]
    H -->|Stop| G
    H -->|send failed, Back to the letter| G
    H -->|send failed, Try again| H
    H -->|confidence high or medium| I["Result"]
    H -->|not sure or partial| J["Result Low Confidence<br/>see Flow 3"]
    I -->|Done| K
```

Steps:

1. **Scanner.** System document scanner opens full screen. Live edge
   outline, auto-capture when the outline is stable, one shutter, one exit.
   The app puts nothing over it (no blur banner). Primary action:
   **shutter** (or auto-capture). Secondary: **Cancel** → Camera Primer when
   no page has been taken, otherwise back to
   the prompt with the pages (P74). The photo is held in memory only. It is
   never written to the Photos
   library.
2. **Multi-page prompt.** After the system scanner returns, a sheet in
   words: "Does the letter have more pages?" with a thumbnail of each page.
   Primary action: **Done** (one page is the
   common case, so Done is primary). Secondary: **Add page** → Scanner for
   the next page; **Take again** → Scanner, replacing this page; **Cancel**
   ends the letter. Details in Flow 5.
3. **OCR on device.** Vision runs over all pages in order. A short "Reading
   the letter…" indicator; no new screen. If the whole letter has too little
   text, or a page is blurry and has too little, go to Error Unreadable
   (Flow 4). (memory only)
4. **Text Review.** Heading: "Did we read this right?" A card reads back:
   - Sender, as recognised: "NAV" (from the letterhead text).
   - Letter date: "12 December 2026".
   - Sentence with a date, if one is found by on-device pattern matching:
     "Klagefristen er 6 uker fra datoen på dette brevet." The row is labelled
     "Sentence with a date" (SO/NB to follow), never "Deadline", and shows
     the sentence only, never a computed date. No deadline is shown to the
     user before the guard in step 8 has run.
   A field the OCR is unsure about is shown as an amber row: "Check this".
   A pill opens the **full recognised text**, one page at a time, with the
   photo of that page under it so the user can compare. Primary action:
   **Yes, this is right**. Secondary: **No, scan again** →
   Scanner, discarding all pages. **Back** → the prompt with all pages kept
   (P82). "Nothing has been sent yet." stands at the top, but not once "Send"
   has been tapped for this letter (P73). There is no text editing in MVP.
   Note: the read-back fields on this screen come from on-device pattern
   matching only. The AI has not been called yet.
5. **Redaction on device.** The redactor removes every fødselsnummer and
   D-number (11 digits, mod-11 checksum, with and without spaces or line
   breaks). Each is replaced by a visible marker in the text, for example
   "[ID number removed]". (memory only)
6. **Redaction Preview.** The last stop before sending. Heading: "This is
   what will be sent." Count line: "We removed 1 ID number." or, when none
   was found, "We found no ID number in this letter." The recognised text
   is shown with each marker highlighted. One line beneath: "The photo
   stays on your phone." Primary action: **Send for explanation**.
   Secondary: **Back** → Text Review. No manual redaction in MVP.
   When no ID number is found, the screen is the same; only the count line
   and the highlight change. The user still confirms, because names,
   addresses and amounts are still in the text and the user should see
   that.
7. **Processing.** ⇢ network. The redacted text and the page count (payload
   exactly {schema_version, text, page_count}) and nothing else go to the
   proxy; the proxy forwards to the EU/EEA-region AI provider and returns
   the structured JSON. No device identifier and no UI language are sent.
   The client pins the HTTP headers Accept-Language to "*" and User-Agent
   to "Brevhjelp/1" so the device locale and OS build do not leak
   (`docs/ai-pipeline.md` 3.1). The proxy
   sees the phone's internet address, as any website does; it is not
   stored with the letter and is kept only in short-lived operational logs.
   The AI provider sees only the proxy's address. The screen shows
   a calm progress indicator and one reassurance line: "Sent without your
   ID number." or "Sent. No ID number was found in this letter." Then a
   second line after a few seconds: "This usually takes under a minute."
   Secondary action: **Stop and go back** → stops waiting for the answer and
   returns to Redaction Preview. Stop copy must never say "not sent" or "your
   letter stayed on your phone": once the request has started, the text
   may already have reached the provider. Acceptable: "Stopped. Nothing
   was saved." State:
   - Send failed, for any reason, offline too: "We couldn't reach the
     service. Nothing was saved." with **Try again** (sends the same text
     again) and **Back to the letter** → Redaction Preview. The app never
     claims the text was not sent. (The separate offline message is
     superseded.)
   Nothing is stored at this step. The proxy keeps no request or response
   body. The app never writes the AI response to a disk cache.
8. **Routing on the response.**
   - `confidence` high or medium → Result.
   - `confidence` low or `needs_human_help` true → Result Low Confidence.
   - `deadline` present but `deadline_source_quote` null, or the quote not
     found verbatim in the recognised text, or an exact date that is no time
     limit of a letter that names one (P199) → the deadline is treated as not
     found (guardrail 3). If `letter_type` is vedtak, varsel, krav or
     innkalling, this becomes the partial case in Flow 3.
   - `official_link` not on the allowlist, or a sender the letter does not
     prove → no link (guardrail 6).
   - A date or a length of time in the AI's texts that is not in the letter →
     Result Low Confidence, variant A.
9. **Result.** Order from top:
   1. **AI disclosure line**, body size, always visible, not dismissible:
      "Made by AI. It can be wrong. Check it against the letter text
      below." On the very first result a one-time sheet explains it with
      numbered rows, including "This is not legal advice."
   2. **Original text pill**: "Letter text".
   3. **Result language switch**: Soomaali | Norsk | English. Local; see
      Flow 7.
   4. **Sender and letter type**: "From NAV. This is a decision (vedtak)."
      A sender that the letter does not prove is shown as "From: Not found".
   5. **Summary** in the chosen language, in a card visibly labelled as
      the AI explanation.
   6. **Deadline card**, its own visual treatment: the date in large
      type, then the exact letter sentence in a quoted block directly
      beneath it: "Klagefristen er 6 uker fra datoen på dette brevet." If no
      deadline: "We did not find a deadline in this letter. Check the
      letter." At accessibility text sizes it stands before the summary.
   7. **What the letter asks**: vertical list, one item per row, each a
      restatement of something the letter itself says, never a
      recommendation. Example: "The letter says you can complain within
      6 weeks." Not: "You should complain."
   8. **Contact**: a call button with the number, under "Contact [sender]",
      with the letter sentence it came from beneath it.
   9. **Official link**: one row, allowlisted domain only, opens an in-app
      browser view. ⇢ network (the letter is not sent anywhere).
   10. Optional one-tap question, at most once a week: "Did this help you
       understand the letter? Yes / Partly / No." Skippable. ⇢ stored
       (device): three counters only.
   11. While history is off and the letter is not saved: "Nothing is saved.
       Each letter is forgotten when you close it."
   12. **Done**, then **Keep this letter** or **Delete this**.
   13. **Original recognised text**, full, page by page, redaction markers
       visible. It is the last block (P206).
   Primary action: **Done** → Camera Primer. Secondary: **Keep this
   letter** (when the letter is not saved; with history off it opens the
   history explanation sheet from Flow 6). When history is on, the result is
   saved on arrival: ⇢ stored (device): result JSON plus redacted recognised
   text, never the photo. "Delete this" then stands in its place.
10. **Session end.** Photos and unredacted text in memory are discarded
    when the user leaves Result, taps Done, or the app is terminated.

Data boundary summary for Flow 2:

| Step | Leaves device? | Stored on device? |
|---|---|---|
| Scanner, OCR, redaction | No | No (memory only) |
| Text Review, Redaction Preview | No | No |
| Processing | **Yes ⇢ network**: redacted text, page count. Fixed Accept-Language and User-Agent headers. | No |
| Result | Only if the user taps the official link (Safari) | Only if history is on |

---

## Flow 3 — Low confidence and partial result

```mermaid
flowchart TD
    A["Processing<br/>response received"] --> B{"confidence low<br/>or needs_human_help?"}
    B -->|yes| C["Result Low Confidence<br/>variant A: whole letter"]
    B -->|no| D{"deadline missing or<br/>quote not verbatim?"}
    D -->|yes, and letter_type needs a date| E["Result Low Confidence<br/>variant B: partial"]
    D -->|no| F["Result"]
    C -->|Call number| G["Phone app"]
    C -->|Open official link| H["Safari ⇢ network"]
    C -->|Scan again| I["Scanner"]
    C -->|Done| J["Camera Primer"]
    E -->|Call number| G
    E -->|Done| J
```

### Variant A — whole-letter low confidence

The app could read the text but is not confident about what it means, or
the AI has set `needs_human_help`.

1. **Result Low Confidence.** Top: the same AI disclosure line. Heading, one
   sentence, large type: "We're not sure what this letter means." Second
   line: "Contact [sender] to be sure." Then, in this order:
   - What we did understand, kept minimal and factual: "From [sender]." and
     the letter date if found. No summary, no letter type. A sender that the
     letter does not prove is shown as "From: Not found".
   - **Call [number]** as the primary action, with the source sentence
     from the letter beneath it ("Har du spørsmål, ring oss på …").
   - **Official link** for [sender], allowlisted domain only; if the sender
     is a bank or debt collector, or the sender is not proven, no link
     (Assumption A2).
   - **Letter text** pill; the full recognised text stands last, below the
     buttons.
   Secondary actions: **Scan again** (if the photo may have been the problem;
   goes to Scanner; not on a saved copy), **Done**, **Delete this** when
   saved.
   If neither a phone number nor an allowlisted sender was found, the
   screen says: "The phone number is usually printed at the top of the
   letter." and offers the sender picker described in Flow 4, step 4
   (Assumption A14).
   History: saved only if history is on; stored as a low-confidence result
   so the History list shows it as "Not sure" rather than as an
   explanation. ⇢ stored (device) in that case.

### Variant B — partial result

The AI is confident about the sender and type but the deadline is missing
or failed the source-quote guard, and `letter_type` is one where a date
matters (vedtak, varsel, krav, innkalling). The sender must be proven by the
letter; otherwise the user gets variant A (R10, P18).

1. **Result Low Confidence, partial variant.** Same AI disclosure line.
   Heading: "We understood who sent this, but not the deadline." Then:
   - Sender and letter type, as on Result.
   - Summary, as on Result, in the labelled AI card.
   - **Deadline card in its uncertain state**, amber: "We could not find a
     deadline sentence. Letters like this often have one. Check the
     letter or ask [sender]." No date is shown. Never a guessed date.
   - **Call [number]** primary, with source sentence.
   - Official link, what the letter asks, as on Result; then the buttons,
     then the original text.
   Primary action: **Call [number]**. Secondary: **Done**.
   A partial result never says "there is no deadline". It says "we could
   not find one".

### Medium confidence on Result

When `confidence` is medium and the deadline passed the guard, the user
sees the normal Result. Fields the AI marked uncertain get an amber "Check
this" row, following the Text Review pattern. The phone number is still
shown. No separate screen.

---

## Flow 4 — Error: unreadable photo

```mermaid
flowchart TD
    A["Scanner"] -->|pages| C["Multi-page prompt, Done<br/>OCR on device"]
    C -->|a page cannot be read| D["Error Unreadable"]
    C -->|text found| E["Text Review"]
    D -->|Try again| A
    D -->|I can't take a better photo| F["Sender picker sheet<br/>Who sent the letter?"]
    F -->|pick sender| G["Contact card<br/>official link from allowlist"]
    G -->|Open link| I["In-app browser ⇢ network"]
    D -->|Close| J["Camera Primer"]
```

Steps:

1. **Trigger.** One photo that cannot be read is enough (P78): OCR returns
   too little usable text for the letter, or a page is blurry and has too
   little text (R7); also when the scanner fails.
2. **Error Unreadable.** Shown as a card (a full sheet at large text) on a
   dark background; the camera is closed. With several pages it names the
   pages to take again. Blame-free heading: "We couldn't read
   this photo." Three icon rows, one sentence each:
   - "Use more light. Near a window or a lamp."
   - "Hold the phone still until the outline locks onto the page."
   - "Keep the whole page in the picture."
   Primary action: **Try again** → Scanner for the pages that must be taken
   again, or the multi-page prompt when there are none; the pages that could
   be read are kept.
   Secondary, visually quieter: **I can't take a better photo**.
   Tertiary: **Close** → Camera Primer.
3. **Second attempt fails.** The same screen, with a fourth row: "You can
   also ask someone to hold the letter flat while you take the photo."
4. **Sender picker sheet** (Assumption A14, Open question 18). "Who sent the
   letter? Look at the logo at the top." A short vertical list of
   allowlisted official senders with their names as printed on letters
   (NAV, Skatteetaten, UDI, Helfo, "my kommune", "a bank or debt
   collector", "I don't know"). Choosing one shows the official link from
   the allowlist, never from the
   AI. There is no phone number yet: the list has no checked numbers (R5,
   question 18). "My kommune", "A bank or debt collector" and "I don't know"
   show
   the generic sentence: "The phone number is usually printed at the top of
   the letter. You can also ask someone you trust to read it with you."
   The app never asks which kommune; if a kommune choice is added later, it
   is not stored and not sent anywhere, because it is location data. Primary
   action on the card: **Open link** (⇢ network).

No letter data leaves the device in this flow. Nothing is stored.

---

## Flow 5 — Multi-page letter

```mermaid
flowchart TD
    A["Scanner<br/>one or more pages"] -->|returns| B["Multi-page prompt<br/>n pages so far, thumbnails in order"]
    B -->|Done| F["OCR on device, all pages in order"]
    B -->|Add page| A
    B -->|Take again, 1 page| A
    B -->|tap a thumbnail| G["Page actions<br/>Take again / Remove"]
    G --> B
    B -->|Start over, 2+ pages| A
    B -->|Cancel| J["Camera Primer"]
    F --> H["Text Review<br/>text combined, page markers"]
```

Steps:

1. **Scanner.** As Flow 2. The system scanner takes one or more pages and
   then returns them all.
2. **Multi-page prompt.** In words, not just a thumbnail: "Does the letter
   have more pages?" Count line: "1 page so far." or "2 pages so far."
   Thumbnails in capture order, numbered 1, 2, 3. Primary action: **Done**.
   Secondary: **Add page**; **Take again** (1 page) or **Start over** (2 or
   more, discards all pages → Scanner); **Cancel** (ends the letter).
3. Tapping a thumbnail opens **Page actions**: **Take again** (replaces that
   page in place) or **Remove**. A removal in the first second after the
   actions opened does nothing and asks again (P198). Reordering by drag is
   not in MVP; order is capture order, and the instruction says "Take the
   pages in order, front page first."
4. **OCR on device, all pages.** Text from each page is recognised
   separately and joined in page order with a visible marker between pages:
   "— Page 2 —". The marker is shown in Redaction Preview and in the original
   text on Result, so the user can match text to paper. The combined text,
   with markers, is what the redactor runs over and what is sent. The page
   count is sent alongside so the AI knows the structure. (memory only)
5. **Text Review.** As Flow 2. The read-back card draws from all pages. The
   full-text view shows one page at a time, its text and its photo.

Limits in MVP: a soft cap on pages (set in Phase 4, likely around six) with
a plain message: "That is a lot of pages. Brevhjelp works best with the
first pages, where the decision and dates usually are." Not a hard block.

No network in this flow until Redaction Preview in Flow 2.

---

## Flow 6 — Opt-in history

```mermaid
flowchart TD
    A["Settings<br/>History: Off"] -->|tap History| B["History explanation sheet<br/>what is saved, where, how to delete"]
    R["Result<br/>Keep this letter"] -->|tap| B
    B -->|Turn on history| C["Settings<br/>History: On ⇢ stored device"]
    B -->|Not now| A
    C --> D["Camera Primer<br/>History link now visible"]
    D -->|History| E["History list"]
    E -->|tap a letter| F["Result<br/>saved copy"]
    F -->|Delete this| G{"Delete this letter?"}
    G -->|Delete| E
    E -->|Delete all| H{"Delete all saved letters?"}
    H -->|Delete all| E2["History list<br/>empty state"]
    A -->|Delete all data| I{"Delete everything?<br/>saved letters, settings"}
    I -->|Delete| J["Language Select<br/>fresh start"]
```

Steps:

1. **Default.** History is off. Nothing is saved. The Camera Primer shows
   no History link. Settings shows "History: Off" with a one-line
   explanation: "Nothing is saved. Each letter is forgotten when you
   close it."
2. **History explanation sheet.** Reached from Settings → History, or from
   the quiet "Keep this letter" link on Result when history is off. Four
   icon rows:
   - "Saved letters stay on this phone only. We cannot see them. Not
     included in iCloud backup. A new phone starts empty."
   - "We save the explanation and the letter text with ID numbers removed.
     We never save the photo."
   - "You can delete one letter or all of them at any time."
   - "Saved letters are not included in your phone's backup. A new phone
     starts with no saved letters."
   Primary action: **Turn on history**. Secondary: **Not now**.
   Requirements that make the first row true (PRD feature 18; ios-architect
   implements in Phase 4): the history store uses iOS Data Protection
   Complete, is excluded from iCloud and Finder backup, is not
   Spotlight-indexed, offers no share sheet, copy or export, and the app
   disables disk caching of AI responses whether history is on or off.
   ⇢ stored (device): the toggle state. If reached from Result, the
   current result is saved at this moment. ⇢ stored (device).
3. **Settings, History: On.** The row now reads "On" and is not tappable;
   under it a button "Turn off and delete saved letters" asks: "Turn off
   history? Saved letters will be deleted."
   with **Delete and turn off** / **Cancel**. Turning off always deletes;
   there is no "keep but stop saving" in MVP.
4. **Camera Primer.** The quiet History link appears.
5. **History list.** One row per saved result: sender, letter type, letter
   date, saved date, and a small "Not sure" tag for low-confidence results.
   No summary text in the list, so a glance over someone's shoulder shows
   little. Empty state (history on, nothing saved yet): "No saved letters
   yet. The next letter you scan will appear here." Sender, type and letter
   date stand only when the letter proves them. A
   saved letter that cannot be read asks "Delete this letter?". Primary
   action: tap a row. Secondary: **Delete all** (confirm alert). Every delete
   question opens half a second after the tap, and a red button pressed
   within 1 s asks again (P182, P189).
6. **Result, saved copy.** Identical to Result, including the disclosure
   line, the deadline quote and the original text. The language switch
   works because all three summaries were saved. A line at the top: "Saved
   on 20 December 2026." It has Back, and Done goes
   back to the list. Secondary action: **Delete this** → confirm → History
   list. "Delete this" on a fresh result also leads to the list (P95).
7. **Delete all data (Settings).** Separate from "Delete all saved letters".
   Deletes everything the app wrote: the history store and its side files,
   all UserDefaults (settings, language, promise-seen flag, counters,
   understanding-question state), the URL cache, and the app's tmp/ and
   Caches/ folders (DPIA R-20). Then returns to Language Select as if
   freshly installed. The confirm sheet names what will be deleted and
   adds one line on what the app cannot delete: the user's own
   screenshots, Safari history and the phone's call log. The row is
   visible even when history is off, so the user can always reset. If the
   app is closed in the middle of it, the
   deletion goes on at the next start.

No network in this flow. Everything here is device-only.

---

## Flow 7 — Changing language after first launch

```mermaid
flowchart TD
    A["Camera Primer"] -->|Settings| B["Settings"]
    B -->|Language| C["Language Select<br/>current language marked"]
    C -->|pick a language| D["Settings<br/>whole UI re-rendered ⇢ stored device"]
    D -->|Back| A2["Camera Primer<br/>in new language"]
    R["Result"] -->|language switch pill| R2["Result<br/>summary in chosen language, local"]
```

### 7a — UI language from Settings

1. **Settings → Language.** Opens the same Language Select screen as first
   launch, with the current language marked. Primary action: pick a
   language. No separate confirm step.
2. **Whole UI re-renders** in the new language immediately, including
   Settings, Camera Primer, History and any saved result's labels.
   ⇢ stored (device): language choice.
3. Saved results keep all three summaries, so a saved Somali result opened
   after switching to Norwegian shows Norwegian labels and defaults to
   the Norwegian summary, with the switch still available.
4. Layout direction follows the chosen language. All three MVP languages
   are LTR; the layout must still flip correctly when an RTL language is
   added later.

### 7b — Result language on the Result screen

1. **Result language switch** at the top of Result and Result Low
   Confidence (partial variant): Soomaali | Norsk | English (at large text
   sizes one row that opens a
   sheet). It changes the summary and every "what the letter asks" item,
   because each
   `what_to_do` item arrives with `text_so`, `text_nb_easy` and `text_en`
   and its own source quote. It does not change the UI language, the
   letter text, the deadline quote or the per-item source quotes, which
   stay in Norwegian as printed.
2. The switch is **local**: all three summaries (`summary_so`,
   `summary_nb_easy`, `summary_en`) and all three texts of every
   `what_to_do` item arrive in the one response. No second network call.
3. The default on each new Result is the UI language. The switch does not
   persist; the next result starts in the UI language again. This keeps
   the helper use case (Yusuf checks in Norwegian) from silently changing
   what Hodan sees next time.

No network in this flow.

---

## Every ⇢ marker in one table

| Flow | Step | Marker | What exactly |
|---|---|---|---|
| 1 | Language Select | ⇢ stored (device) | Language code |
| 1 | Privacy Promise | ⇢ stored (device) | Promise-seen flag |
| 2 | Processing | **⇢ network** | Redacted recognised text and page count ({schema_version, text, page_count}). Nothing else in the request: no UI language, no device ID, no attestation token, no photo, no name. HTTP headers pinned: Accept-Language "*", User-Agent "Brevhjelp/1", so device locale and OS build do not leak. Transport metadata: the proxy sees the phone's internet address, kept only in short-lived operational logs, never with the letter; the AI provider sees only the proxy's address. |
| 2 | Result, official link | ⇢ network (Safari) | Opens an allowlisted URL. The letter is not sent. |
| 2 | Result, understanding question | ⇢ stored (device) | Three counters |
| 2 | Result, history on | ⇢ stored (device) | Result JSON, redacted text, timestamps. Never the photo. |
| 3 | Result Low Confidence, link | ⇢ network (Safari) | Allowlisted URL |
| 3 | Result Low Confidence, history on | ⇢ stored (device) | As above, tagged low confidence |
| 4 | Sender picker, link | ⇢ network (in-app browser) | Allowlisted URL |
| 6 | History toggle | ⇢ stored (device) | Toggle state |
| 6 | Delete one / all / everything | removes device storage | |
| 7 | Language change | ⇢ stored (device) | Language code |
| any | Settings → Support the app | ⇢ network (App Store or payment provider) | Open question 14; not in the scan loop |
| any | On-device counters (section 6 of the PRD) | ⇢ stored (device) | Running totals only, never timestamped events; never sent in MVP (Open question 17) |
| any | AI response | not stored | Never written to a disk cache; held in memory, then saved only if history is on |

Check: the first ⇢ network in any flow is Processing, which is reached
only by the "Send for explanation" action on Redaction Preview.

---

## Flow rules for every writer and designer

1. One primary action per screen. Secondary actions are quieter and
   stacked below, never side by side.
2. Every error and every uncertain result offers a way out that is a phone
   number or an official link, never only "try again".
3. "We" did not manage; the user never "did it wrong".
4. A deadline is never shown without its exact source sentence beside it.
5. The original recognised text is one tap away on every result screen.
6. The AI disclosure line is on every result screen, body size, not
   dismissible.
7. Nothing in any flow recommends, predicts or judges. "The letter says…"
   is the only frame.
8. No step between Scanner and Result asks for money, an account, a rating
   or a survey, except the skippable one-tap understanding question after
   the result is shown.

---

## Open items for other agents

- **ui-designer:** Camera Primer is the start screen; design its
  returning-user state. Processing has two state variants (sending, error).
  Redaction Preview needs two (found, none found).
  Result Low Confidence has two variants (A and B). Error Unreadable has a
  sender picker sheet. History needs an empty state.
- **ai-pipeline-designer:** the client enforces the verbatim source-quote
  guard; the pipeline should also enforce it. `what_to_do[]` language
  strategy is resolved: trilingual items, each with its own source quote
  (`docs/ai-pipeline.md`). Allowlist may need a contact field (Open
  question 18). Define the OCR "too little text" threshold and the page
  soft cap.
- **privacy-reviewer:** confirm the Processing payload (redacted text and
  page count only; no UI language; Accept-Language and User-Agent headers
  pinned to fixed values), the history storage rule (Assumption A12), the
  counters (Assumption A13) and the third-party-letter question (Open
  question 19).
- **accessibility-reviewer:** multi-page thumbnails and the result language switch are the two elements
  most at risk at large Dynamic Type and with VoiceOver.
- **somali-language-reviewer:** nothing to review yet; no Somali copy is
  written in this document.
