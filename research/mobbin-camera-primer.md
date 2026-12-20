# Mobbin research: permission primers (camera)

Searched: "camera permission request explanation screen before system prompt", iOS, 2026-12-20. Results examined: 12.

Context for Brevhjelp: the camera primer is the first moment the app asks the
user for trust. Our users often have low digital confidence, so the primer must
make the iOS system dialog predictable (what it will say, which button to tap)
and must state the privacy promise in concrete words (photo processed on the
device, not stored). All twelve results were single-permission or
camera+microphone primers; none was for document scanning specifically.

## Patterns observed

### 1. Icon, question headline, one-sentence reason, one button
- Seen in: [investing / identity verification](https://mobbin.com/screens/b1dcf3c2-d916-4472-82c3-d1046498a348?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [crypto wallet](https://mobbin.com/screens/40222384-11dc-48a2-811c-4435760c84ff?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [AI companion](https://mobbin.com/screens/07a1ebe6-fa06-4c27-a22b-f0d4a0dc8386?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: A light screen with a plain line-drawn camera icon centred,
  a headline phrased as a question ("May we use your camera?"), one sentence
  of reason, and a single full-width primary button at the bottom. A close
  "X" sits top-left. The wallet version is the same structure with no icon
  at all (title, two sentences, one button on black); the companion app puts
  the same icon + sentence + button in a small card over its main screen.
- Why it suits low-digital-confidence users: Only one decision is on screen
  and the question phrasing matches the tone of the system dialog that
  follows, so the user is not surprised. The icon anchors meaning before the
  text is read, which helps when the reader's language is not the UI
  language. Large text has room to grow because the screen is mostly empty.
- RTL note: Centred layouts are RTL-neutral. The close control must move to
  the trailing side under RTL; keep it a system button, not a hand-placed one.

### 2. Rehearsing the system dialog ("tap Allow when prompted")
- Seen in: [car rental / licence verification](https://mobbin.com/screens/64b7b165-5876-45f1-ba60-02a665c1f123?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [investing / identity verification](https://mobbin.com/screens/bed136a7-1f48-4981-88e0-b627a3060f19?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [TV remote utility](https://mobbin.com/screens/f28e6987-851c-4e5b-a981-56a80b90fba3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The primer's body copy tells the user exactly what will
  happen next: "tap 'Allow' when prompted so you can use your camera to
  verify your licence". The second example says "When prompted, you must
  enable camera access to continue" above a camera icon with a green check.
  The third shows the real iOS dialog ("Would Like to Access the Camera",
  Don't Allow / Allow) appearing over an instruction screen whose own body
  copy already said "You'll need to allow access to your camera first".
- Why it suits low-digital-confidence users: The iOS dialog is in the phone's
  system language, which may be Norwegian while the app is in Somali. Telling
  the user in advance which word to tap, and showing a camera icon with a
  check mark, bridges that language gap. It reduces the fear of tapping the
  wrong thing on an unfamiliar dialog.
- RTL note: The system dialog's button order is controlled by iOS; the primer
  copy should name the button ("Allow" / "Tillat"), not its position
  ("the right-hand button").

### 3. State the consequence and the privacy promise up front
- Seen in: [fitness / exercise tracking](https://mobbin.com/screens/3d3f2655-937a-4de4-ab14-6f3e138f2a76?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [investing / identity verification](https://mobbin.com/screens/bed136a7-1f48-4981-88e0-b627a3060f19?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The fitness primer is a bottom card with a 3D phone
  illustration and body text that says three things in order: which camera
  (front-facing), what it is for (tracking push-ups), and the promise
  "images won't be stored", followed by the consequence "you won't be able
  to begin a workout without this permission". The verification primer
  places a single line directly above the button: "We can't verify you
  without your camera".
- Why it suits low-digital-confidence users: Users who worry about where
  their photo goes get the answer before they are asked to decide. Stating
  the consequence honestly prevents the loop of denying, being confused, and
  giving up. For Brevhjelp this maps directly to guardrail 1: "the photo is
  read on your phone; personal numbers are removed before anything is sent".
- RTL note: None beyond normal text mirroring.

### 4. Just-in-time sheet over the scanner view
- Seen in: [retail / barcode scanner](https://mobbin.com/screens/00dc50a7-3c1b-4eb2-9def-cee8e3ee111c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [retail / visual search](https://mobbin.com/screens/8ce24b39-b16a-4cdb-8dcb-cd2d2e4d9895?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The user has already tapped "scan". Behind a dimmed
  viewfinder with corner brackets, a bottom sheet rises with a circular
  illustration of a phone camera, the heading "Camera access required", one
  sentence ("...when the app is in use to scan barcodes..."), and a single
  primary button. The second example dims a mock preview of what the scanner
  will show and adds a line about managing access later in settings.
- Why it suits low-digital-confidence users: The request arrives at the
  moment the user wants the camera, so the reason is self-evident; the
  dimmed viewfinder behind the sheet previews the outcome. The user never
  has to hold an abstract permission concept in mind during onboarding.
- RTL note: Corner brackets and circular illustrations are symmetric. Any
  sheet text and trailing "help" control must mirror.

### 5. Structured "how you'll use it / how we'll use it / how settings work"
- Seen in: [video editing / creative](https://mobbin.com/screens/4bce154c-bc90-4b02-87ab-02dc3b0fe523?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Under a small line illustration and a headline, three rows
  each pair an icon with a bold label and one explanatory sentence: what the
  user does with the camera, what the app does with it, and how the setting
  works ("You can change your choices at any time in your device settings.
  If you allow access now, you won't have to allow it again"). One
  "Continue" button follows.
- Why it suits low-digital-confidence users: It separates "what I do" from
  "what the app does", which is the exact question anxious users have. The
  third row removes the fear that the choice is permanent. Icon + label +
  sentence rows survive large Dynamic Type better than a paragraph.
- RTL note: Icon-leading rows must mirror to icon-trailing; use leading /
  trailing layout, never fixed left padding.

### 6. Per-permission progress with a visible "done" state
- Seen in: [education / tutoring calls](https://mobbin.com/screens/308c1432-27a3-40b5-9f52-5a20606f9ba0?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: A text-only screen with the headline "please allow
  Microphone and Camera access" and one reassurance ("You can turn off your
  mic and video any time"). Two stacked buttons: the pending one is active
  ("Enable microphone"), the granted one is greyed with a check mark
  ("Camera enabled"). The user sees progress without leaving the screen.
- Why it suits low-digital-confidence users: Confirms success explicitly.
  Brevhjelp only needs the camera in MVP, but if Photos-library access is
  offered as an alternative later, a granted/pending state like this keeps
  the user oriented.
- RTL note: The check mark inside the button should be a leading glyph that
  mirrors with the text direction.

### 7. "You can change this later" reassurance line
- Seen in: [retail / visual search](https://mobbin.com/screens/8ce24b39-b16a-4cdb-8dcb-cd2d2e4d9895?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [video editing / creative](https://mobbin.com/screens/4bce154c-bc90-4b02-87ab-02dc3b0fe523?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [education / tutoring calls](https://mobbin.com/screens/308c1432-27a3-40b5-9f52-5a20606f9ba0?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: A short secondary sentence, placed either above the button
  or as the last list row, says that access can be changed any time in
  device settings. In the retail example it is small grey text with a link.
- Why it suits low-digital-confidence users: Lowers the stakes of the
  decision. For Brevhjelp it should be body-size text, not small print, and
  should name the path in the user's language ("Settings > Brevhjelp").
- RTL note: None.

## What to avoid
- Stylised low-contrast primers: thin small-caps label, lowercase sentence,
  white button on a near-black box over a busy scan UI. Hard to read at any
  size, impossible with large text. [payments app](https://mobbin.com/screens/13e7d628-5283-4b20-9a3d-3fec7c167d11?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- A pre-checked checkbox bundled into the primer ("allow... and skip this
  step in the future"). It adds a second decision, is visually small, and
  users with low confidence will not understand what unchecking does.
  [retail / visual search](https://mobbin.com/screens/8ce24b39-b16a-4cdb-8dcb-cd2d2e4d9895?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Text-only primer with no icon on a black screen. Nothing supports a reader
  who struggles with the language. [crypto wallet](https://mobbin.com/screens/40222384-11dc-48a2-811c-4435760c84ff?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Coercive wording: "you must enable camera access to continue". State the
  consequence, but let the user leave; Brevhjelp must offer a way out
  (close, or "I'll do this later"). [investing / identity verification](https://mobbin.com/screens/bed136a7-1f48-4981-88e0-b627a3060f19?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Third-party vendor badge under the button. For a letter-explaining app it
  raises the question "who else gets my letter?" at the worst moment.
  [investing / identity verification](https://mobbin.com/screens/bed136a7-1f48-4981-88e0-b627a3060f19?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Vague reassurance ("Safely and securely") without saying what happens to
  the image. Brevhjelp's privacy claim must be concrete and true to the
  on-device OCR and redaction pipeline. [investing / identity verification](https://mobbin.com/screens/b1dcf3c2-d916-4472-82c3-d1046498a348?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Interrupting a task screen with the system dialog before the user has
  tapped anything (the dialog appears over instructional text the user has
  not finished reading). [TV remote utility](https://mobbin.com/screens/f28e6987-851c-4e5b-a981-56a80b90fba3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)

## Gaps
- No result showed a visible "Not now" or "Later" secondary action. Every
  primer had one button (plus, at most, a close "X"). Brevhjelp needs a
  calm secondary exit; this must be designed without a Mobbin reference.
- No result showed the denied state or the recovery path (explanation plus
  a button that opens Settings). This is the step where low-confidence
  users get stuck; it needs its own design and should be a follow-up search.
- No document- or letter-scanning primer appeared; all examples were ID
  verification, barcode/QR, or video. The "we read the letter on your
  phone" privacy sentence has no direct precedent here.
- No example in Somali, Arabic, or any RTL script, and none demonstrating
  large Dynamic Type. RTL and type-scale behaviour above are inferred.
- No example that previews the system dialog's wording in a second language
  (app language vs phone language), which is a real situation for our users.
