# Mobbin research: accessibility-friendly, large-text layouts

Searched: "accessible large text simple layout screen for older or low-literacy users", iOS, 2026-12-20. Results examined: 12.

Note on the result set: Mobbin returned mostly text-size and appearance
settings screens plus a few large-type reading and single-message screens.
It did not return home screens or task screens built for low-digital-
confidence users as a whole. The patterns below are therefore mainly about
how apps let text get big and stay readable, and how a screen with very
little on it is structured. See "Gaps".

## Patterns observed

### Follow the phone's text size by default, with an in-app override
- Seen in: [note-taking app](https://mobbin.com/screens/c8ccb710-4e06-445d-bbfa-8dbb84b023b3?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [wearable setup](https://mobbin.com/screens/3bb18695-20cc-4cd5-bcd6-3f84ec29e26c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The note-taking screen leads with a toggle "Match phone settings" (on by default) with a two-line explanation under it; below that is a three-row list (Normal / Large / Extra Large) with a checkmark on the active row, and a preview card showing a title, three header sizes and a body paragraph at the chosen size. The wearable setup screen shows a Bold Text toggle and a slider from small "A" to large "A", with a line under it saying the value was suggested from the user's iPhone type settings, then two stacked full-width buttons (Continue / set up later).
- Why it suits low-digital-confidence users: Many of these users already have large text turned on at system level by a family member. Honouring that automatically means the app is readable the first time it opens, with zero configuration. The override gives a one-place fix if it is still too small, and the explanatory sentence under the toggle tells the user what will happen before they touch it.
- RTL note: The "A → A" slider runs small-left to large-right; in RTL the direction should mirror so the big "A" sits on the end the reader reaches last. Checkmarks and toggles move to the leading (right) edge.

### Live preview of the text size before committing
- Seen in: [news app](https://mobbin.com/screens/06513721-b720-45fd-9ebc-072172bcb2d1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [messaging app](https://mobbin.com/screens/e99848ed-0fb7-4587-9c26-32ffd7de0016?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [newsletter reader](https://mobbin.com/screens/8f219955-1980-4cf8-aac2-840eea740d4d?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The news app lists four sizes (Small to Extra Large) as full-width rows with thick separators, then a "Text preview" block that renders two body paragraphs at the selected size. The messaging app puts a slider under a card that contains two sample chat bubbles that resize as the slider moves. The newsletter reader opens a bottom sheet over the live article with three font chips and three size chips (Smaller / Default / Bigger); the article behind the sheet re-renders immediately.
- Why it suits low-digital-confidence users: The user sees the effect while choosing, so there is no abstract "pt" or "percentage" to understand and no need to back out to check. Rows and chips are large touch targets with text labels, not tiny +/- icons.
- RTL note: Chip rows reorder in RTL; the ordering "Smaller / Default / Bigger" must still read smallest-to-largest in reading direction. Preview text must be real Somali or Arabic, not Latin placeholder, or it tests nothing.

### Icon paired with a plain-language label, one option per row, grouped under sentence headings
- Seen in: [banking app](https://mobbin.com/screens/e465aa3a-1860-41df-9cda-42c0ab9786d8?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: A settings screen titled with a full sentence ("Accessibility settings to help you use the app") and a one-line explanation. Options are grouped under short headings ("Visual settings", "Navigation settings"). Every row is full width, white on light grey, with a line icon at the leading edge, a verb-first label ("Increase text size", "Change display colours", "Turn off animations", "Navigate using your voice"), and a chevron at the trailing edge. Generous vertical padding; rows never share a line with another control.
- Why it suits low-digital-confidence users: Verb-first labels say what will happen, not a technical setting name. Icon plus text gives two cues. One row = one choice, and the layout is a vertical stack, so it survives 2x text scaling simply by rows growing taller; nothing is side by side that could collide.
- RTL note: Icon moves to the right edge and chevron flips to point left. Verb-first phrasing needs checking in Somali, where the natural order may differ; the reviewer should confirm wording, not just translation.

### Single-message screen: one sentence, very large type, nothing else
- Seen in: [fintech onboarding](https://mobbin.com/screens/431fb3cb-0d11-4878-b3ef-5534a712ed0e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [sleep/wellness app](https://mobbin.com/screens/37655c6d-346f-4ce6-9f64-216ff8274285?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Both screens hold one sentence of roughly 24-28pt text, left-aligned, vertically centred or in the upper third, on a plain background (one white, one near-black). No cards, images, or secondary text. The wellness screen has a close "X" top-left and a text-only "Next" at the bottom; the fintech screen shows no control at all in the captured frame (it likely animates in).
- Why it suits low-digital-confidence users: There is nothing to scan past or misunderstand. A sentence this size with this much whitespace can double in size and still fit above the fold. This is a good structure for Brevhjelp's low-confidence fallback ("We're not sure. Contact [sender].") and for step instructions during capture.
- RTL note: Alignment must follow the language, not a fixed left edge. Close button and any progress cue mirror.

### Stacked full-width buttons: one clear primary, one quiet "later"
- Seen in: [wearable setup](https://mobbin.com/screens/3bb18695-20cc-4cd5-bcd6-3f84ec29e26c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [telehealth consent](https://mobbin.com/screens/14738f62-6cae-4123-be92-4a57f5b4bda6?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The wearable screen ends with two edge-to-edge pill buttons stacked vertically, the top one filled and the lower one quieter, each with a full-sentence label ("Continue", "Set Up Later in the Apple Watch App"). The telehealth screen shows a long consent paragraph at around 22-24pt body size followed by one full-width outlined button labelled "I understand, continue" in plain words.
- Why it suits low-digital-confidence users: Full-width buttons are easy to hit and the label has room to wrap when text scales. Stacking (never side by side) keeps a single obvious primary and avoids the "which of these two small buttons" problem. Sentence labels ("I understand, continue") say what pressing does.
- RTL note: None structural; label text alignment inside the button follows language.

### Read-along: text highlighted sentence by sentence while audio plays
- Seen in: [audio reading app](https://mobbin.com/screens/a056a95b-9dba-46c1-bc17-35e379cdcb50?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: Large body text (about 22pt) with wide line spacing fills the screen. The sentence currently being spoken has a soft blue background highlight that moves as the audio advances; a thin progress bar with elapsed/total time sits below, then a row of playback controls (bookmark, back 15s, pause, forward 15s, speed, volume, voice, list).
- Why it suits low-digital-confidence users: For users who read Somali slowly or not at all, hearing the explanation while the matching sentence lights up links sound to text and lets them follow without being left behind. It also makes the "original text" panel useful to someone who cannot read Norwegian. Worth considering for Brevhjelp's result screen (text-to-speech of summary_so).
- RTL note: Highlight progression must flow right-to-left for Arabic; the progress bar and skip-back/forward icons mirror. Somali is Latin-script LTR so the MVP is unaffected.

### Reading-comfort options explained with a benefit, not a feature name
- Seen in: [community/forum app](https://mobbin.com/screens/687129dc-3047-4995-bef0-01e479199b88?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp), [book-summary app](https://mobbin.com/screens/59c25ef7-b6d3-414b-b736-421f755abc6c?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- What it does: The forum app's "Text settings" sheet has a very large bold title and two option rows, each with a round icon, a title and a one-line description of the benefit ("Read with less effort and increased concentration" vs "Nothing special"). The book-summary app shows a floating card with four background-colour circles (white, cream, navy, black) and an "Aa" slider, with a "Reset to default" link; the page behind uses large serif type, dark on cream, with a clear heading hierarchy.
- Why it suits low-digital-confidence users: Options described by outcome are easier to choose between than options described by mechanism. Offering a high-contrast dark-on-light and light-on-dark pair, plus a visible "reset", lowers the fear of breaking something. The large bold sheet title makes it obvious what the sheet is for.
- RTL note: Colour swatches and slider reorder; "Reset to default" stays as a text link, no issue. Caution: the bionic-style bolding shown in the forum app has weak evidence and should not be relied on; it is noted here as an example of benefit-led copy, not as a feature to adopt.

## What to avoid
- Icon-only control bars with no labels. The audio reader's bottom row (bookmark, 15s skip, speed, volume, voice, list) is eight unlabelled glyphs; users unfamiliar with media-player conventions have to guess. Pair every icon with text or drop the control. [audio reading app](https://mobbin.com/screens/a056a95b-9dba-46c1-bc17-35e379cdcb50?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Small text-only "Next" at the foot of an otherwise empty screen. On the sleep app the one action is a plain word in regular weight with no button shape; it is easy to miss and a small target. Make the single action a full-width button. [sleep/wellness app](https://mobbin.com/screens/37655c6d-346f-4ce6-9f64-216ff8274285?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- A message screen with no visible action at all in its resting state. Users with low confidence will wait or back out. [fintech onboarding](https://mobbin.com/screens/431fb3cb-0d11-4878-b3ef-5534a712ed0e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Placeholder (lorem ipsum) in the text-size preview. The preview should be a realistic sentence in the user's language so they judge real readability, including Somali diacritics and long compound words. [news app](https://mobbin.com/screens/06513721-b720-45fd-9ebc-072172bcb2d1?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Long wall of large text with the action at the very end. The telehealth consent is a single unbroken paragraph at large size; the button only appears after a long scroll, and at 2x scaling it would be several screens down. Chunk content under headings and keep the primary action reachable. [telehealth consent](https://mobbin.com/screens/14738f62-6cae-4123-be92-4a57f5b4bda6?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Three-up chip rows for size/font choice. "Smaller / Default / Bigger" side by side will squeeze or truncate at large Dynamic Type; use stacked rows instead. [newsletter reader](https://mobbin.com/screens/8f219955-1980-4cf8-aac2-840eea740d4d?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)
- Presenting a "special reading mode" as a cognitive aid. Bionic-style bolding lacks solid evidence and may confuse readers of Somali orthography (doubled vowels, apostrophe/"c" letters). Do not adopt. [community/forum app](https://mobbin.com/screens/687129dc-3047-4995-bef0-01e479199b88?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp)

## Gaps
- No home or task screens designed end-to-end for older or low-literacy users. The query returned settings panes and reading views; Mobbin does not seem to tag "senior-friendly" or "low-literacy" layouts as a category.
- No examples of a results/explanation screen (structured sections with headings, source quotes and one action) rendered at accessibility text sizes, which is the screen Brevhjelp most needs evidence for.
- No screens captured at 2x Dynamic Type. Every result is at default size, so survival under scaling is inferred from structure (vertical stacking, full-width rows) rather than observed.
- No Somali, Arabic or other non-Latin/RTL screens; all RTL notes above are reasoning, not observation.
- No examples of icon + text pairing in a primary action grid (for example a home screen with 2-3 big labelled tiles). This should be checked against the home-screen and camera-capture topics from earlier in Phase 2.
- No examples of text-to-speech on a non-media app's content screen (a "listen" button beside an explanation), only a dedicated audio reader.
