# Research summary: the ten patterns Brevhjelp will adopt

Source: ten Mobbin searches (iOS, deep mode), 2026-12-20, one per topic.
Detail and citations per topic are in the `mobbin-*.md` files in this folder.
Patterns are described, never copied. Each link goes to the Mobbin screen the
pattern was observed on; the app is named by category.

## The ten patterns

### 1. Language first, endonyms, no flags, Somali pre-selected
The first screen asks only one thing: which language. Each option is written
in its own script and name (Soomaali, Norsk, English), with no flags, because
flags mark countries and Somali is spoken across several. Somali is listed
first and pre-selected so an unsure user can simply continue. The heading
itself must be readable in all three languages or carried by an icon.
Seen on: [ride-hailing app](https://mobbin.com/screens/61ec11bc-74d7-49f2-9b77-ee1b36f8f892),
[food-delivery app](https://mobbin.com/screens/cdfef0c8-c4e8-4469-8595-3b4fe7e0831a),
[travel booking app](https://mobbin.com/screens/6280032b-3b04-4134-a6db-84a11f7be94f).
Why: a Somali speaker who cannot read Norwegian must find their language
before reading anything else. Topic file: `mobbin-language-selection.md`.

### 2. Three short promises as the privacy screen
One onboarding step, three bullets, each with an icon: the letter is read on
the phone and ID numbers removed there; only the redacted text is sent, only
to produce the explanation; nothing is stored or used for training. Policy
link is subordinate. Includes one honest "AI can make mistakes" row.
Seen on: [journaling app](https://mobbin.com/screens/db87bf91-0dc7-4ea2-9e7b-669d94f38531),
[podcast transcription app](https://mobbin.com/screens/24cca7db-1dfb-42d6-a538-6780fff3515e),
[mood-tracking app](https://mobbin.com/screens/f36d8dfb-3a05-43d8-bde0-cccf34d329bd).
Why: guardrails 1, 2 and 7 in one skimmable screen; "what we do NOT send" is
the clearest way to state the redaction promise. Topic file:
`mobbin-on-device-privacy.md`.

### 3. Camera primer that names the button and is shown just in time
Ask for camera access when the user taps "scan", over a dimmed viewfinder, not
during onboarding. One icon, one sentence on why and what is not stored, one
primary button, a quiet "not now". Tell the user the exact word they will tap
in the system dialog, because iOS shows that dialog in the phone language,
which may be Norwegian while the app is in Somali.
Seen on: [car-sharing app](https://mobbin.com/screens/64b7b165-5876-45f1-ba60-02a665c1f123),
[retail app](https://mobbin.com/screens/00dc50a7-3c1b-4eb2-9def-cee8e3ee111c),
[parking app](https://mobbin.com/screens/3d3f2655-937a-4de4-ab14-6f3e138f2a76).
Why: the reason is self-evident at the moment of use, and the language
mismatch is a real failure point for this audience. Topic file:
`mobbin-camera-primer.md`.

### 4. System document scanner with edge detection and inline quality feedback
Use the standard iOS scanner sheet (icon + one-word label on every control,
one shutter, one exit), live edge outline with auto-capture, and a multi-page
thumbnail with a "ready for next page" state. Add a same-screen "blurry, try
more light" banner before OCR runs.
Seen on: [four unrelated apps using the system sheet](https://mobbin.com/screens/5cd8064c-c8c7-4be0-b342-ddc364ab9fae),
[receipt scanner](https://mobbin.com/screens/b7c5eff7-39fb-4edd-8387-674027bf7c47),
[ID verification](https://mobbin.com/screens/d452cdfc-96e0-4731-b9fe-aa1256d43896).
Why: users already recognise the system scanner, it mirrors itself for RTL,
and catching a bad photo early avoids a bad explanation later. Topic file:
`mobbin-scanner.md`.

### 5. "Did we read this right?" review with stacked yes / no
After the scan, read back the key fields (sender, date, deadline) in a short
card with a plain question and two stacked full-width answers: "Yes, this is
right" and "No, scan again". The full recognised text is one tap away. A
field we are unsure about gets an amber row with "check this".
Seen on: [retail bank ID check](https://mobbin.com/screens/f7a27995-e8c7-4923-b1e6-9d53cd1e3559),
[payments app receipt split](https://mobbin.com/screens/465e2773-660b-4a11-b7af-fb9747fef87e),
[study app](https://mobbin.com/screens/2c66cb2e-4d24-4048-a31f-e096aebc990a).
Why: guardrail 4 (original text visible) and a human check before anything
is sent. Topic file: `mobbin-text-review.md`.

### 6. Result as a labelled AI card with the letter's own sentence beside each claim
The explanation sits in a visibly distinct card labelled as AI-generated.
Each key claim (especially the deadline) shows the letter's exact sentence
directly under it in a quoted block, not behind a link or footnote. The
original text is reachable from a persistent pill at the top.
Seen on: [culture magazine](https://mobbin.com/screens/5c732c54-73f2-4992-b688-34aa19588597),
[news aggregator](https://mobbin.com/screens/a5566b79-a6a0-4245-8511-ae3ded7991cc),
[meeting-notes app](https://mobbin.com/screens/ec0028ee-2399-499b-b6a0-1722bc8d1997).
Why: this is `deadline_source_quote` (guardrail 3) made visible, and the card
boundary separates "what the letter says" from "what the app explains".
Topic file: `mobbin-ai-explanation.md`.

### 7. Persistent one-line AI disclosure that says "check against the letter"
A short, always-visible line at the top of the result in body-size type:
generated by AI, may be wrong, check against the letter text below. Not a
dismissible pop-up, not grey caption text. On first use, a one-time sheet
with icon rows explains it, including "this is not legal advice".
Seen on: [messaging AI thread](https://mobbin.com/screens/38a75672-5e12-4b7d-94a8-4f5b2a924fcf),
[travel support chat](https://mobbin.com/screens/04e7d7af-d6d7-4de7-b5e8-73da56f7a245),
[finance app](https://mobbin.com/screens/0de02327-ea76-4fb6-8ff0-8b63bc7a5591).
Why: guardrail 7, and an instruction ("check") is more useful to this
audience than a warning ("may be wrong"). Topic file: `mobbin-ai-disclosure.md`.

### 8. Error and low-confidence states: physical fixes, then a different way out
An unreadable scan shows over the camera with concrete physical advice (more
light, hold still, whole page in frame) and a one-tap retry. Every error
offers a visually quieter second route. For Brevhjelp that route is the
sender's phone number and official link from the letter. Wording is
blame-free: "we couldn't read this" never "you did it wrong".
Seen on: [airline passport scan](https://mobbin.com/screens/d230011e-a4a3-4daa-8ec1-08d9a38bbc52),
[wallet app](https://mobbin.com/screens/2eafb709-1cb8-4354-8cc1-0b7f7d000e8f),
[health coaching app](https://mobbin.com/screens/7e5f69c8-bf8b-4a66-99dc-c811a1aeded7).
Why: guardrail 5. Topic file: `mobbin-error-states.md`.

### 9. One sentence, large type, stacked full-width buttons
Instruction and fallback screens carry one sentence at roughly 24 to 28 pt
and nothing else, with one filled primary button and one quiet secondary,
stacked. Lists are vertical stacks of icon + verb-first label, one per row,
so they grow taller rather than truncating at large text sizes. Follow the
phone's text size by default.
Seen on: [fintech onboarding](https://mobbin.com/screens/431fb3cb-0d11-4878-b3ef-5534a712ed0e),
[wearable setup](https://mobbin.com/screens/3bb18695-20cc-4cd5-bcd6-3f84ec29e26c),
[banking accessibility settings](https://mobbin.com/screens/e465aa3a-1860-41df-9cda-42c0ab9786d8).
Why: survives 2x Dynamic Type and long Somali strings; one decision per
screen for low digital confidence. Topic file: `mobbin-large-text.md`.

### 10. Supporter option in settings, "nothing" as an equal choice
No paywall between scan and result. A "Support the app" entry in settings
offers one plain-priced supporter tier or a few one-time amounts, with "No
thanks" the same size as the pay button, nothing pre-selected, and one
sentence saying the money pays for reading letters so the app stays free.
Seen on: [social reading app](https://mobbin.com/screens/574106fc-e96b-4723-b397-08605303e246),
[newsletter platform](https://mobbin.com/screens/877aefe6-93fc-4694-a3d5-3436004a1e72),
[art content app](https://mobbin.com/screens/4ac0bdc6-2b23-4675-83cb-a940584c2d44).
Why: a vulnerable audience must never feel the explanation is held hostage.
Topic file: `mobbin-supporter-paywall.md`.

## Candidate for later: read-aloud with sentence highlighting
Two topics independently surfaced text-to-speech with the current sentence
highlighted ([text-to-speech reader](https://mobbin.com/screens/a46870ea-3024-47b2-b57f-e98b4fcdbc95),
[audio reading app](https://mobbin.com/screens/a056a95b-9dba-46c1-bc17-35e379cdcb50)).
It directly helps slow readers of Somali or Norwegian. Not adopted for MVP
because Somali speech quality on iOS is unverified. Open question for the
founder.

## What Mobbin could not show: design from first principles
Every topic reported the same holes. These have no precedent and need
deliberate design in Phases 3 to 6, then testing with Somali-speaking users:

- A redaction preview: "we removed your ID number before sending", shown on
  the recognised text before upload.
- A "what stays on your phone / what is sent" two-column split.
- A deadline given its own visual treatment with the source sentence attached.
- A partial-result and low-confidence state attached to an otherwise
  delivered explanation ("we understood the sender but not the deadline").
- A phone number as the primary fallback action.
- A multi-page prompt in words: "Does the letter have more pages?"
- A multilingual first-launch heading, and any Somali, Arabic or RTL screen.
- Any screen captured at accessibility text sizes. All scaling claims in the
  topic files are inferred from structure, not observed.
- A denied-camera-permission recovery screen.
- Nordic payment conventions (kroner, Vipps) for the supporter screen.

## What to avoid, consolidated
Walls of legal text; grey caption-size disclaimers; chat input as the main
interaction (invites "should I appeal?"); flags for languages; dropdowns that
hide options; pre-selected paid tiers or tip amounts; tiny "skip" links next
to large pay buttons; icon-only control bars; side-by-side buttons that
squeeze at large text; red-styled cancel; third-party vendor badges on the
capture screen; "you are responsible for the content" framing.

## Open questions raised by the research
1. Read-aloud: is Somali text-to-speech on iOS good enough to offer? (founder)
2. Payment method for the supporter tier: App Store in-app purchase only, or
   also Vipps? Affects privacy review. (founder)
3. Should the denied-camera recovery screen be in MVP scope? Mobbin had no
   example; recommend yes. (founder)
