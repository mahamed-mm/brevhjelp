# Phase 8 device checklist (founder, Gate 8)

These are the Gate 8 items that only a real iPhone can answer. Claude cannot run them. Verdicts stay
"pending founder device run" until you fill the result template and keep the screenshot or capture file.
Verdict values: pass / fail / not verifiable.

> **Gate 8 outcome (2026-12-21):** the founder passed Gate 8 on the simulator pre-run evidence below ("Simulator is enough, APPROVED"; `docs/decisions.md`). The six phone runs are not dropped: they move to the start of Phase 11 and their verdicts stay pending until then. The synthetic-letters-only rule below still holds.

**Synthetic letters only.** Print the synthetic eval letters from `evals/letters/` (L01 is `evals/letters/L01-nav-vedtak.md`).
Never scan a real letter, yours or anyone else's, for any item below. This applies until item 1 (V-C) passes, and
TestFlight (Phase 13) is not allowed to start before it passes.

## Before you start (once)

1. **Bundle id.** `project.yml` still holds the placeholder `com.example.brevhjelp` (app) and `com.example.brevhjelp.spikelab` (SpikeLab). Put your real ids in `PRODUCT_BUNDLE_IDENTIFIER` for both targets, then run `xcodegen generate` (or `/opt/homebrew/bin/xcodegen generate`).
2. **Team.** Create the git-ignored `Config/Signing.local.xcconfig` containing `DEVELOPMENT_TEAM = <your team id>`. Do not set the team in Xcode's Signing tab (the next `xcodegen generate` wipes it). Never commit this file.
3. Decline Xcode's "Update to recommended settings". Do not commit a `project.pbxproj` that `xcodegen generate` did not produce.
4. **Developer Mode** on the phone: Settings > Privacy & Security > Developer Mode, restart. After the first install, trust the profile under Settings > General > VPN & Device Management.
5. **A reachable phone**: cabled (or paired over the network), unlocked, trusted by the Mac. Find its id with `xcrun xctrace list devices` or Xcode > Window > Devices. Below it is called `<UDID>`.
6. Note the **device model and iOS version** once; every item records it.

SpikeLab S1 and S2 are the Phase 7 spikes and are used as they are. For V-F (item 6), SpikeLab has two screens: **S4** is the Phase 7 spike (a different mechanism), and **S4b** runs the shipped `PrivacyUI` code (review I1). Item 6 is decided on S4b.

---

## 1. V-C (BLOCKING): OCR works offline and sends nothing

**Why:** `VNRecognizeTextRequest` is believed to be on-device only (R-5, DPIA R-27), but Apple's reference does not say so (Phase 7 spikes, V-C (c)). Until this passes, no real letter is scanned anywhere, TestFlight included.

**Steps**
1. Install SpikeLab on the phone, open **S2 OCR (V-C, V-D)**.
2. **Offline run.** Turn airplane mode on and Wi-Fi off. Tap "Scan a page, then run OCR on it", scan a printed L01, save. Screenshot the result (text, character and line count, wall time, "Contains Vedtak om dagpenger"). Note the recognised text (or its character count and a copy via the screenshot).
3. **Online run with a whole-device capture.** Turn airplane mode off, Wi-Fi on. On the Mac, with the phone connected:
   1. `rvictl -s <UDID>`
   2. `sudo tcpdump -i rvi0 -w <file>.pcap` (leave it running)
   3. On the phone: run the same scan and OCR once, on the same printed L01 page; screenshot the result.
   4. Stop `tcpdump` (Ctrl-C) as soon as the OCR result shows, then `rvictl -x <UDID>`.
   5. Note the exact start and stop times of the OCR run. Open the capture (Wireshark or `tcpdump -r <file>.pcap`) and look at the interval of the OCR run only. Other phone traffic outside that interval does not count; traffic inside it must be explained or the item fails.
4. Compare the offline text (step 2) with the online text (step 3). Use the same page, same lighting, one fixed photo if you can (also run "Run OCR on synthetic L01 page" offline and online, which uses a fixed image and makes the comparison exact).
5. Optional: Instruments > Network on SpikeLab for the OCR run (expected: no connections). It only sees the SpikeLab process, so the `tcpdump` capture is the evidence.

**Pass condition:** (a) OCR succeeds in airplane mode; (b) the capture shows no packets from the phone during the OCR run (or only traffic you can show belongs to something else and cannot carry the letter, which you must then describe); (c) the offline text and the online text are identical (byte-identical for the fixed synthetic page; for two photos of the printed page, identical apart from lighting-driven differences you note, and no sign that online results differ in kind).

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (offline chars/lines/time; capture interval and packet count; identical yes/no)_
- **Simulator pre-run (Claude, 2026-12-21; iPhone 18 Pro simulator, iOS 27.2 — NOT device evidence):** SpikeLab S2 on the synthetic L01 page: 1 220 characters, 28 lines, 0.78–1.40 s, "Vedtak om dagpenger" found; `nb-NO` and `nn-NO` supported. Network: SpikeLab (a Mac process under the simulator) sampled across two OCR runs — `lsof -i` every 0.5 s for 20 s showed no socket; `nettop -P -p <pid>` once a second for 30 s showed no flow. Airplane mode and a whole-device `rvictl`/`tcpdump` capture are impossible on the simulator (it shares the Mac's network stack; tcpdump needs sudo), and system daemons on a real phone are not observed here, so V-C stays blocking until the phone run.
- **Screenshot file:** _pending (offline result, online result)_
- **Capture file:** _pending (`<file>.pcap`)_
- **Verdict:** _pending founder device run_

If it fails: stop and tell Claude. Reconsider OCR; this blocks G1.

---

## 2. V-A and orientation (R28): one callback, both pages, both orientations

**Why:** `VNDocumentCameraViewController` is assumed to return all pages at once with no overlay and no per-page hook (V-A). `UIImage.cgImage` drops orientation in `DocumentCameraView` (Task 12 review minor), so a landscape page might OCR badly.

**Steps**
1. Install SpikeLab, open **S1** (capture). Tap **"Scan, read every page image, then snapshot (decisive for V-B)"**.
2. Scan **two pages** of a printed synthetic letter (L01 plus a second page), save. Screenshot the result screen. Check "Total callbacks": **1**, carrying both pages. While scanning, check that the camera UI shows no per-page prompt or overlay of ours.
3. Scan a single page held in **portrait** and OCR it (S2, or the S1 result). Then scan a single page in **landscape** (rotate the phone, or the paper) and OCR it. Compare each text with L01.

**Pass condition:** one `didFinishWith` carrying both pages; no per-page overlay or hook is possible or visible; both the portrait and the landscape page OCR correctly (readable Norwegian text, the heading "Vedtak om dagpenger" found).

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (callbacks, pages, overlay; portrait result; landscape result)_
- **Simulator pre-run (Claude, 2026-12-21):** not runnable — the simulator has no document camera.
- **Screenshot file:** _pending_
- **Verdict:** _pending founder device run_

If a landscape page OCRs badly: record it. The fix (apply orientation when converting to `CGImage`) is a Phase 10 item.

---

## 3. Reading order (R27): label and number stay together

**Why:** `TextRecognizer` keeps Vision's observation order and does not sort geometrically. A two-column letterhead could put an ID label and its number on non-adjacent lines, which would defeat the label rule (the checksum path is unaffected).

**Steps**
1. Print a **synthetic** two-column letterhead: for example a left column with the sender block and a right column with "Fødselsnr:" and a **fake** number such as `010203 12345` placed in the column beside the label. Use obviously fake data; never a real or valid-looking personal number.
2. Scan it in SpikeLab S2 and read the recognised text (the result screen, or the character/line output; if the joined text is not shown, say so and use the screenshot of the recognised lines).

**Pass condition:** the label and its number land on the same line or adjacent lines in the joined text, for the layouts you try. Note any layout where they do not.

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (layout used; label and number line positions)_
- **Proxy pre-run (Claude, 2026-12-21; macOS Vision, `.accurate`, nb-NO + en-US — NOT the iOS device engine):** a synthetic two-column letterhead (left: sender block; right: Dato / Saksnummer / `Fødselsnummer: 010203 12345` / Vår referanse / Side 1 av 2; body below) OCR'd as left column, then right column, then body, without interleaving; `Fødselsnummer: 010203 12345` stayed on one line. Consistent with R27; the phone run decides.
- **Screenshot file:** _pending_
- **Verdict:** _pending founder device run_

---

## 4. 9.4 on device: nothing written to disk, snapshot empty

**Why:** the simulator run of `PipelineTests` proves no disk write on the simulator (Task 17). Gate 8 also needs it on a phone. The Metal shader-cache index files (R37) and the logd folders (R40) are exempt by ruling; nothing else.

**Steps**
1. Run `PipelineTests` on the phone, from the repo root:
   `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination 'platform=iOS,id=<UDID>' -only-testing:PipelineTests`
   (package tests run on a device need signing; if `xcodebuild` refuses, say so in the observation and run the same tests from Xcode against the phone). Keep the phone unlocked for the whole run (up to a few minutes: the settle wait is up to 600 s).
2. Record the line `Test run with 4 tests ... passed` or the failures. A failure names a scenario, never content.
   - The R37 Metal exemption is matched by its path relative to the runner's home folder, `Library/Caches/<runner folder>/com.apple.metal/functions.list` and `libraries.list`, so it also covers the phone's runner container, whose folder name is not known in advance (review M6). If `noDiskWriteDefaultPath` still fails and the only files it would name are Metal or GPU cache files in another place, do not judge it yourself: record it as "R37 case, other path" and tell Claude. (The failure message lists the paths that changed in every attempt, never content.)
3. In **SpikeLab S1**, run **"Scan, read every page image, then snapshot (decisive for V-B)"** once more (two pages) and screenshot both "Container diff" sections.

**Pass condition:** `PipelineTests` all pass on the phone (4 tests); the SpikeLab S1 "images read" snapshot shows an **empty** diff in both sections (or only system-owned files you name and judge not to be VisionKit content).

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (test run summary; diff contents)_
- **Simulator pre-run (Claude, 2026-12-21):** `xcodebuild test -only-testing:PipelineTests` on the iPhone 18 Pro simulator: 4 tests in 4 suites passed after 73 s, `** TEST SUCCEEDED **`. Not device evidence (no real VisionKit scan, simulator container).
- **Screenshot file:** _pending_
- **Verdict:** _pending founder device run_

---

## 5. 9.5 on device: storage attributes

**Why:** the simulator does not report Data Protection, so `savedFilesHaveCompleteProtection` is skipped there. This is the only place it runs.

**Steps**
1. Run `SecureStoreTests` on the phone:
   `cd DocumentCore && xcodebuild test -scheme DocumentCore-Package -destination 'platform=iOS,id=<UDID>' -only-testing:SecureStoreTests`
   The phone must be **unlocked** (the test writes files).
2. Check the result lists `savedFilesHaveCompleteProtection()` as **passed**, not skipped.

**Pass condition:** all 12 `SecureStoreTests` pass on the phone, with `savedFilesHaveCompleteProtection` passed (the store's directory, the index file and the record file all carry complete file protection; files are excluded from backup, and the index holds only index rows).

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (summary line; protection test passed/skipped)_
- **Simulator pre-run (Claude, 2026-12-21):** `-only-testing:SecureStoreTests`: 12 tests passed; `savedFilesHaveCompleteProtection` skipped ("The simulator does not report Data Protection"). Log lines `[SecureStore] skipped unreadable record` are the fixed messages from the corrupt-record tests (no path or content).
- **Screenshot file:** _pending_
- **Verdict:** _pending founder device run_

---

## 6. V-F (R32): privacy cover on a real scene

**Why:** the Task 15 tests prove the controller reacts to the notifications and shows a text-free window, but not that a real `UIWindowScene` delivers them in time for the app switcher, Control Centre, Notification Centre and an incoming call. Timing is the open risk (L14, the least certain control).

**Which screen:** two SpikeLab screens exist, and they are **not** the same mechanism:
- **6a (optional, background only): S4 Snapshot cover**, the Phase 7 spike. It covers on `scenePhase` in SwiftUI, and its UIKit switch shows an overlay on `UIApplication.willResignActiveNotification`, received through a Combine publisher. That is a different notification, delivery path and timing from the shipped code, so a pass here is **not** evidence for V-F. Run it only if you want to compare; never record it as the V-F result.
- **6b (the V-F result): S4b PrivacyUI cover (V-F, shipped code).** It runs the code the app ships: `PrivacyCoverController.shared.install(in:)` on the window scene, which observes `UIScene.willDeactivateNotification` and shows its overlay window (above alert level, plus `ignoreSnapshotOnNextApplicationLaunch`) synchronously, before the notification post returns (`queue: nil`, review T15a); and the SwiftUI `.privacyCover()` modifier, shown whenever `scenePhase != .active`. The fake text is drawn with `SensitiveText`, and a fake ID line with a never-valid number is redacted by `RedactionEngine(rules: [NorwegianIDRule()])` and drawn with `RedactionChipText` (chip label "ID number removed").
- The overlay stays installed until SpikeLab quits. If you run 6a, run it **before** 6b, or quit SpikeLab from the switcher in between.
- Simulator only (not device evidence): on the iPhone 18 Pro simulator (iOS 27.2) the S4b card in the app switcher showed a blank cover, no text, and the cover went away on return; a long-press on the fake text showed no menu (fix wave, 2026-12-21).

**Steps (6b on S4b; the same steps on S4 for 6a)**
1. Open **S4b**. Check the Status section reads "PrivacyCoverController installed on this window scene." The fake text "SAK-2026-TEST-01, Hodan" and the chip "ID number removed" are on screen.
2. **App switcher:** swipe up and pause, open the switcher, screenshot the card. Also try a **slow swipe, paused halfway**, and screenshot while paused.
3. **Control Centre** (swipe down from the top right) and **Notification Centre** (swipe down from the top left): while open, take a device screenshot; then go Home and screenshot the switcher card.
4. **Incoming call** from another phone: take a screenshot during the banner or the full-screen call, then the switcher card.
5. **Long-press** the fake text (drawn with `SensitiveText`). No menu, no copy, no share, no Look Up must appear (review T15c: the empty `.contextMenu {}` must not add one).
6. **VoiceOver:** turn VoiceOver on and move through the redacted text. The chip reads as its own element with the label "ID number removed".

**Pass condition (6b):** in every case the card and the live screen show the cover, never the fake text; no menu appears on long-press; VoiceOver reads the chip as its own element.

**Result**
- **Device and iOS:** _pending_
- **Observation:** _pending (switcher, slow swipe, Control Centre, Notification Centre, call; long-press; VoiceOver; 6a only if run, marked as background)_
- **Simulator pre-run of 6b (Claude, 2026-12-21; NOT device evidence):** S4b, fresh launch, S4 not opened first. Status line: "PrivacyCoverController installed on this window scene". App switcher (slow swipe up): SpikeLab card fully blank, no letter text, case number or chip. Control Centre: plain grey behind, no text. Notification Centre: opaque, no app content. Long-press on the SensitiveText letter: no menu, no selection, no copy. The chip is its own accessibility element labelled "ID number removed" (VoiceOver speech itself not checked; no VoiceOver on the simulator). Incoming call not testable on the simulator. Which mechanism drew the blank card (SwiftUI or UIKit window) cannot be told apart here.
- **Screenshot file:** _pending_
- **Verdict (6b):** _pending founder device run_

---

## What happens after

**Since Gate 8 passed on simulator evidence, run these at the start of Phase 11.** Fill the six result templates, keep the files, and tell Claude. Claude records the verdicts in `docs/verification/phase-8-verification.md` and `docs/decisions.md`. Gate 8 needs: item 1 passed (blocking), items 2, 4 and 5 checked on a phone, and your reply "APPROVED". Items 3 and 6 feed Phase 10 and Phase 12 if they surface problems. CI must also be green after your push (Claude never pushes).
