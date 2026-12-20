# Mobbin research: scan result and text review

Searched: "scanned document text recognition result review screen", iOS, 2026-12-20. Results examined: 12.

Note on the result set: Mobbin returned mostly identity-document and cheque capture reviews from finance apps, plus a few note-taking and study apps that scan text. None of the 12 is a full-page letter review, so the patterns below are transferable building blocks rather than direct analogues. Where a screen is a capture step rather than a post-scan review step, that is stated.

## Patterns observed

### 1. "Did we get this right?" photo confirmation with two stacked choices
- Seen in: [crypto exchange / identity verification](https://mobbin.com/screens/0262dea9-ac5d-4ccc-bfc3-5290b43947d4?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [challenger bank, cheque deposit](https://mobbin.com/screens/c2c39a5c-9ad8-4f93-b762-e1ad384f1427?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [crypto exchange, ID photo](https://mobbin.com/screens/5b604d52-3b52-4fbf-855d-679418fbc143?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [neobank, ID photo](https://mobbin.com/screens/4ad2d9a0-26ab-4b70-b2ff-5b17db6a7c46?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The captured photo fills the upper two-thirds of the screen. Below it sits a one-line plain-language question or instruction ("is the photo clear enough?", "make sure all the information is visible and easy to read") and then two full-width buttons stacked vertically: a filled primary ("Document is readable" / "Use this photo") and a quieter secondary ("Retake photo" / "Take a new photo"). The cheque-deposit variant adds a short "Please double check" list of four concrete criteria (in focus, all corners visible, not covered, bright enough) between the image and the buttons. The crypto ID variant overlays a small card on the bottom of the photo with an icon and the hint "ensure lighting is good and lettering is clear".
- Why it suits low-digital-confidence users: One question, one picture, two clearly ranked answers. The user does not have to understand OCR; they only judge whether the picture looks readable. Stacked full-width buttons survive large Dynamic Type better than side-by-side pairs. The checklist variant tells the user what "good" means instead of assuming they know.
- RTL note: Arrow-style bullets in the checklist ("→") must mirror; use a leading icon that flips, or plain bullets. Button stack order is unaffected.

### 2. Extracted fields read back as a short form, with explicit yes / no
- Seen in: [retail bank, ID verification](https://mobbin.com/screens/f7a27995-e8c7-4923-b1e6-9d53cd1e3559?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Headline "Have we read your ID correctly?". Below it, a white card lists four extracted fields, each as a small grey label over a larger value (given names, last name, date of birth, nationality). No raw OCR text and no image on this screen. At the bottom: a filled primary "Yes, this is right" and an outlined secondary "No, try again". A small help "?" sits top-right.
- Why it suits low-digital-confidence users: The machine's reading is turned into a handful of labelled facts the user can verify at a glance, instead of a wall of recognised text. The question is phrased as the app checking itself, not testing the user. "No, try again" is a safe, blame-free exit. For Brevhjelp this maps naturally to reading back sender, date and deadline (with the source sentence beside the deadline per guardrail 3), while the full recognised text stays one tap away per guardrail 4.
- RTL note: Label-above-value stacking works in both directions; avoid label-left / value-right rows, which need mirroring.

### 3. Recognised-text sheet over the camera, with Edit and Rescan
- Seen in: [study / flashcard app](https://mobbin.com/screens/2c66cb2e-4d24-4048-a31f-e096aebc990a?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The camera view stays dimmed behind a rounded bottom sheet titled "Here's what we scanned". Inside is a light grey box containing the recognised sentence, a small pencil-icon "Edit" link under it, then a filled primary action, then a plain-text "Rescan" link. A close "X" is on the camera layer.
- Why it suits low-digital-confidence users: The user sees exactly what the app thinks it read before anything happens with it, and the two recovery paths (fix the text, or scan again) are visible without hunting in menus. The hierarchy is clear: one filled button, two lighter links. The sheet keeps the user in the scanning context, so "Rescan" feels like a small step back rather than starting over.
- RTL note: The pencil icon leads the "Edit" label; it should swap to the trailing side in RTL. The text box must honour the letter's language direction (Norwegian LTR) even when the UI is RTL for Arabic later.

### 4. Source thumbnail + structured extraction + one flagged uncertain field
- Seen in: [payments / super-app, receipt split](https://mobbin.com/screens/465e2773-660b-4a11-b7af-fb9747fef87e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Top card: "Receipt scanned", a small thumbnail of the photographed receipt with the hint "tap the image to see your receipt preview", and an outlined "Rescan receipt" button beside it. Below: the extracted line items and totals as a list. One row ("Others") is tinted amber with an info icon and an orange caption "Make sure this amount is correct". Then an "Edit bill" button and a full-width green "Confirm" at the bottom.
- Why it suits low-digital-confidence users: The original is always reachable (thumbnail), the machine's output is structured and scannable, and uncertainty is attached to the specific field rather than to the whole result. The amber row is a direct precedent for Brevhjelp's medium-confidence state: flag the one thing we are unsure of, keep the rest calm. Rescan sits next to the thing it rescans.
- RTL note: The thumbnail-left / button-right arrangement and the label-left / amount-right rows need mirroring; use leading/trailing layout, never fixed left/right.

### 5. Live recognised text streaming next to the camera (split view)
- Seen in: [notes / documents app](https://mobbin.com/screens/197acc6c-2fd8-4ed9-b9db-38618748ef13?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The top half is the document being written; the bottom half is a dark camera panel with yellow corner brackets. As the camera sees text, it is typed live into the document above. A blue "Insert" pill is the primary action, with a small scan-text icon beside it and a close "X" top-right of the camera panel. Visible OCR errors appear in the preview (truncated words mid-sentence).
- Why it suits low-digital-confidence users: Showing text appear while the camera is pointed at the page makes the "photo becomes text" step concrete and reduces the feeling of a black box. For Brevhjelp this suggests showing the recognised text and the photo at the same time, not one after the other, so the user can compare. The visible OCR errors are a useful reminder: the raw text needs a review step before it is sent anywhere.
- RTL note: Live text panel should follow the recognised language (Norwegian LTR) regardless of UI direction; camera brackets are symmetric.

### 6. Quality problem reported inline, before the user commits
- Seen in: [pet-care marketplace, ID check](https://mobbin.com/screens/358b208c-a519-40a1-9078-564bcc081ad4?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Capture step. A red-bordered banner with a warning icon sits directly above the frame: bold "Blurry photo detected" with the plain fix "Make sure everything is clear". The instruction "Position the front of your document in the frame" sits below in large centred text.
- Why it suits low-digital-confidence users: The problem and the remedy are stated together, in one place, right where the user is looking. Catching blur before OCR avoids a confusing "we could not read this" dead end later. For Brevhjelp, this is the moment to say "the picture is blurry, try again" rather than producing a low-confidence explanation.
- RTL note: Icon-leading banner; mirror the icon side.

### 7. Detected region highlighted on the photo before text extraction
- Seen in: [journaling app](https://mobbin.com/screens/91c5b49f-97ef-4a80-a225-55e51ccf1fd1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [notes app, document camera](https://mobbin.com/screens/6040e4b7-9eae-4b5f-a661-f84816b463bb?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: In the journaling app, a friendly headline ("Let's confirm it's all in focus") sits above the photo; the block of text that will be read is shown bright with corner handles, and everything around it is dimmed. A single large "Scan" button follows. In the notes app's camera, a green tint covers the detected page area live, with a "Looking..." indicator while it searches for edges.
- Why it suits low-digital-confidence users: Dimming everything except the region that will be read shows the user what the app is "looking at" without any technical language. The same dim-and-highlight approach could later mark where a deadline sentence or a masked ID number sits on the photo. One large button keeps the step simple.
- RTL note: None; the highlight is spatial.

## What to avoid
- Inserting raw recognised text straight into content with visible OCR errors and no review or correction step; small icon-only controls beside the primary action. [notes / documents app](https://mobbin.com/screens/197acc6c-2fd8-4ed9-b9db-38618748ef13?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Running the review in an embedded web view: browser chrome, a tiny "Enlarge image" overlay, two equal-weight side-by-side buttons, and a third-party badge crowding the corner. Keep the review native and the primary action unambiguous. [crypto exchange, web-view ID check](https://mobbin.com/screens/a6e90775-a5a0-45c5-8eec-d409f588039e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- A small all-caps text link for the recovery action ("RETAKE") placed in a corner, far from and visually unrelated to the primary button; all-caps also hurts readability at large sizes. [neobank, ID photo](https://mobbin.com/screens/4ad2d9a0-26ab-4b70-b2ff-5b17db6a7c46?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Camera screens dense with mode toggles (AUTO / PHOTO), small captions and several equal controls; the user should not need to choose a capture mode. [notes app, document camera](https://mobbin.com/screens/6040e4b7-9eae-4b5f-a661-f84816b463bb?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Red error banners with small secondary text on a dark screen; the fix line is the part people need and it is the least legible. [pet-care marketplace, ID check](https://mobbin.com/screens/358b208c-a519-40a1-9078-564bcc081ad4?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Headlines with extra "friendly" first lines ("Lovely writing!") that push the real instruction down; keep the instruction first. [journaling app](https://mobbin.com/screens/91c5b49f-97ef-4a80-a225-55e51ccf1fd1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)

## Gaps
- No example of a full multi-paragraph document where the original photo and the extracted text are reviewed side by side, toggled, or overlaid after capture. The closest is the live split view (pattern 5), which is a capture-time preview, not a review step.
- No user-facing redaction or masked-field preview. The black rectangle on the neobank screen is almost certainly curation masking of personal data, not an app feature, so it cannot be cited as a pattern. Brevhjelp's "we removed your ID number before sending" preview has no Mobbin precedent in this set and will need to be designed from scratch.
- No highlighting of detected fields (dates, amounts, sender) on the photo itself; highlighting was only of the whole page or crop region.
- No multi-page letter handling (add page, reorder, page count) in the review step.
- No example rendered at large Dynamic Type; all screens were captured at default size, so layout survival is inferred, not observed.
- No text-level low-confidence state beyond a single flagged row (pattern 4); nothing resembling "we're not sure, contact the sender".
- No bilingual or RTL review screens.
