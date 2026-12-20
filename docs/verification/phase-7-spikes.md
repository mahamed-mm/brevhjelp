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
- **Method:** SpikeLab S3 (`SpikeLab/Spikes/BackupFlagSpike.swift`) creates `Application Support/Spike/`, sets `isExcludedFromBackup = true` on the directory, then writes a file inside it, and shows both URLs' `isExcludedFromBackup` resource values. This is documentation plus observation: a child file's resource value does not reveal whether the directory flag is honoured at backup time, and the app cannot inspect a backup. Per architecture 12, Brevhjelp sets the flag per file regardless. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S3 Backup flag (V-E)**.
  2. Tap "Create folder, set flag, write file", screenshot the two values.
  3. Note device model and iOS version.
  4. Claude adds the Apple documentation citation for `isExcludedFromBackup` (not yet fetched, so none is quoted here).
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude):** folder `Spike`: `isExcludedFromBackup = true`; file `created-after-flag.txt`, created afterwards inside it: `isExcludedFromBackup = false`. The file does not report the flag itself; whether backup skips it via the directory is not observable here. Not device evidence.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run (per-file flag adopted regardless)
- **Fallback (applies if false):** Set it per file (already planned)

## V-F

- **Claim:** A Privacy Cover applied on `scenePhase == .inactive` is in place before iOS captures the switcher snapshot, in all interruption cases
- **Method:** SpikeLab S4 (`SpikeLab/Spikes/SnapshotCoverSpike.swift`) shows the synthetic text "SAK-2026-TEST-01, Hodan" and covers the screen with an opaque indigo view whenever `scenePhase != .active`. A switch replaces this with the fallback: on `UIApplication.willResignActiveNotification` a separate `UIWindow` (level above alert, orange) is shown, removed on `didBecomeActiveNotification`. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S4 Snapshot cover (V-F)**, fallback switch off.
  2. For each of: home swipe, app-switcher swipe, Control Centre, Notification Centre, an incoming call from another device: open the app switcher and screenshot SpikeLab's card. Record whether it shows the fake text or the cover.
  3. If any card shows the fake text, switch the fallback on and repeat all five.
  4. Note device model and iOS version.
- **Device and iOS:** _pending_
- **Observation:** _pending_ (the simulator's app-switcher snapshot is not a reliable stand-in; not run)
- **Screenshot file:** _pending_
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Use a UIKit `willResignActive` hook and an overlay window; add `ignoreSnapshotOnNextApplicationLaunch`
- **Recorded action if false:** the UIKit fallback becomes the decision, plus `ignoreSnapshotOnNextApplicationLaunch`.

## V-G

- **Claim:** `URLSessionTask.countOfBytesSent` is 0 for every failure before transmission and non-zero once any body byte has left, so it can be the criterion for the offline sentence (3.6, DPIA R-26)
- **Method:** SpikeLab S5 (`SpikeLab/Spikes/BytesSentSpike.swift`) uses an ephemeral `URLSession` (no cache, cookies or credential storage; `waitsForConnectivity` false) and POSTs a fixed 1 KB body of "x" (never letter text). A session delegate records `countOfBytesSent`, `countOfBytesExpectedToSend` and the error domain/code at completion. The Mac address is typed in the app (no hard-coded external host). Cases: (a) airplane mode, request to the typed Mac address; (b) a refusing host (`127.0.0.1:1`, the device itself); (c) `tools/spike_server.py --mode close-after-headers` on the Mac (reads the headers, closes without answering). `NSLocalNetworkUsageDescription` and the ATS exception `NSAllowsLocalNetworking = YES` exist in SpikeLab's Info.plist only (`SpikeLabInfo/Info.plist`, generated by XcodeGen). Founder device checklist:
  1. On the Mac: `python3 tools/spike_server.py --mode close-after-headers` (listens on 0.0.0.0:8765). Find the Mac's LAN IP; iPhone and Mac on the same Wi-Fi.
  2. Install SpikeLab, open **S5 Bytes sent (V-G)**, type `http://<mac-ip>:8765` in the address field, allow Local Network access when asked.
  3. Run (c), screenshot the counters.
  4. Run (b), screenshot.
  5. Turn airplane mode on (Wi-Fi off), run (a), screenshot.
  6. Optionally repeat with `--mode delay` and the Cancel button.
  **Case (a) on a real device is the decisive one; (b) and (c) alone cannot confirm the claim.** Pass condition for (a): an offline error (`NSURLErrorNotConnectedToInternet`, -1009, expected) with `countOfBytesSent = 0`. If (a) shows bytes > 0 or the counter is unreliable, the architecture 12 fallback applies: no offline sentence; every failure uses the service sentence.
  7. Note device model and iOS version.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude; server on localhost, address typed as `http://127.0.0.1:8765`):** (b) refusing host: `countOfBytesSent = 0`, `countOfBytesExpectedToSend = 0`, `NSURLErrorDomain -1004` (cannotConnectToHost). (c) close-after-headers: `countOfBytesSent = 1024`, `countOfBytesExpectedToSend = 1024`, `NSURLErrorDomain -1005` (networkConnectionLost); the server logged declared Content-Length 1024 (it logs the header, not bytes received). (a) airplane mode cannot be run on the simulator. Cases (b) and (c) alone cannot confirm the claim; they are consistent with it for these two cases (0 before transmission, 1024 once the body went out even though the request failed); not device evidence.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run
- **Fallback (applies if false):** If the counter proves unreliable on a supported iOS version, the offline sentence is not shown at all and every failure uses the service sentence
- **Recorded action if false:** record "no offline sentence; every failure uses the service sentence" and add a `docs/decisions.md` row.

## V-H

- **Claim:** String Catalogs resolve plurals and variations for an in-app locale override via `String(localized:bundle:locale:)`
- **Method:** SpikeLab S6 (`SpikeLab/Spikes/LocaleSpike.swift`) has an in-app picker so / nb / en and shows `redact.count.some` for n = 0, 1, 2 through several API forms, each line labelled with the call that produced it. SpikeLab uses the same `App/Resources/Localizable.xcstrings` as a resource (project.yml). The catalog key is the literal `redact.count.some` (value uses `%lld`). Forms: (a) `Bundle.main.localizedString` (ignores the locale by design, not the V-H API); (b) `localizedString` on the language `.lproj` bundle; (c1) `String(localized: LocalizedStringResource(key, table:, locale:, bundle: .main))`, then the result fed to `String(format:locale:)`; (c2) `String(localized: String.LocalizationValue("redact.count.some \(n)"), table:, bundle: .main, locale:)` (this builds the key `redact.count.some %lld`); (c3) as c1 with the `.lproj` bundle via `.atURL`; (c4) `String(localized:table:bundle:locale:)` on the `.lproj` `Bundle`. Founder device checklist:
  1. Install SpikeLab on the iPhone (device language not Somali), open **S6 Locale (V-H, V-I)**.
  2. For each of so, nb, en: scroll to section (c) and screenshot it (plus (a) and (b)).
  3. Note which lines change language with the picker, and which follow the device language.
  4. Note device model and iOS version.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2 (Xcode 27.2), device language English; device pending founder run
- **Observation (simulator, by Claude):**
  - (a) `Bundle.main.localizedString`: English for so, nb and en alike (as expected: ignores the locale).
  - (b) `.lproj` bundle lookup + `String(format:locale:)`: follows the picker (so: `Waxaan saarnay 0|1|2 lambar aqoonsi.`; nb: `Vi fjernet 0|1|2 ID-nummer.`; en: `We removed 0 ID numbers.` / `1 ID number.` / `2 ID numbers.`).
  - (c1) `String(localized: LocalizedStringResource(key, table, .main, locale))` returns the raw string `%#@value@` (an unresolved plural spec) in so, nb and en. `String(format: raw, locale: locale, n)` on it gave the picked language: so `Waxaan saarnay 0|1|2 lambar aqoonsi.`; nb `Vi fjernet 0|1|2 ID-nummer.`. For en the device language is also English, so the line does not discriminate.
  - (c2) `String(localized: LocalizationValue("redact.count.some \(n)"), .main, locale)`: returned the key text (`redact.count.some 0|1|2`) in every language, because the interpolated key is not in the catalog.
  - (c3) `LocalizedStringResource` with the `.lproj` bundle: raw `%#@value@`; with `String(format:locale:)`: so, nb, en text following the picker (en: `We removed 0 ID numbers.` / `1 ID number.` / `2 ID numbers.`).
  - (c4) `String(localized: key, table:, bundle: lproj Bundle, locale:)`: raw `%#@value@` (no formatting step applied).
  - (c5, SpikePlurals test table with key `redact.count.some %lld`) `String(localized: "redact.count.some \(n)", table: "SpikePlurals", bundle: .main, locale: locale)`: resolved the plural (1 number / 0, 2 numbers) but in the device language, English, for so and nb alike (`We removed 0 ID numbers.` / `1 ID number.` / `2 ID numbers.`); the locale argument did not change the language.
  - (c6) the same call with the language `.lproj` bundle: so `Waxaan saarnay 0|1|2 lambar aqoonsi.`; nb `Vi fjernet 0|1|2 ID-nummer.`; language and plural resolved from the bundle (en not run separately; device language is English).
  Reading (simulator, not device): a locale override via `LocalizedStringResource(…, locale:)` returned the unresolved plural spec `%#@value@`; per-language text and plural form appeared only after an extra `String(format:locale:)` step (c1, c3) or through the `.lproj` bundle lookup (b). The interpolated form with a matching key (c5) resolves the plural but not the language via `locale:` on `Bundle.main`; with the `.lproj` bundle (c6) both resolve. So in-app language needs the `.lproj` bundle route. c1 for en is not discriminating on an English simulator: the founder should run with the device language set to Somali or Norwegian.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Per-language lookup table in `LocalizationController`

## V-I

- **Claim:** Foundation applies Somali (so) plural rules and date formats
- **Method:** Same screen as V-H (S6 Locale). Shows `Date.now.formatted(Date.FormatStyle(date: .long, locale:))` and `1180.formatted(.number.grouping(.automatic).locale(_))` for the picked locale, raw and unjudged. The founder judges whether the Somali output is acceptable. Founder device checklist:
  1. On S6 Locale pick **so**, screenshot the plural lines (n = 0, 1, 2), the long date and the number.
  2. Decide: are the Somali plural line, month name/date order and number grouping acceptable Somali? Note any change you want.
  3. Glance at nb and en for sanity.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2 (Xcode 27.2); device pending founder run
- **Observation:** Raw simulator outputs (no judgement by Claude; date = 2026-12-20, run on that day):
  - so, plural via `.lproj`, n=0/1/2: `Waxaan saarnay 0 lambar aqoonsi.` / `Waxaan saarnay 1 lambar aqoonsi.` / `Waxaan saarnay 2 lambar aqoonsi.` (catalog so entries are `needs_review`; one and other are identical text); date: `Diseembar 20, 2026`; number 1180: `1,180`
  - nb, plural: `Vi fjernet 0 ID-nummer.` / `…1 ID-nummer.` / `…2 ID-nummer.`; date: `20. desember 2026`; number: `1 180`
  - en, plural: `We removed 0 ID numbers.` / `…1 ID number.` / `…2 ID numbers.`; date: `December 20, 2026`; number: `1,180`
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder judgement (founder device run and Somali review)
- **Fallback (applies if false):** Hand-written plural handling for Somali; founder-approved date format string

## V-J

- **Claim:** SwiftUI honours a language attribute on a text run for VoiceOver pronunciation
- **Method:** SpikeLab S7 (`SpikeLab/Spikes/VoiceOverLanguageSpike.swift`) shows a Somali string from the catalog (`deadline.label`) followed by the Norwegian quote “Klagefristen er 6 uker fra datoen på dette brevet.” as an `AttributedString` run with `languageIdentifier = "nb"`, in one SwiftUI `Text`. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S7 VoiceOver language (V-J)**.
  2. Turn VoiceOver on (triple-click side button if set up, or Settings > Accessibility), focus the text and listen.
  3. Note whether the quote is read with Norwegian pronunciation, or with Somali/English rules.
  4. Optionally repeat with the device VoiceOver language set to English.
  5. Note device model and iOS version.
- **Device and iOS:** simulator build only (iPhone 18 Pro, iOS 27.2); VoiceOver speech not checked, device pending founder run
- **Observation:** _pending_ (spoken output needs a device; the simulator build compiles and the screen shows both parts).
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run
- **Fallback (applies if false):** UIKit label with the speech-language attribute for quote blocks

## V-K

- **Claim:** iOS does not page app memory to disk
- **Method:** Documentation-only, accepted residual; there is nothing to run. The claim that iOS does not page app memory to disk is to be confirmed from Apple documentation (citation to be added — not verified). No SpikeLab code. Founder action: none beyond accepting the residual (the data-in-memory risk is covered by minimising lifetimes, see architecture 12).
- **Device and iOS:** n/a (documentation only)
- **Observation:** Not testable by the spike lab. Recorded as an accepted residual.
- **Screenshot file:** n/a
- **Verdict:** documentation-only; accepted residual (citation to be added — not verified)
- **Fallback (applies if false):** Record as accepted residual; no further control available

## V-L

- **Claim:** `Logger` treats interpolated dynamic values as private by default in release builds
- **Method:** SpikeLab S8 (`SpikeLab/Spikes/LoggerSpike.swift`, the only SpikeLab file allowed to use Logger, ruling R14) logs `Logger(subsystem: "spike", category: "privacy").info("value: \(secret)")` with `secret = "SAK-2026-TEST-01"` and no privacy annotation. Founder device checklist:
  1. Build and run SpikeLab on the iPhone in **Release** (scheme Run > Release, or `xcodebuild -configuration Release`); run it without the Xcode debugger attached (Release build); with a debugger or a Debug build the value may show in clear text.
  2. Open **S8 Logger (V-L)**, tap "Log secret".
  3. On the Mac, open Console.app, select the iPhone, filter by subsystem `spike` (and start streaming).
  4. Screenshot the line. Expected: `value: <private>`. If the secret shows in clear text, the claim is false.
  5. Note device model and iOS version.
- **Device and iOS:** Release configuration builds for the simulator (`BUILD SUCCEEDED`); logging not observed, device pending founder run
- **Observation:** _pending_ (Console output needs the device run).
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Facade already prevents interpolation; confirm nothing marks them public

## V-M

- **Claim:** `openSettingsURLString` opens the app's own Settings page on the minimum supported iOS version
- **Method:** SpikeLab S5 (`SpikeLab/Spikes/SettingsLinkSpike.swift`) calls `UIApplication.shared.open` with `UIApplication.openSettingsURLString` and shows the completion's success flag. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S5 Settings link (V-M)**.
  2. Tap "Open Settings link", screenshot the Settings page that opens (SpikeLab's own page, or the top-level list).
  3. Note device model and iOS version; repeat on the minimum supported iOS version if a device is available.
  If the device also opens the top-level Settings list, the claim is false and the 03c manual-steps variant is the path.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude):** completion `success = true`; Settings opened on its top-level list (Apple Account, General, Accessibility, ...), not on a SpikeLab page. Says nothing about a real device.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** pending founder device run
- **Fallback (applies if false):** Camera Denied manual-steps variant (already specified)
- **Recorded action if false:** the Camera Denied manual-steps variant (03c) is the path.
