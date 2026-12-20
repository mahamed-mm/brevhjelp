# Phase 7 device spikes: verification record

SpikeLab (`SpikeLab/`, never shipped) runs each spike and shows its observations on screen.
Claims and fallbacks come from `docs/architecture.md` section 12. The founder runs the
device steps; verdicts stay "pending founder device run" until a screenshot is recorded.
`VNDocumentCameraViewController.isSupported` is false on the simulator, so S1 cannot be
verified there.

Verdict values: true / false / not verifiable.

## Founder checklist for S1 (V-A, V-B)

1. Install SpikeLab on the iPhone.
2. Open the Photos app and note the newest photo.
3. Run CaptureSpike and scan two pages of a printed synthetic letter (L01).
4. Screenshot the result screen.
5. Check Photos again: no new item.

Reading the result screen: "Total callbacks" should be 1 with 2 pages (V-A); both
"Container diff" sections should be empty (V-B). The snapshot covers every regular file (only) under the
app home directory (including tmp); metadata only, contents never read. If the diff lists
only system-owned files (for example under `Library/Caches` or `Library/Preferences`),
note them in the observation and judge whether they come from VisionKit.


## V-A

- **Claim:** `VNDocumentCameraViewController` allows no custom overlay and no per-capture callback; it returns all pages at once (P5-1). This document assumes it is true and adopts the single post-scan Multi-page prompt.
- **Method:** SpikeLab S1 CaptureSpike presents `VNDocumentCameraViewController` and records a `ContinuousClock` timestamp at presentation and at each delegate callback. Evidence is (a) the founder's observation that the camera UI offers no app overlay or per-page hook, and (b) the screenshot showing exactly one callback (`didFinishWith`) carrying all pages together (total callbacks 1, page count 2, presentation-to-callback duration).
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Restore the per-capture prompt and Blur Banner from screens.md 2.5
- **Recorded action if false:** restore the per-capture prompt (architecture 12).

## V-B

- **Claim:** VisionKit's document camera writes nothing to Photos or to the app container
- **Method:** SpikeLab S1 takes a `ContainerSnapshot` (path, size, modification date of every regular file under the home directory, tmp included; directories and symlinks are not recorded) before the scan, then again in the cover's `onDismiss` and a second time ~2 s later (to catch late temp cleanup), and shows both diffs; expected empty. Photos is checked by hand for a new item.
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Purge on launch and Delete all data; update L20/L21
- **Recorded action if false:** purge on launch and on Delete all data, plus a `docs/decisions.md` row.

## V-C

- **Claim:** `VNRecognizeTextRequest` is on-device only, with no cloud option and no network use (R-5); evidenced per DPIA R-27: documentation citation, airplane-mode OCR test, network-observation run, repeated per supported iOS major at each release
- **Method:** SpikeLab S2 (`SpikeLab/Spikes/OCRSpike.swift`) runs `VNRecognizeTextRequest` (`.accurate`, language correction on, `recognitionLanguages = ["nb-NO", "en-US"]`) off the main actor and shows character count, line count, wall time and whether the text contains "Vedtak om dagpenger". Page images stay in memory only (no disk writes). Simulator step (done, not V-C evidence): a synthetic L01 page rendered in-app was recognised (see V-D observation). Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S2 OCR (V-C, V-D)**.
  2. **(a) Airplane mode:** turn airplane mode on and Wi-Fi off. Tap "Scan a page, then run OCR on it", scan a printed L01 (`evals/letters/L01-nav-vedtak.md`), save. Screenshot the result (text, character/line count, wall time). Also run "Run OCR on synthetic L01 page" and screenshot.
  3. **(b) Network observation:** turn airplane mode off, connect the iPhone to the Mac, open Instruments → Network, record SpikeLab, run the OCR once, stop. Screenshot the connection list (expected empty for the OCR run).
  4. Note device model and iOS version; repeat per supported iOS major at each release (R-27).
  5. **(c) Documentation:** Claude adds the Apple citation (below).
- **(c) Apple documentation citation:** citation to be added — not verified (no Apple documentation page was fetched, so no wording is quoted here).
- **Device and iOS:** _pending founder device run_
- **Observation:** _pending founder device run_
- **Screenshot file:** _pending_
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Reconsider OCR; this would be a blocker for G1 (stop and ask the founder).

## V-D

- **Claim:** Vision supports Norwegian bokmål; whether nynorsk is a separate supported recognition language
- **Method:** SpikeLab S2 shows the output of `VNRecognizeTextRequest.supportedRecognitionLanguages()` for the `.accurate` request. Founder device checklist:
  1. Open **S2 OCR (V-C, V-D)** on the iPhone, run OCR on the synthetic L01 page.
  2. Screenshot the supported-languages list and the "Contains nn / nn-NO" and "Contains nb-NO" lines.
  3. Note device model and iOS version; compare with the simulator list below.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator (iOS version not recorded); device pending founder run
- **Observation (simulator, run by Claude, 33 languages):** `en-US, fr-FR, it-IT, de-DE, es-ES, pt-BR, zh-Hans, zh-Hant, yue-Hans, yue-Hant, ko-KR, ja-JP, ru-RU, uk-UA, th-TH, vi-VT, ar-SA, ars-SA, tr-TR, id-ID, cs-CZ, da-DK, nl-NL, no-NO, nn-NO, nb-NO, ms-MY, pl-PL, ro-RO, sv-SE, fi-FI, hi-IN, mr-IN`. `nb-NO` and `nn-NO` are both listed, as is `no-NO`. On the synthetic L01 page (rendered in-app, 1240x1754): 1,220 characters, 28 lines, wall time 1.63 s on the simulator, and the text contains "Vedtak om dagpenger". Simulator results are not device evidence: the supported list can differ by iOS version and device.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** simulator: nynorsk (`nn-NO`) is listed separately; pending founder device run to confirm on a real iPhone
- **Fallback (applies if false):** Rely on bokmål plus language correction; evals include a nynorsk sample (architecture 12: record "bokmål + language correction; nynorsk eval sample" if the device list lacks `nn`)

## V-E

- **Claim:** `isExcludedFromBackup` on a directory covers files created later inside it
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Set it per file (already planned)

## V-F

- **Claim:** A Privacy Cover applied on `scenePhase == .inactive` is in place before iOS captures the switcher snapshot, in all interruption cases
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Use a UIKit `willResignActive` hook and an overlay window; add `ignoreSnapshotOnNextApplicationLaunch`

## V-G

- **Claim:** `URLSessionTask.countOfBytesSent` is 0 for every failure before transmission and non-zero once any body byte has left, so it can be the criterion for the offline sentence (3.6, DPIA R-26)
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** If the counter proves unreliable on a supported iOS version, the offline sentence is not shown at all and every failure uses the service sentence

## V-H

- **Claim:** String Catalogs resolve plurals and variations for an in-app locale override via `String(localized:bundle:locale:)`
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Per-language lookup table in `LocalizationController`

## V-I

- **Claim:** Foundation applies Somali (so) plural rules and date formats
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Hand-written plural handling for Somali; founder-approved date format string

## V-J

- **Claim:** SwiftUI honours a language attribute on a text run for VoiceOver pronunciation
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** UIKit label with the speech-language attribute for quote blocks

## V-K

- **Claim:** iOS does not page app memory to disk
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Record as accepted residual; no further control available

## V-L

- **Claim:** `Logger` treats interpolated dynamic values as private by default in release builds
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Facade already prevents interpolation; confirm nothing marks them public

## V-M

- **Claim:** `openSettingsURLString` opens the app's own Settings page on the minimum supported iOS version
- **Method:** _to be filled by the task that runs this spike._
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** pending
- **Fallback (applies if false):** Camera Denied manual-steps variant (already specified)
