# Phase 7 device spikes: verification record

SpikeLab (`SpikeLab/`, never shipped) runs each spike and shows its observations on screen.
Claims and fallbacks come from `docs/architecture.md` section 12. The founder runs the
device steps; verdicts stay "pending founder device run" until a screenshot is recorded.
`VNDocumentCameraViewController.isSupported` is false on the simulator, so S1 cannot be
verified there.

Verdict values: true / false / not verifiable.

## Before you start (founder, once)

1. Put the real bundle ids in `project.yml` (`PRODUCT_BUNDLE_IDENTIFIER` for both targets), then run `/opt/homebrew/bin/xcodegen generate` (or `xcodegen generate`).
2. Put your team in a git-ignored file, not in Xcode: create `Config/Signing.local.xcconfig` containing `DEVELOPMENT_TEAM = <your team id>`. `Config/Signing.xcconfig` (tracked) includes it if present. Do not set the team in Xcode's Signing tab: that edits the generated `project.pbxproj`, and the next `xcodegen generate` wipes it.
3. When Xcode offers "Update to recommended settings", decline it (it rewrites the generated project).
4. On the iPhone: enable Developer Mode (Settings > Privacy & Security > Developer Mode, restart), and after the first install trust the profile under Settings > General > VPN & Device Management.
5. Do not commit a changed `project.pbxproj` unless it was produced by `xcodegen generate`; never commit `Config/Signing.local.xcconfig`.

## Founder checklist for S1 (V-A, V-B)

1. Install SpikeLab on the iPhone.
2. Open the Photos app and note the newest photo.
3. Open S1 and tap **"Scan, read every page image, then snapshot (decisive for V-B)"**. Scan two pages of a printed synthetic letter (L01) and save. Screenshot the result screen (variant line, both diffs).
4. Optionally repeat with **"Scan only, images not read (secondary)"** and screenshot.
5. Check Photos again: no new item.

Reading the result screen: "Total callbacks" is 1 with 2 pages by construction (see V-A); both
"Container diff" sections should be empty (V-B), above all for the images-read variant, which is the code
path the app will use. The snapshot covers every regular file under the
app home directory (including tmp); directories and symlinks are not recorded; metadata only, contents never read. If the diff lists
only system-owned files (for example under `Library/Caches` or `Library/Preferences`),
note them in the observation and judge whether they come from VisionKit.


## V-A

- **Claim:** `VNDocumentCameraViewController` allows no custom overlay and no per-capture callback; it returns all pages at once (P5-1). This document assumes it is true and adopts the single post-scan Multi-page prompt.
- **Method:** SpikeLab S1 CaptureSpike presents `VNDocumentCameraViewController` and records a `ContinuousClock` timestamp at presentation and at each delegate callback. The callback count cannot falsify the claim on its own: `VNDocumentCameraViewControllerDelegate` has exactly three methods (`didFinishWith`, `didCancel`, `didFailWithError`) and the controller is dismissed after the first one, so the count is structurally 1. The real evidence is (a) the SDK surface (the delegate protocol has no per-page or overlay hook: Apple's [`VNDocumentCameraViewControllerDelegate`](https://developer.apple.com/documentation/visionkit/vndocumentcameraviewcontrollerdelegate) reference, loaded 2026-12-20, lists only `documentCameraViewController(_:didFinishWith:)`, `documentCameraViewControllerDidCancel(_:)` and `documentCameraViewController(_:didFailWithError:)`, and [`VNDocumentCameraScan`](https://developer.apple.com/documentation/visionkit/vndocumentcamerascan) says the scan is returned "through the delegate method" `didFinishWith`; no overlay or per-page API is documented — absence in the reference, not an explicit Apple statement) and (b) the founder's look at the camera UI, which should offer no app overlay or per-page hook; the screenshot then shows one `didFinishWith` carrying both pages together (page count 2, presentation-to-callback duration).
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): not testable on the simulator; assumption kept, checked the first time capture runs on a phone (Gate 8). See `docs/decisions.md`.
- **Fallback (applies if false):** Restore the per-capture prompt and Blur Banner from screens.md 2.5
- **Recorded action if false:** restore the per-capture prompt (architecture 12).

## V-B

- **Claim:** VisionKit's document camera writes nothing to Photos or to the app container
- **Method:** SpikeLab S1 takes a `ContainerSnapshot` (path, size, modification date of every regular file under the home directory, tmp included; directories and symlinks are not recorded) before the scan, then again in the cover's `onDismiss` and a second time ~2 s later (to catch late temp cleanup), and shows both diffs; expected empty. Two variants are recorded: **images read** (the decisive one: every page is read with `imageOfPage(at:)` and `.cgImage`, as the production OCR flow does, because VisionKit may only materialise or cache page images when they are read) and images not read (secondary). Photos is checked by hand for a new item.
- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot file:** _pending_
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): not testable on the simulator; **fallback adopted**: clear scan working folders at launch and on Delete all data. See `docs/decisions.md`.
- **Fallback (applies if false):** Purge on launch and Delete all data; update L20/L21
- **Recorded action if false:** purge on launch and on Delete all data, plus a `docs/decisions.md` row.

## V-C

- **Claim:** `VNRecognizeTextRequest` is on-device only, with no cloud option and no network use (R-5); evidenced per DPIA R-27: documentation citation, airplane-mode OCR test, network-observation run, repeated per supported iOS major at each release
- **Method:** SpikeLab S2 (`SpikeLab/Spikes/OCRSpike.swift`) runs `VNRecognizeTextRequest` (`.accurate`, language correction on, `recognitionLanguages = ["nb-NO", "en-US"]`) off the main actor and shows character count, line count, wall time and whether the text contains "Vedtak om dagpenger". Page images stay in memory only (no disk writes). Simulator step (done, not V-C evidence): a synthetic L01 page rendered in-app was recognised (see V-D observation). Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S2 OCR (V-C, V-D)**.
  2. **(a) Airplane mode:** turn airplane mode on and Wi-Fi off. Tap "Scan a page, then run OCR on it", scan a printed L01 (`evals/letters/L01-nav-vedtak.md`), save. Screenshot the result (text, character/line count, wall time). Also run "Run OCR on synthetic L01 page" and screenshot.
  3. **(b) Network observation:** turn airplane mode off, connect the iPhone to the Mac, open Instruments → Network, record SpikeLab, run the OCR once, stop. Screenshot the connection list (expected empty for the OCR run). Instruments only sees the SpikeLab process, not system daemons, so also capture the whole device: `rvictl -s <UDID>` then `sudo tcpdump -i rvi0 -w <file>` on the Mac during the OCR run (stop with `rvictl -x <UDID>`), and note whether any traffic appears for that interval. Also record whether the recognised text is byte-identical online (this run) and in airplane mode (step 2): compare character and line counts, or copy both texts into two files and `diff` them.
  4. Note device model and iOS version; repeat per supported iOS major at each release (R-27).
  5. **(c) Documentation:** Claude adds the Apple citation (below).
- **(c) Apple documentation citation:** **not available — Apple's reference does not state it.** Loaded 2026-12-20: [`VNRecognizeTextRequest`](https://developer.apple.com/documentation/vision/vnrecognizetextrequest) ("An image-analysis request that finds and recognizes text in an image"), the [Vision framework overview](https://developer.apple.com/documentation/vision) ("pretrained machine learning models"), [`VNRequestTextRecognitionLevel`](https://developer.apple.com/documentation/vision/vnrequesttextrecognitionlevel) and [`usesCPUOnly`](https://developer.apple.com/documentation/vision/vnrequest/usescpuonly). None of them says that recognition is on-device only or that it never uses the network; none says the opposite either. So the documentation leg of DPIA R-27 cannot be met from Apple's reference pages, and V-C rests on (a) the airplane-mode run and (b) the network observation. **Open question for the founder and privacy-reviewer:** is device evidence without an Apple statement enough for R-27, or must another Apple source (e.g. platform security or privacy documentation) be found before Phase 8?
- **Device and iOS:** _pending founder device run_
- **Observation:** _pending founder device run_
- **Screenshot file:** _pending_
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): **open, blocking**. No real letter is scanned anywhere until an airplane-mode run and a whole-device network capture on a phone show nothing leaves it (Gate 8 item). See `docs/decisions.md`.
- **Fallback (applies if false):** Reconsider OCR; this would be a blocker for G1 (stop and ask the founder).

## V-D

- **Claim:** Vision supports Norwegian bokmål; whether nynorsk is a separate supported recognition language
- **Method:** SpikeLab S2 shows the output of `VNRecognizeTextRequest.supportedRecognitionLanguages()` for the `.accurate` request. Founder device checklist:
  1. Open **S2 OCR (V-C, V-D)** on the iPhone, run OCR on the synthetic L01 page.
  2. Screenshot the supported-languages list and the "Contains nn / nn-NO" and "Contains nb-NO" lines.
  3. Note device model and iOS version; compare with the simulator list below.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2 (re-run on 2026-12-20 after the spike fix, which now prints the device and iOS version on the result screen: 33 languages, `nn-NO` and `nb-NO` both YES); device pending founder run
- **Observation (simulator, run by Claude, 33 languages):** `en-US, fr-FR, it-IT, de-DE, es-ES, pt-BR, zh-Hans, zh-Hant, yue-Hans, yue-Hant, ko-KR, ja-JP, ru-RU, uk-UA, th-TH, vi-VT, ar-SA, ars-SA, tr-TR, id-ID, cs-CZ, da-DK, nl-NL, no-NO, nn-NO, nb-NO, ms-MY, pl-PL, ro-RO, sv-SE, fi-FI, hi-IN, mr-IN`. `nb-NO` and `nn-NO` are both listed, as is `no-NO`. On the synthetic L01 page (rendered in-app, 1240x1754): 1,220 characters, 28 lines, wall time 1.63 s on the simulator, and the text contains "Vedtak om dagpenger". Simulator results are not device evidence: the supported list can differ by iOS version and device.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): settled on simulator evidence: `nb-NO` and `nn-NO` both listed; nynorsk eval sample kept.
- **Fallback (applies if false):** Rely on bokmål plus language correction; evals include a nynorsk sample (architecture 12: record "bokmål + language correction; nynorsk eval sample" if the device list lacks `nn`)

## V-E

- **Claim:** `isExcludedFromBackup` on a directory covers files created later inside it
- **Method:** SpikeLab S3 (`SpikeLab/Spikes/BackupFlagSpike.swift`) creates `Application Support/Spike/`, sets `isExcludedFromBackup = true` on the directory, then writes a file inside it, and shows both URLs' `isExcludedFromBackup` resource values. This is documentation plus observation: a child file's resource value does not reveal whether the directory flag is honoured at backup time, and the app cannot inspect a backup. Per architecture 12, Brevhjelp sets the flag per file regardless. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S3 Backup flag (V-E)**.
  2. Tap "Create folder, set flag, write file", screenshot the two values.
  3. Note device model and iOS version.
  4. Documentation basis is below.
- **Apple documentation:** [File System Programming Guide, "File System Basics"](https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/FileSystemProgrammingGuide/FileSystemOverview/FileSystemOverview.html) (archived page, loaded 2026-12-20) says files can be excluded by setting `NSURLIsExcludedFromBackupKey` ("Any file that can be re-created or downloaded must be excluded from the backup"). It speaks of files only: it does not say that a flag on a directory covers files created later inside it. The [`URLResourceValues.isExcludedFromBackup`](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup) reference (loaded 2026-12-20) describes it as a per-resource value ("True if resource should be excluded from backups") and warns that "Some operations commonly made to user documents will cause this property to be reset to false". Neither page says a directory flag covers files created later inside it. This is why Brevhjelp sets the flag per file regardless, and why the Phase 8 store must re-apply it after every write or replace (atomic writes create a new file).
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude):** folder `Spike`: `isExcludedFromBackup = true`; file `created-after-flag.txt`, created afterwards inside it: `isExcludedFromBackup = false`. The file does not report the flag itself; whether backup skips it via the directory is not observable here. Not device evidence.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): settled: the flag is set per file (the directory flag is not relied on).
- **Fallback (applies if false):** Set it per file (already planned)

## V-F

- **Claim:** A Privacy Cover applied on `scenePhase == .inactive` is in place before iOS captures the switcher snapshot, in all interruption cases
- **Method:** SpikeLab S4 (`SpikeLab/Spikes/SnapshotCoverSpike.swift`) shows the synthetic text "SAK-2026-TEST-01, Hodan" and covers the screen with an opaque indigo view whenever `scenePhase != .active`. A switch replaces this with the fallback: on `UIApplication.willResignActiveNotification` a separate `UIWindow` (level above alert, orange) is shown, removed on `didBecomeActiveNotification`. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S4 Snapshot cover (V-F)**, fallback switch off.
  2. **Home swipe:** from SpikeLab swipe up to the Home Screen, open the app switcher, screenshot SpikeLab's card (this is the snapshot iOS stores). Record fake text or cover.
  3. **Slow swipe-up, pausing halfway** (resign-active and snapshot in quick succession, architecture L14): start the swipe from the home indicator and hold half way up, screenshot the card in the switcher.
  4. **Control Centre, Notification Centre, and an incoming call** (banner or full-screen, from another device): while the overlay is showing, take a device screenshot (this shows what is live behind the blur). Then go Home and screenshot SpikeLab's card in the switcher. You cannot open the switcher from inside Control Centre, so each of these gives two pieces of evidence: the overlay screenshot and the switcher card.
  5. If any card or overlay shows the fake text, switch the fallback on and repeat steps 2–4.
  6. Optional: relaunch SpikeLab from cold and note whether a stored snapshot flashes (`ignoreSnapshotOnNextApplicationLaunch`).
  7. Note device model and iOS version.
- **Device and iOS:** _pending_
- **Observation:** device _pending_. Simulator run by Claude on 2026-12-20 (iPhone 18 Pro simulator, iOS 27.2, SwiftUI cover, UIKit fallback off): app switcher (slow swipe up from the bottom edge): the SpikeLab card showed the purple "Cover (SwiftUI)", no letter text; Control Centre: the cover, blurred, behind it; Notification Centre: the cover behind it; on return the cover lifted and the fake letter showed again. The simulator's app-switcher snapshot is not a reliable stand-in for the device, so this is not evidence; incoming call not testable on the simulator.
- **Screenshot file:** _pending_
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): simulator showed the SwiftUI cover in all three cases it can run; **fallback adopted** as well: UIKit `willResignActive` overlay window plus `ignoreSnapshotOnNextApplicationLaunch`. See `docs/decisions.md`.
- **Fallback (applies if false):** Use a UIKit `willResignActive` hook and an overlay window; add `ignoreSnapshotOnNextApplicationLaunch`
- **Recorded action if false:** the UIKit fallback becomes the decision, plus `ignoreSnapshotOnNextApplicationLaunch`.

## V-G

- **Claim:** `URLSessionTask.countOfBytesSent` is 0 for every failure before transmission and non-zero once any body byte has left, so it can be the criterion for the offline sentence (3.6, DPIA R-26)
- **Method:** SpikeLab S5 (`SpikeLab/Spikes/BytesSentSpike.swift`) uses an ephemeral `URLSession` (no cache, cookies or credential storage; `waitsForConnectivity` false) and POSTs a dummy body of "x" (1 KB, or 2 MB for case d; never letter text). A session delegate records `countOfBytesSent`, `countOfBytesExpectedToSend` and the error domain/code at completion. The Mac address is typed in the app (the field starts empty; cases (a), (c) and (d) refuse to run until an address is typed; no hard-coded external host). Cases: (a) airplane mode switched on before connecting; (b) a refusing host (`127.0.0.1:1`, the device itself); (c) `tools/spike_server.py --mode close-after-headers` (reads the headers, closes without answering); (d) a 2 MB upload to `tools/spike_server.py --mode slow-read` (reads 1 KB per second), with airplane mode switched on in the middle of the upload. `NSLocalNetworkUsageDescription` and the ATS exception `NSAllowsLocalNetworking = YES` exist in SpikeLab's Info.plist only (`SpikeLabInfo/Info.plist`, generated by XcodeGen). Founder device checklist:
  1. On the Mac, for (c): `python3 tools/spike_server.py --mode close-after-headers` (listens on 0.0.0.0:8765). Find the Mac's LAN IP; iPhone and Mac on the same Wi-Fi.
  2. Install SpikeLab, open **S5 Bytes sent (V-G)**, type `http://<your Mac's LAN address>:8765` in the address field, allow Local Network access when asked.
  3. Run (c), screenshot the counters.
  4. Run (b), screenshot.
  5. Turn airplane mode on (Wi-Fi off), run (a), screenshot.
  6. For (d): stop the server, start `python3 tools/spike_server.py --mode slow-read`, turn airplane mode off, tap (d), wait about 3 seconds, then switch airplane mode on while the upload is still running (the server reads 1 KB per second, so the 2 MB upload cannot finish). Screenshot the counters.
  7. Optionally repeat with `--mode delay` and the Cancel button.
  8. Note device model and iOS version.

  **Cases (a) and (d) are both required.** (a) can only confirm the harmless half (0 bytes when nothing could be sent). The risky misclassification is the other half: body bytes already left the phone, yet `countOfBytesSent == 0` and the error is in the offline list (architecture 3.6), so the app would wrongly say "has not left your phone". (d) is the case that can show it. Pass condition for (a): an offline error (`NSURLErrorNotConnectedToInternet`, -1009, expected) with `countOfBytesSent = 0`. Pass condition for (d): `countOfBytesSent > 0`, or an error outside the offline list; if (d) shows `countOfBytesSent = 0` together with an offline-list error (-1009 and the like) after body bytes were being sent, the claim is false. If (a) shows bytes > 0, or (d) fails, or the counter is unreliable, the architecture 12 fallback applies: no offline sentence; every failure uses the service sentence.

  HTTPS, HTTP/2 and HTTP/3 behaviour against the real proxy is not covered by these plain-HTTP local runs; it is re-checked in Phase 9 against staging (`docs/implementation-plan.md`, Phase 9).
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude; server on localhost, address typed as `http://127.0.0.1:8765`):** (b) refusing host: `countOfBytesSent = 0`, `countOfBytesExpectedToSend = 0`, `NSURLErrorDomain -1004` (cannotConnectToHost). (c) close-after-headers: `countOfBytesSent = 1024`, `countOfBytesExpectedToSend = 1024`, `NSURLErrorDomain -1005` (networkConnectionLost); the server logged declared Content-Length 1024 (it logs the header, not bytes received). (a) airplane mode cannot be run on the simulator. Cases (b) and (c) alone cannot confirm the claim; they are consistent with it for these two cases (0 before transmission, 1024 once the body went out even though the request failed); not device evidence.
- **Observation (simulator, case d, run by Claude on 2026-12-20; `spike_server.py --mode slow-read --slow-seconds 10`, no airplane mode):** the server read 10 240 bytes and closed; the app showed `countOfBytesSent = 1 572 864`, `countOfBytesExpectedToSend = 2 097 152`, `NSURLErrorDomain -1005`. So `countOfBytesSent` counts bytes handed to the network stack, not bytes the server received: it over-counts, which is the safe direction for the offline sentence (it would not say "has not left your phone" when bytes may have left). The decisive half (airplane mode switched on mid-upload) needs the device.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): decisive case (d) not runnable on the simulator; **fallback adopted**: no offline sentence, every failure uses the service sentence. See `docs/decisions.md`.
- **Fallback (applies if false):** If the counter proves unreliable on a supported iOS version, the offline sentence is not shown at all and every failure uses the service sentence
- **Recorded action if false:** record "no offline sentence; every failure uses the service sentence" and add a `docs/decisions.md` row.

## V-H

- **Claim:** String Catalogs resolve plurals and variations for an in-app locale override via `String(localized:bundle:locale:)`
- **Method:** SpikeLab S6 (`SpikeLab/Spikes/LocaleSpike.swift`) has an in-app picker so / nb / en and shows `redact.count.some` for n = 0, 1, 2 through several API forms, each line labelled with the call that produced it. SpikeLab uses the same `App/Resources/Localizable.xcstrings` as a resource (project.yml). The catalog key is the literal `redact.count.some` (value uses `%lld`). Forms: (a) `Bundle.main.localizedString` (ignores the locale by design, not the V-H API); (b) `localizedString` on the language `.lproj` bundle; (c1) `String(localized: LocalizedStringResource(key, table:, locale:, bundle: .main))`, then the result fed to `String(format:locale:)`; (c2) `String(localized: String.LocalizationValue("redact.count.some \(n)"), table:, bundle: .main, locale:)` (this builds the key `redact.count.some %lld`); (c3) as c1 with the `.lproj` bundle via `.atURL`; (c4) `String(localized:table:bundle:locale:)` on the `.lproj` `Bundle`. Founder device checklist:
  1. Install SpikeLab on the iPhone (device language not Somali), open **S6 Locale (V-H, V-I)**.
  2. For each of so, nb, en: scroll to section (c) and screenshot it (plus (a) and (b)).
  3. Note which lines change language with the picker, and which follow the device language.
  4. In the "Plural-rule markers" section, for each of so, nb, en write down the tag shown for n = 0, 1, 2 (the test table `SpikePlurals.xcstrings` uses visible tags such as `[so:one]`, not copy). Expected per CLDR: `one` for n = 1, `other` for n = 0 and 2, in all three. For nb, `multipage.count` ("side" / "sider") on the same line is a second discriminator.
  5. Note device model and iOS version.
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
  - Re-run 2026-12-20 with the tagged SpikePlurals markers (picker `so`, device language English): c5 (`Bundle.main`) showed `[en:other] 0`, `[en:one] 1`, `[en:other] 2`; c6 (`so.lproj`) showed `[so:other] 0`, `[so:one] 1`, `[so:other] 2`. The tags confirm that `locale:` alone keeps the device language, and that the `.lproj` bundle selects both the Somali text and the Somali plural category (one for 1, other for 0 and 2).
  Reading (simulator, not device): a locale override via `LocalizedStringResource(…, locale:)` returned the unresolved plural spec `%#@value@`; per-language text and plural form appeared only after an extra `String(format:locale:)` step (c1, c3) or through the `.lproj` bundle lookup (b). The interpolated form with a matching key (c5) resolves the plural but not the language via `locale:` on `Bundle.main`; with the `.lproj` bundle (c6) both resolve. So in-app language needs the `.lproj` bundle route. c1 for en is not discriminating on an English simulator: the founder should run with the device language set to Somali or Norwegian.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): settled on simulator evidence: in-app language goes through the language `.lproj` bundle (text and plural category both follow it); `locale:` alone is not used.
- **Fallback (applies if false):** Per-language lookup table in `LocalizationController`

## V-I

- **Claim:** Foundation applies Somali (so) plural rules and date formats
- **Method:** Same screen as V-H (S6 Locale). Shows `Date.now.formatted(Date.FormatStyle(date: .long, locale:))` and `1180.formatted(.number.grouping(.automatic).locale(_))` for the picked locale, raw and unjudged. The founder judges whether the Somali output is acceptable. Founder device checklist:
  1. On S6 Locale pick **so**, screenshot the plural lines (n = 0, 1, 2), the long date and the number.
  2. In the "Plural-rule markers" section record the so tags for n = 0, 1, 2: `[so:one]` only at n = 1 means Foundation applies a one/other rule for Somali; the same tag for all three would mean it does not discriminate. (The Somali copy lines above cannot tell, because their one and other texts are identical.)
  3. Decide: are the Somali plural line, month name/date order and number grouping acceptable Somali? Note any change you want.
  4. Glance at nb and en (tags and `multipage.count`) for sanity.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2 (Xcode 27.2); device pending founder run
- **Observation:** Raw simulator outputs (no judgement by Claude; date = 2026-12-20, run on that day):
  - so, plural via `.lproj`, n=0/1/2: `Waxaan saarnay 0 lambar aqoonsi.` / `Waxaan saarnay 1 lambar aqoonsi.` / `Waxaan saarnay 2 lambar aqoonsi.` (catalog so entries are `needs_review`; one and other are identical text); date: `Diseembar 20, 2026`; number 1180: `1,180`
  - nb, plural: `Vi fjernet 0 ID-nummer.` / `…1 ID-nummer.` / `…2 ID-nummer.`; date: `20. desember 2026`; number: `1 180`
  - en, plural: `We removed 0 ID numbers.` / `…1 ID number.` / `…2 ID numbers.`; date: `December 20, 2026`; number: `1,180`
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** **true for Gate 7**: the founder judged the Somali plural and date formats acceptable on 2026-12-20 ("V-I fine"), from the simulator outputs above. No hand-written plural handling or custom date format needed.
- **Fallback (applies if false):** Hand-written plural handling for Somali; founder-approved date format string

## V-J

- **Claim:** SwiftUI honours a language attribute on a text run for VoiceOver pronunciation
- **Method:** SpikeLab S7 (`SpikeLab/Spikes/VoiceOverLanguageSpike.swift`) shows a Somali string from the catalog (`deadline.label`) followed by the Norwegian quote “Klagefristen er 6 uker fra datoen på dette brevet.” as an `AttributedString` run with `languageIdentifier = "nb"`, in one SwiftUI `Text`. Founder device checklist:
  1. Install SpikeLab on the iPhone, open **S7 VoiceOver language (V-J)**.
  2. First check that a Norwegian voice is installed: Settings > Accessibility > VoiceOver > Speech > Voices > Norwegian (download one if missing); without it "not Norwegian" is ambiguous. Then turn VoiceOver on (triple-click side button if set up, or Settings > Accessibility), focus the text and listen.
  3. Note whether the quote is read with Norwegian pronunciation, or with Somali/English rules.
  4. Optionally repeat with the device VoiceOver language set to English.
  5. Note device model and iOS version.
- **Device and iOS:** simulator build only (iPhone 18 Pro, iOS 27.2); VoiceOver speech not checked, device pending founder run
- **Observation:** _pending_ (spoken output needs a device; the simulator build compiles and the screen shows both parts).
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): deferred to Phase 12's VoiceOver walkthrough on a device; quote blocks keep the UIKit speech-language fallback swappable.
- **Second line of evidence (optional):** if the SDK offers a speech-language attribute in the accessibility attribute scope, test it before falling back to UIKit.
- **Fallback (applies if false):** UIKit label with the speech-language attribute for quote blocks

## V-K

- **Claim:** iOS does not page app memory to disk
- **Method:** Documentation-only, accepted residual; there is nothing to run. Basis: Apple's archived [Memory Usage Performance Guidelines, "About the Virtual Memory System"](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/ManagingMemory/Articles/AboutMemory.html) (loaded 2026-12-20; a 2013 document) says: "In iOS, there is no backing store" (writable pages are not paged out to disk; read-only pages can still be paged in from disk). Caveats: the page is archived, so whether it still holds for current iOS is not confirmed; and memory swap exists on M-series iPads, which matters only if the app can run on iPad (see the iPhone-only decision in `docs/decisions.md`). No SpikeLab code. Founder action: none beyond accepting the residual (the data-in-memory risk is covered by minimising lifetimes, see architecture 12).
- **Device and iOS:** n/a (documentation only)
- **Observation:** Not testable by the spike lab. Recorded as an accepted residual.
- **Screenshot file:** n/a
- **Verdict:** documentation-only; accepted residual (archived Apple page cited above; current-iOS wording not confirmed)
- **Fallback (applies if false):** Record as accepted residual; no further control available

## V-L

- **Claim:** `Logger` treats interpolated dynamic values as private by default in release builds
- **Method:** SpikeLab S8 (`SpikeLab/Spikes/LoggerSpike.swift`, the only SpikeLab file allowed to use Logger, ruling R14) logs `Logger(subsystem: "spike", category: "privacy").info("value: \(secret)")` with `secret = "SAK-2026-TEST-01"` and no privacy annotation. Founder device checklist:
  1. Build and run SpikeLab on the iPhone in **Release** (scheme Run > Release, or `xcodebuild -configuration Release`); run it without the Xcode debugger attached: after installing, stop the Xcode run and launch SpikeLab from the Home Screen (with a debugger or a Debug build the value may show in clear text).
  2. Open **S8 Logger (V-L)**, tap "Log secret".
  3. On the Mac, open Console.app, select the iPhone, turn on Action > Include Info Messages (Console hides `.info` messages by default, so you may otherwise see nothing), filter by subsystem `spike` and start streaming.
  4. Screenshot the line. Expected: `value: <private>`. If the secret shows in clear text, the claim is false. Scope: this holds for strings and objects only; `Logger` interpolations of integers and Bools are public by default, which matters because the logging facade will log counts.
  5. Note device model and iOS version.
- **Device and iOS:** Release configuration builds for the simulator (`BUILD SUCCEEDED`); logging not observed, device pending founder run
- **Observation:** device _pending_. Simulator run by Claude on 2026-12-20, read with `xcrun simctl spawn <udid> log show --info --predicate 'subsystem CONTAINS[c] "spike"'`: Debug build: `[spike:privacy] value: SAK-2026-TEST-01`; Release build, launched without a debugger: also `value: SAK-2026-TEST-01`, unredacted. The simulator does not apply `<private>` redaction, so it cannot evidence V-L either way; the device run decides, and if the device also shows the value, the claim is false and the fallback applies.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): simulator logged the value unredacted (Debug and Release), so not shown; **fallback adopted**: logging only through the facade, counts and fixed codes only. See `docs/decisions.md`.
- **Fallback (applies if false):** Facade already prevents interpolation; confirm nothing marks them public

## V-M

- **Claim:** `openSettingsURLString` opens the app's own Settings page on the minimum supported iOS version
- **Method:** SpikeLab S5 (`SpikeLab/Spikes/SettingsLinkSpike.swift`) calls `UIApplication.shared.open` with `UIApplication.openSettingsURLString` and shows the completion's success flag. Founder device checklist:
  0. Precondition: the app must already have asked for a permission, as in production (Camera Denied). Run S1 first and deny camera access when asked (or deny it in Settings), then continue. Without this, the app may have no page of its own and the top-level list would be a wrong "false".
  1. Install SpikeLab on the iPhone, open **S5 Settings link (V-M)**.
  2. Tap "Open Settings link", screenshot the Settings page that opens (SpikeLab's own page, or the top-level list).
  3. Note device model and iOS version, and state which iOS version the verdict covers. The claim names the minimum supported version (iOS 17): also run the iOS 17 simulator runtime as secondary evidence (or a device on iOS 17 if available).
  If the device also opens the top-level Settings list, the claim is false and the 03c manual-steps variant is the path.
- **Device and iOS:** simulator only so far: iPhone 18 Pro simulator, iOS 27.2; device pending founder run
- **Observation (simulator, run by Claude):** completion `success = true`; Settings opened on its top-level list (Apple Account, General, Accessibility, ...), not on a SpikeLab page. Says nothing about a real device. Re-run 2026-12-20: same (top-level list, breadcrumb "◀ SpikeLab"); SpikeLab had asked no permission on this simulator, so it had no Settings page of its own, which is why the device precondition (camera asked and denied first) matters.
- **Screenshot file:** _pending_ (founder device run)
- **Verdict:** Gate 7 (simulator, founder decision 2026-12-20): not decisive on the simulator; **fallback adopted**: Camera Denied manual-steps variant (03c). See `docs/decisions.md`.
- **Fallback (applies if false):** Camera Denied manual-steps variant (already specified)
- **Recorded action if false:** the Camera Denied manual-steps variant (03c) is the path.
